import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/meta_store.dart';
import '../logic/armor.dart';
import '../logic/challenges.dart';
import '../logic/companions.dart';
import '../logic/meta.dart';
import '../logic/run.dart';
import '../logic/skills.dart';
import 'companion_view.dart';
import 'damage_number.dart';
import 'gold_popup.dart';
import 'hurt_number.dart';
import 'hud.dart';
import 'monster.dart';

/// The Flame side of the game. All the rules live in [Run]; this class only
/// turns taps into [Run.tap] calls and draws what the run says.
class TapperGame extends FlameGame {
  /// The main menu: tabs for Play, Road, Armory, Companions and Skills,
  /// with the bottom navigation bar.
  static const homeOverlay = 'home';
  static const runOverOverlay = 'runOver';
  static const shopOverlay = 'shop';
  static const challengeOverOverlay = 'challengeOver';

  /// The pause button, shown over the fight.
  static const runControlsOverlay = 'runControls';

  /// The pause menu (Resume / Give up).
  static const pauseOverlay = 'pause';

  /// Every screen that is not part of a fight.
  static const _menus = [homeOverlay, runOverOverlay, challengeOverOverlay];

  TapperGame({MetaStore? store, Random? random, DateTime Function()? clock})
    : store = store ?? PrefsMetaStore(),
      random = random ?? Random(),
      clock = clock ?? DateTime.now;

  /// The real time, for the armor shop's 6-hour stock. Tests pass a fixed
  /// one.
  final DateTime Function() clock;

  /// Rolls chest drops.
  final Random random;

  /// Where Shards, armor and companions are saved between sessions.
  final MetaStore store;

  /// Shards, armor, companions and best stage. Loaded in [onLoad].
  MetaProgress meta = MetaProgress();

  /// Bumped whenever [meta] changes, so screens showing Shards redraw.
  final metaChanged = ValueNotifier<int>(0);

  Run? _run;
  Run? get run => _run;

  /// Best stage ever reached (saved on the device).
  int get bestStage => meta.bestStage;

  /// Shards paid out for the run that just ended.
  int lastRunShards = 0;

  /// True if the run that just ended beat the previous best stage.
  bool lastRunWasBest = false;

  /// Companions freed by bosses during the run that just ended.
  List<CompanionDef> lastRunFound = const [];

  /// The tab the main menu shows. Screens switch tabs through [openTab].
  final homeTab = ValueNotifier<HomeTab>(HomeTab.play);

  /// True while the fight is paused.
  bool get isPaused => overlays.isActive(pauseOverlay);

  /// How many of the run's boss finds have been unlocked and saved.
  int _findsHandled = 0;

  late final Monster _monster = Monster(onTapped: _onMonsterTapped);
  Monster get monster => _monster;
  late final Hud _hud = Hud(
    runProvider: () => _run,
    challengeProvider: () => _challenge,
  );
  late final CompanionView _companion = CompanionView(runProvider: () => _run);
  int _tapCount = 0;

  @override
  Color backgroundColor() => const Color(0xFF263238);

  @override
  Future<void> onLoad() async {
    meta = await store.load();
    // An old save had its upgrades turned into Shards: save now so the
    // refund is kept and never paid twice.
    if (meta.upgradeRefund > 0) await store.save(meta);
    metaChanged.value++;
    add(_monster);
    add(_hud);
    add(_companion);
    _layout();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout();
  }

  void _layout() {
    // Leave room under the monster for its HP bar and the hero's HP bar.
    final side = min(size.x * 0.7, size.y * 0.45);
    _monster
      ..size = Vector2.all(side)
      ..position = Vector2(size.x / 2, size.y * 0.5);
    _hud.monsterBottom = _monster.position.y + side / 2;
    // Bottom left, just above the hero's HP bar (see Hud).
    final heroY = size.y - 52 - 64;
    final barLeft = size.x * 0.1;
    _companion
      ..size = Vector2.all(48)
      ..position = Vector2(barLeft + 30, heroY - 46);
  }

  /// The challenge being played, or null in the endless run.
  ChallengeDef? get challenge => _challenge;
  ChallengeDef? _challenge;

  /// What the challenge attempt that just ended paid out.
  ChallengeOutcome? lastChallenge;

  /// Starts a fresh endless run (from the start or run-over screen).
  void startRun() {
    _challenge = null;
    _begin(
      Run(
        meta: meta.bonuses,
        companion: meta.companionForRun,
        findableCompanions: meta.lockedCompanions,
      ),
    );
  }

  /// Starts an attempt at [c] (from the Challenge Road). Ignored if it is
  /// still locked.
  void startChallenge(ChallengeDef c) {
    if (!meta.challengeUnlocked(c)) return;
    _challenge = c;
    lastChallenge = null;
    _begin(
      Run(
        balance: c.balance,
        meta: meta.bonuses,
        companion: c.allowsCompanion ? meta.companionForRun : null,
        findableCompanions: meta.lockedCompanions,
        finalStage: ChallengeDef.levels,
      ),
    );
  }

  /// Plays the same challenge again (from its result screen).
  void retryChallenge() {
    final c = _challenge;
    if (c != null) startChallenge(c);
  }

  /// Shows the main menu on [tab] (from a result screen or any tab).
  void openTab(HomeTab tab) {
    homeTab.value = tab;
    if (overlays.isActive(homeOverlay)) return;
    _run = null;
    _challenge = null;
    overlays
      ..removeAll(_menus)
      ..removeAll(const [runControlsOverlay, pauseOverlay, shopOverlay])
      ..add(homeOverlay);
  }

  /// Leaves a result screen for the main menu: the Road tab after a
  /// challenge, the Play tab after a run.
  void goHome() => openTab(_challenge == null ? HomeTab.play : HomeTab.road);

  /// Pauses the fight and shows the pause menu.
  void pauseRun() {
    final run = _run;
    if (run == null || run.isOver || isPaused) return;
    pauseEngine();
    overlays.add(pauseOverlay);
  }

  /// Closes the pause menu and carries on fighting.
  void resumeRun() {
    overlays.remove(pauseOverlay);
    resumeEngine();
  }

  /// Ends the run from the pause menu. It pays out like a defeat at the
  /// stage reached, so giving up never loses Shards already earned.
  void giveUpRun() {
    final run = _run;
    overlays.remove(pauseOverlay);
    resumeEngine();
    if (run == null || run.isOver) return;
    run.giveUp();
    if (!_ended) _endRun(run);
  }

  void _begin(Run run) {
    _run = run;
    _ended = false;
    _findsHandled = 0;
    lastRunFound = const [];
    _monster.showStage(1, isBoss: _run!.isBoss);
    children.whereType<DamageNumber>().forEach((d) => d.removeFromParent());
    children.whereType<GoldPopup>().forEach((g) => g.removeFromParent());
    children.whereType<HurtNumber>().forEach((h) => h.removeFromParent());
    overlays
      ..removeAll(_menus)
      ..removeAll(const [shopOverlay, pauseOverlay])
      ..add(runControlsOverlay);
    resumeEngine();
  }

  /// Buys a skill tree node with Shards and saves.
  bool buySkill(SkillNode node) {
    final bought = meta.buySkill(node);
    if (bought) {
      metaChanged.value++;
      store.save(meta);
    }
    return bought;
  }

  /// Gives back every skill tree node for its Shards and saves.
  int respecSkills() {
    final refund = meta.respecSkills();
    metaChanged.value++;
    store.save(meta);
    return refund;
  }

  /// Unlocks or levels up [companion] with Shards and saves.
  bool buyCompanion(CompanionDef companion) {
    final bought = meta.buyCompanion(companion);
    if (bought) {
      metaChanged.value++;
      store.save(meta);
    }
    return bought;
  }

  /// Picks the companion for the next run (null for none) and saves.
  void selectCompanion(CompanionDef? companion) {
    meta.selectCompanion(companion);
    metaChanged.value++;
    store.save(meta);
  }

  /// Unlocks companions freed by bosses as soon as they are found, so they
  /// are kept even if the tab closes mid-run.
  void _handleFinds(Run run) {
    final found = run.companionsFound;
    if (found.length == _findsHandled) return;
    for (final c in found.skip(_findsHandled)) {
      meta.unlockCompanion(c);
      add(
        HurtNumber(
          text: '${c.name} joins you!',
          position: Vector2(size.x / 2, size.y * 0.22),
          color: companionColor(c.role),
          fontSize: 26,
          lifetime: 2.2,
        ),
      );
    }
    _findsHandled = found.length;
    lastRunFound = found;
    metaChanged.value++;
    store.save(meta);
  }

  /// Shows a kill (by tap or by the companion): gold, then the shop or the
  /// next monster.
  void _showKill(Run run, {required int gold, required bool shopOpened}) {
    HapticFeedback.mediumImpact();
    add(
      GoldPopup(
        gold: gold,
        position: _monster.position - Vector2(0, _monster.size.y * 0.42),
      ),
    );
    if (shopOpened) {
      overlays.add(shopOverlay);
    } else {
      _monster.showStage(run.stage, isBoss: run.isBoss);
    }
    _handleFinds(run);
  }

  /// Buys and opens [chest] with Shards and saves. Null if too expensive.
  ChestOpening? openChest(ChestDef chest) {
    final opening = meta.openChest(chest, random);
    if (opening != null) {
      metaChanged.value++;
      store.save(meta);
    }
    return opening;
  }

  /// Armor for sale in the armor shop right now.
  List<ArmorDef> get armorShopOffers => ArmorShop.offersAt(clock());

  /// Buys [armor] outright from the armor shop and saves. False if it is
  /// not in stock, already owned, or too expensive.
  bool buyArmor(ArmorDef armor) {
    if (!armorShopOffers.contains(armor)) return false;
    if (!meta.buyArmor(armor)) return false;
    metaChanged.value++;
    store.save(meta);
    return true;
  }

  /// Wears [armor] (or takes it off if it is already worn) and saves.
  void toggleArmor(ArmorDef armor) {
    if (meta.isEquipped(armor)) {
      meta.unequip(armor.slot);
    } else {
      meta.equip(armor);
    }
    metaChanged.value++;
    store.save(meta);
  }

  /// Closes the shop and starts the next fight.
  void leaveShop() {
    final run = _run;
    if (run == null) return;
    run.leaveShop();
    overlays.remove(shopOverlay);
    _monster.showStage(run.stage, isBoss: run.isBoss);
  }

  void _onMonsterTapped(Vector2 at) {
    final run = _run;
    if (run == null || run.isOver || run.inShop) return;
    final result = run.tap();
    add(
      DamageNumber(
        damage: result.damage,
        isCrit: result.isCrit,
        isEcho: result.isEcho,
        position: at,
        drift: ((_tapCount++ * 37) % 80) - 40.0,
      ),
    );
    if (result.killed) {
      _showKill(run, gold: result.gold, shopOpened: result.shopOpened);
    } else {
      _monster.hit(isCrit: result.isCrit);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final run = _run;
    if (run == null) return;
    // A challenge can be won by a tap, between frames: wrap it up here.
    if (run.isOver) {
      if (!_ended) _endRun(run);
      return;
    }
    final attack = run.tick(dt);
    _showCompanionActions(run);
    _showAutoAttacks(run);
    _monster.windup = 1 - run.attackTimer / run.attackSeconds;
    if (attack.happened) {
      _monster.attack();
      final at = Vector2(size.x / 2, size.y - 140);
      if (attack.hits > 0) {
        _hud.hurtFlash = 0.15;
        HapticFeedback.heavyImpact();
        add(HurtNumber(text: '-${attack.damage}', position: at));
      }
      if (attack.blocked > 0) {
        add(HurtNumber(text: 'Blocked!', position: at, blocked: true));
      }
      if (attack.counterDamage > 0) {
        add(
          DamageNumber(
            damage: attack.counterDamage,
            isCrit: true,
            isEcho: false,
            position: _monster.position,
            drift: 0,
          ),
        );
        if (attack.counterKilled) {
          _showKill(run, gold: attack.gold, shopOpened: attack.shopOpened);
        } else {
          _monster.hit(isCrit: true);
        }
      }
      if (attack.revived) {
        add(
          HurtNumber(
            text: 'Phoenix Feather!',
            position: at - Vector2(0, 40),
            blocked: true,
          ),
        );
      }
    }
    if (run.isOver) _endRun(run);
  }

  /// True once the current run's end has been paid out and shown.
  bool _ended = false;

  /// Pays out a finished run (or challenge attempt) and shows its result.
  void _endRun(Run run) {
    _ended = true;
    overlays.removeAll(const [runControlsOverlay, pauseOverlay]);
    _handleFinds(run);
    final c = _challenge;
    if (c != null) {
      lastChallenge = meta.finishChallenge(
        challenge: c,
        won: run.won,
        hpShare: run.hp / run.playerMaxHp,
        fightSeconds: run.fightSeconds,
        stageReached: run.stage,
        bossesKilled: run.bossesKilled,
        bonusShards: run.bonusShards,
        random: random,
      );
      metaChanged.value++;
      store.save(meta);
      overlays.add(challengeOverOverlay);
      return;
    }
    lastRunWasBest = run.stage > meta.bestStage;
    lastRunShards = meta.finishRun(
      stageReached: run.stage,
      bossesKilled: run.bossesKilled,
      bonusShards: run.bonusShards,
    );
    metaChanged.value++;
    store.save(meta);
    overlays.add(runOverOverlay);
  }

  void _showAutoAttacks(Run run) {
    for (final a in run.takeAutoAttacks()) {
      add(
        DamageNumber(
          damage: a.damage,
          isCrit: a.isCrit,
          isEcho: a.hits > 1,
          position:
              _monster.position +
              Vector2(_monster.size.x * 0.25, _monster.size.y * 0.15),
          drift: 20,
          label: 'AUTO',
        ),
      );
      if (a.killed) {
        _showKill(run, gold: a.gold, shopOpened: a.shopOpened);
      } else {
        _monster.hit(isCrit: a.isCrit);
      }
    }
  }

  void _showCompanionActions(Run run) {
    for (final action in run.takeCompanionActions()) {
      if (action.isHeal) {
        _companion.glow();
        add(
          HurtNumber(
            text: '+${action.amount}',
            position: Vector2(size.x / 2, size.y - 140),
            color: const Color(0xFF81C784),
            fontSize: 24,
          ),
        );
        continue;
      }
      _companion.pounce();
      add(
        HurtNumber(
          text: '${action.amount}',
          position:
              _monster.position +
              Vector2(-_monster.size.x * 0.25, _monster.size.y * 0.2),
          color: const Color(0xFFFFAB40),
          fontSize: 22,
          lifetime: 0.7,
        ),
      );
      if (action.killed) {
        _showKill(run, gold: action.gold, shopOpened: action.shopOpened);
      } else {
        _monster.hit(isCrit: false);
      }
    }
  }
}

/// The main menu's tabs, in bottom navigation bar order (left to right).
enum HomeTab { armory, companions, play, skills, road }
