import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/meta_store.dart';
import '../logic/armor.dart';
import '../logic/challenges.dart';
import '../logic/companions.dart';
import '../logic/eggs.dart';
import '../logic/deck.dart';
import '../logic/enemies.dart';
import '../logic/heroes.dart';
import '../logic/meta.dart';
import '../logic/run.dart';
import '../logic/skills.dart';
import 'ability_flash.dart';
import 'card_hand.dart';
import 'companion_view.dart';
import 'damage_number.dart';
import 'gold_popup.dart';
import 'hurt_number.dart';
import 'hud.dart';
import 'monster.dart';
import 'bubble_view.dart';
import 'weak_spot.dart';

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

  /// The "Next stage" button after a kill (0.23.0).
  static const stageClearOverlay = 'stageClear';

  /// The Beast Egg hatch (0.29.0), over everything else.
  static const eggOverlay = 'egg';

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

  /// New companions hatched from eggs during the run that just ended.
  List<CompanionDef> lastRunFound = const [];

  /// Eggs dropped and waiting to be cracked open, oldest first.
  final List<EggHatch> pendingHatches = [];

  /// Bumped when the egg on screen changes (the hatch screen listens).
  final hatchChanged = ValueNotifier(0);

  /// Monsters of the current run already counted toward the Hero Level.
  int _stagesHandled = 0;

  /// The tab the main menu shows. Screens switch tabs through [openTab].
  final homeTab = ValueNotifier<HomeTab>(HomeTab.play);

  /// True while the fight is paused.
  bool get isPaused => overlays.isActive(pauseOverlay);

  late final Monster _monster = Monster(onTapped: _onMonsterTapped);
  late final WeakSpot _weakSpot = WeakSpot(onTapped: _onWeakSpotTapped);
  Monster get monster => _monster;
  late final Hud _hud = Hud(
    runProvider: () => _run,
    challengeProvider: () => _challenge,
  );
  late final List<CompanionView> _companions = [
    for (var i = 0; i < 3; i++) CompanionView(runProvider: () => _run, slot: i),
  ];
  late final BubbleView _bubble = BubbleView(onTapped: _onBubbleTapped);
  late final CardHand _cardHand = CardHand(
    runProvider: () => _run,
    onPlay: playCard,
    onToss: tossCard,
  );

  @override
  // Transparent: the blue field is drawn behind the game (see main.dart).
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    meta = await store.load();
    // An old save had its upgrades turned into Shards: save now so the
    // refund is kept and never paid twice.
    if (meta.upgradeRefund > 0 || meta.engineRefund > 0 || meta.eggRefund > 0) {
      await store.save(meta);
    }
    metaChanged.value++;
    _debugEgg();
    add(_monster);
    add(_weakSpot);
    add(_hud);
    _companions.forEach(add);
    add(_bubble);
    add(_cardHand);
    _layout();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout();
  }

  void _layout() {
    // Leave room under the monster for its HP bar, the hero's HP bar and
    // the hand of cards.
    final side = min(size.x * 0.66, size.y * 0.4);
    _monster
      ..size = Vector2.all(side)
      ..position = Vector2(size.x / 2, size.y * 0.44);
    _hud.monsterBottom = _monster.position.y + side / 2;
    _hud.monsterTop = _monster.position.y - side / 2;
    // Bottom left, just above the hero's HP bar (see Hud).
    final heroY = Hud.heroBarY(size.y);
    final barLeft = size.x * 0.1;
    for (var i = 0; i < _companions.length; i++) {
      final s = i == 0 ? 48.0 : 38.0;
      _companions[i]
        ..size = Vector2.all(s)
        ..position = Vector2(
          barLeft + 30 + (i == 0 ? 0 : 30 + i * 44),
          heroY - 46 + (i == 0 ? 0 : 6),
        );
    }
    // The hand of cards along the bottom.
    _cardHand
      ..size = Vector2(min(size.x - 24, 460), CardHand.totalHeight)
      ..position = Vector2(
        (size.x - min(size.x - 24, 460)) / 2,
        size.y - CardHand.totalHeight - Hud.bottomMargin,
      );
  }

  /// The challenge being played, or null in the endless run.
  ChallengeDef? get challenge => _challenge;
  ChallengeDef? _challenge;

  /// What the challenge attempt that just ended paid out.
  ChallengeOutcome? lastChallenge;

  /// Starts a fresh endless run (from the start or run-over screen).
  void startRun() {
    // Runs need a full deck: send the player to build one.
    if (!meta.deckReady) {
      openTab(HomeTab.deck);
      return;
    }
    _challenge = null;
    final debug = _debugStart();
    final run = Run(
      meta: meta.bonuses,
      hero: meta.hero,
      deck: [
        ...debug.cards,
        ...meta.deckForRun,
      ].take(max(DeckRules.deckSize, debug.cards.length)),
      findableCards: meta.lockedCards,
      companions: meta.partyForRun,
      autoPlayCards: meta.autoPlayCards,
      firstStage: debug.stage ?? meta.startStage,
      draft: true,
      onlyEnemy: debug.enemy,
      autoAdvance: false,
    );
    if (debug.charged) run.readyCard();
    if (const bool.fromEnvironment('DEBUG_TOOLS')) {
      final b = Uri.base.queryParameters['bubble'];
      for (final k in BubbleKind.values) {
        if (k.name == b) run.showBubble(k);
      }
    }
    _begin(run);
    _openPickIfOwed(run);
  }

  /// The World-start pick or restart draft a run opens with (0.27.0).
  void _openPickIfOwed(Run run) {
    if (run.inShop) overlays.add(shopOverlay);
  }

  /// Screenshot builds only (`--dart-define=DEBUG_TOOLS=true`): `?stage=20`
  /// starts runs on that stage and `?enemy=twin_slime` fights only that
  /// monster. `?cards=meteor,frost_nova` puts those cards on top of the
  /// deck, and `&charged=1` makes a card playable at once. `&bubble=haste`
  /// shows that bubble at once. Real builds
  /// ignore the URL.
  static ({int? stage, EnemyDef? enemy, List<PlayCard> cards, bool charged})
  _debugStart() {
    if (!const bool.fromEnvironment('DEBUG_TOOLS')) {
      return (stage: null, enemy: null, cards: const [], charged: false);
    }
    final q = Uri.base.queryParameters;
    final stage = int.tryParse(q['stage'] ?? '');
    return (
      stage: stage == null ? null : max(1, stage),
      enemy: EnemyCatalog.byId(q['enemy'] ?? ''),
      cards: [
        for (final id in (q['cards'] ?? '').split(','))
          ?DeckCatalog.byId(id.trim()),
      ],
      charged: q['charged'] == '1',
    );
  }

  /// Starts an attempt at [c] (from the Challenge Road). Ignored if it is
  /// still locked.
  void startChallenge(ChallengeDef c) {
    if (!meta.challengeUnlocked(c)) return;
    if (!meta.deckReady) {
      openTab(HomeTab.deck);
      return;
    }
    _challenge = c;
    lastChallenge = null;
    _begin(
      Run(
        balance: c.balance,
        meta: meta.bonuses,
        hero: meta.hero,
        deck: meta.deckForRun,
        companions: c.partyFor(meta.partyForRun),
        autoPlayCards: meta.autoPlayCards,
        finalStage: ChallengeDef.levels,
        draft: true,
        autoAdvance: false,
      ),
    );
    _openPickIfOwed(_run!);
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
      ..removeAll(const [
        runControlsOverlay,
        pauseOverlay,
        shopOverlay,
        stageClearOverlay,
        eggOverlay,
      ])
      ..add(homeOverlay);
    pendingHatches.clear();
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
    _cardFindsHandled = 0;
    _stagesHandled = 0;
    pendingHatches.clear();
    lastRunFound = const [];
    lastRunCards = const [];
    _monster.showEnemy(run.enemy);
    children.whereType<DamageNumber>().forEach((d) => d.removeFromParent());
    children.whereType<GoldPopup>().forEach((g) => g.removeFromParent());
    children.whereType<HurtNumber>().forEach((h) => h.removeFromParent());
    overlays
      ..removeAll(_menus)
      ..removeAll(const [
        shopOverlay,
        pauseOverlay,
        stageClearOverlay,
        eggOverlay,
      ])
      ..add(runControlsOverlay);
    resumeEngine();
  }

  /// Buys a skill tree node with Skill Points and saves.
  bool buySkill(SkillNode node) {
    final bought = meta.buySkill(node);
    if (bought) {
      metaChanged.value++;
      store.save(meta);
    }
    return bought;
  }

  /// Picks [hero] for the next runs and saves. False if still locked.
  bool selectHero(HeroDef hero) {
    final picked = meta.selectHero(hero);
    if (picked) {
      metaChanged.value++;
      store.save(meta);
    }
    return picked;
  }

  /// Gives back every node of the picked hero's tree and saves.
  int respecSkills() {
    final refund = meta.respecSkills();
    metaChanged.value++;
    store.save(meta);
    return refund;
  }

  /// Picks the companion for the next run (null for none) and saves.
  void selectCompanion(CompanionDef? companion) {
    meta.selectCompanion(companion);
    metaChanged.value++;
    store.save(meta);
  }

  void _handleFinds(Run run) => _handleCardFinds(run);

  int _cardFindsHandled = 0;

  /// Cards dropped by bosses during the run that just ended.
  List<PlayCard> lastRunCards = const [];

  /// Adds cards dropped by bosses to the collection as soon as they drop.
  void _handleCardFinds(Run run) {
    final found = run.cardsFound;
    if (found.length == _cardFindsHandled) return;
    for (final c in found.skip(_cardFindsHandled)) {
      meta.addCard(c);
      add(
        HurtNumber(
          text: 'New card: ${c.name}!',
          position: Vector2(size.x / 2, size.y * 0.18),
          color: Color(c.rarity.color),
          fontSize: 24,
          lifetime: 2.4,
        ),
      );
    }
    _cardFindsHandled = found.length;
    lastRunCards = found;
    metaChanged.value++;
    store.save(meta);
  }

  /// Puts [card] in the deck, or takes it out if it is in, and saves.
  /// False if it can't go in (not owned, or the deck is full).
  bool toggleDeckCard(PlayCard card) {
    final ok = meta.inDeck(card)
        ? meta.removeFromDeck(card)
        : meta.addToDeck(card);
    if (ok) {
      metaChanged.value++;
      store.save(meta);
    }
    return ok;
  }

  /// Buys and opens [pack] with Shards and saves. Null if too expensive.
  PackOpening? openPack(CardPack pack) {
    final opening = meta.openPack(pack, random);
    if (opening != null) {
      metaChanged.value++;
      store.save(meta);
    }
    return opening;
  }

  /// Shows a kill (by tap or by the companion): gold, then the shop or the
  /// next monster.
  void _showKill(Run run, {required int gold, required bool shopOpened}) {
    HapticFeedback.mediumImpact();
    // Challenge runs pay no run Shards: no "+Shards" there.
    if (_challenge == null && gold > 0) {
      add(
        GoldPopup(
          gold: gold,
          position: _monster.position - Vector2(0, _monster.size.y * 0.42),
        ),
      );
    }
    _saveCheckpoints(run);
    if (run.awaitingNext) {
      _monster.defeat();
      if (!run.isOver) overlays.add(stageClearOverlay);
    } else if (run.autoNextPending) {
      // 0.31.0: no button between normal monsters, the next one comes in
      // a moment (see update).
      _monster.defeat();
    } else if (shopOpened) {
      overlays.add(shopOverlay);
    } else {
      _monster.showEnemy(run.enemy);
    }
    _handleFinds(run);
    _raiseHatch();
  }

  /// The boss reward from the last checkpoint reached (for the stage
  /// cleared screen), or null.
  BossReward? lastBossReward;

  /// Saves every boss just beaten in Endless as a checkpoint (0.27.0) and
  /// pays its drop right away, so quitting mid-run never loses it.
  ///
  /// Also counts stages cleared toward the Hero Level, and rolls a Beast
  /// Egg for every boss killed in any mode (0.29.0).
  void _saveCheckpoints(Run run) {
    final cleared = run.kills - _stagesHandled;
    _stagesHandled = run.kills;
    final levels = meta.addStagesCleared(cleared);
    if (levels > 0) _showHeroLevel();
    final beaten = run.takeBossesBeaten();
    for (final _ in beaten) {
      final hatch = meta.rollEgg(random);
      if (hatch != null) {
        pendingHatches.add(hatch);
        if (hatch.isNew) lastRunFound = [...lastRunFound, hatch.companion];
      }
    }
    if (_challenge == null) {
      for (final stage in beaten) {
        final reward = meta.reachCheckpoint(stage, random);
        if (reward != null) lastBossReward = reward;
      }
    }
    if (cleared <= 0 && beaten.isEmpty) return;
    metaChanged.value++;
    store.save(meta);
  }

  /// A short "Hero Lv N" banner when the Hero Level rises.
  void _showHeroLevel() {
    add(
      HurtNumber(
        text: 'Hero Lv ${meta.heroLevel}',
        position: Vector2(size.x / 2, size.y * 0.26),
        color: const Color(0xFFFFC93C),
        fontSize: 24,
        lifetime: 2.0,
      ),
    );
  }

  /// Screenshot builds only: `?egg=7` hatches an egg (seed 7) on load.
  void _debugEgg() {
    if (!const bool.fromEnvironment('DEBUG_TOOLS')) return;
    final seed = int.tryParse(Uri.base.queryParameters['egg'] ?? '');
    if (seed == null) return;
    pendingHatches.add(meta.hatchEgg(Random(seed)));
    _raiseHatch();
  }

  /// Puts the hatch screen on top of every other overlay while eggs wait.
  void _raiseHatch() {
    if (pendingHatches.isEmpty) return;
    overlays
      ..remove(eggOverlay)
      ..add(eggOverlay);
  }

  /// The egg on screen is done: [takeAlong] puts a new companion in the
  /// party. Shows the next egg, if any.
  void finishHatch({bool takeAlong = false}) {
    if (pendingHatches.isEmpty) return;
    final hatch = pendingHatches.removeAt(0);
    if (takeAlong && meta.hasRoomFor(hatch.companion)) {
      meta.toggleCompanion(hatch.companion);
      metaChanged.value++;
      store.save(meta);
    }
    if (pendingHatches.isEmpty) {
      overlays.remove(eggOverlay);
    } else {
      hatchChanged.value++;
    }
  }

  /// The "Next stage" button: on to the upgrade pick (after a boss) or
  /// the next monster, through a rest stop if one comes first.
  void nextStage() {
    final run = _run;
    if (run == null || run.isOver || !run.awaitingNext || isPaused) return;
    if (overlays.isActive(eggOverlay)) return;
    overlays.remove(stageClearOverlay);
    lastBossReward = null;
    final picked = run.nextStage();
    _showRestStop(run);
    if (picked) {
      overlays.add(shopOverlay);
    } else {
      _monster.showEnemy(run.enemy);
    }
  }

  /// Takes the upgrade offer at [index] in the open pick. When no pick is
  /// owed any more, the fight goes on.
  void pickUpgrade(int index) {
    final run = _run;
    if (run == null || !run.buy(index)) return;
    shopChanged.value++;
    if (!run.inShop) {
      overlays.remove(shopOverlay);
      _monster.showEnemy(run.enemy);
    }
  }

  /// Takes the model player's pick (the rarest card, favouring the deck's
  /// lanes) for every pick still owed (the draft's Auto-pick button).
  void autoPick() {
    final run = _run;
    if (run == null) return;
    while (run.inShop) {
      pickUpgrade(run.shop!.autoPick());
    }
  }

  /// Removes [card] from the run deck at the open Card Shop.
  void removeAtShop(PlayCard card) => _afterPick(_run?.removeAtShop(card));

  /// Takes nothing at the open Card Shop.
  void skipPick() => _afterPick(_run?.skipPick());

  void _afterPick(bool? done) {
    final run = _run;
    if (run == null || done != true) return;
    shopChanged.value++;
    if (!run.inShop) {
      overlays.remove(shopOverlay);
      _monster.showEnemy(run.enemy);
    }
  }

  /// Bumped whenever the open pick changes (the pick screen listens).
  final shopChanged = ValueNotifier(0);

  /// A rest stop the hero just walked through: a short banner over the
  /// monster.
  void _showRestStop(Run run) {
    final rest = run.takeRestStop();
    if (rest == null) return;
    final lines = [
      'Rest stop: +${rest.healed} HP',
      for (final r in rest.rewards) r.title,
    ];
    add(
      HurtNumber(
        text: lines.join('\n'),
        position: _monster.position - Vector2(0, _monster.size.y * 0.1),
        color: const Color(0xFFFFD54F),
        fontSize: 24,
        lifetime: 2.6,
      ),
    );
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
    _monster.showEnemy(run.enemy);
  }

  /// Copies the monster's state that the drawing needs from [run].
  void _syncMonster(Run run) {
    _monster
      ..windup = run.special == null
          ? 1 - run.attackTimer / run.attackSeconds
          : 0
      ..special = run.special
      ..armorLeft = run.armorLeft
      ..split = run.hasSplit
      ..frozen = run.isFrozen;
    final s = run.special;
    _weakSpot.open = run.weakSpotOpen;
    if (s != null && s.move == BossMove.emberBreath) {
      final half = _monster.size.x * 0.42;
      _weakSpot.position =
          _monster.position + Vector2(s.weakX * half, s.weakY * half);
    }
  }

  /// Floating text for monster tricks and boss specials.
  void _showEnemyEvents(Run run) {
    for (final e in run.takeEnemyEvents()) {
      final top = _monster.position - Vector2(0, _monster.size.y * 0.35);
      switch (e.kind) {
        case EnemyEventKind.hurt:
          _hud.hurtFlash = 0.15;
          HapticFeedback.heavyImpact();
          add(
            HurtNumber(
              text: e.text,
              position: Vector2(size.x / 2, Hud.heroBarY(size.y) - 20),
            ),
          );
          if (e.revived) {
            add(
              HurtNumber(
                text: 'Phoenix Feather!',
                position: Vector2(size.x / 2, Hud.heroBarY(size.y) - 60),
                blocked: true,
              ),
            );
          }
        case EnemyEventKind.healed:
          add(
            HurtNumber(
              text: e.text,
              position: top,
              color: const Color(0xFF81C784),
              fontSize: 22,
            ),
          );
        case EnemyEventKind.stole:
        case EnemyEventKind.refund:
          add(
            HurtNumber(
              text: e.text,
              position: Vector2(70, 40),
              color: e.kind == EnemyEventKind.refund
                  ? const Color(0xFFFFCA28)
                  : const Color(0xFFFF8A65),
              fontSize: 20,
            ),
          );
        case EnemyEventKind.split:
          _monster.popIn();
          add(
            HurtNumber(
              text: e.text,
              position: top,
              color: const Color(0xFFCE93D8),
              fontSize: 26,
            ),
          );
        case EnemyEventKind.armorBroken:
        case EnemyEventKind.countered:
          HapticFeedback.mediumImpact();
          add(
            HurtNumber(
              text: e.text,
              position: top,
              color: const Color(0xFF80DEEA),
              fontSize: 28,
              lifetime: 1.2,
            ),
          );
        case EnemyEventKind.special:
          HapticFeedback.selectionClick();
          add(
            HurtNumber(
              text: e.text,
              position: Vector2(size.x / 2, size.y * 0.25),
              color: const Color(0xFFFFAB40),
              fontSize: 30,
              lifetime: 1.4,
            ),
          );
      }
    }
  }

  void _onWeakSpotTapped() {
    final run = _run;
    if (run == null || run.isOver || run.inShop) return;
    final result = run.tapWeakSpot();
    if (result == TapResult.ignored) return;
    add(
      DamageNumber(
        damage: result.damage,
        isCrit: true,
        isEcho: false,
        position: _weakSpot.position.clone(),
        drift: 0,
      ),
    );
    _showEnemyEvents(run);
    if (result.killed) {
      _showKill(run, gold: result.gold, shopOpened: result.shopOpened);
    } else {
      _monster.hit(isCrit: true);
    }
  }

  /// Plays the card in hand [slot] (the hand only calls this when its
  /// cost is covered).
  void playCard(int slot) {
    final run = _run;
    if (run == null || run.isOver || run.inShop || isPaused) return;
    final result = run.playCard(slot);
    if (result == null) return;
    _showCardPlay(run, result);
  }

  /// Shows a played card (by the player or by auto-play).
  void _showCardPlay(Run run, CardPlay result) {
    final card = result.card;
    final color = Color(card.type.color);
    HapticFeedback.heavyImpact();
    add(
      AbilityFlash(
        position: _monster.position.clone(),
        radius: _monster.size.x * 0.5,
        color: color,
      ),
    );
    add(
      HurtNumber(
        text: result.echoed ? '${card.name} x2!' : '${card.name}!',
        position: Vector2(size.x / 2, size.y * 0.25),
        color: color,
        fontSize: 32,
        lifetime: 1.2,
      ),
    );
    if (result.healed > 0) {
      add(
        HurtNumber(
          text: '+${result.healed}',
          position: Vector2(size.x / 2, Hud.heroBarY(size.y) - 20),
          color: const Color(0xFF81C784),
          fontSize: 26,
        ),
      );
    }
    if (result.goldGained > 0) {
      add(
        HurtNumber(
          text: '+${shardText(result.goldGained)} Shards',
          position: Vector2(90, 70),
          color: const Color(0xFFFFCA28),
          fontSize: 22,
        ),
      );
    }
    _showEnemyEvents(run);
    _showCompanionActions(run);
    _showAutoAttacks(run);
    if (result.damage > 0) {
      add(
        DamageNumber(
          damage: result.damage,
          isCrit: true,
          isEcho: false,
          position: _monster.position.clone(),
          drift: 0,
        ),
      );
    }
    if (result.killed) {
      _showKill(run, gold: result.gold, shopOpened: result.shopOpened);
    } else if (result.damage > 0) {
      _monster.hit(isCrit: true);
    }
  }

  /// Burn ticks and summon hits.
  void _showCardHits(Run run) {
    for (final h in run.takeCardHits()) {
      if (h.healed > 0) {
        add(
          HurtNumber(
            text: '+${h.healed}',
            position: Vector2(size.x / 2, Hud.heroBarY(size.y) - 20),
            color: const Color(0xFF81C784),
            fontSize: 20,
          ),
        );
      }
      if (h.damage <= 0) continue;
      add(
        HurtNumber(
          text: '${h.damage}',
          position:
              _monster.position +
              Vector2(
                (h.isBurn ? 0.0 : -0.3) * _monster.size.x,
                (h.isBurn ? -0.3 : 0.25) * _monster.size.y,
              ),
          color: Color(h.source.type.color),
          fontSize: 20,
          lifetime: 0.7,
        ),
      );
      if (h.killed) {
        _showKill(run, gold: h.gold, shopOpened: h.shopOpened);
      } else if (!h.isBurn) {
        _monster.hit(isCrit: false);
      }
    }
  }

  /// Tapping the monster does nothing since 0.30.0: cards, bubbles and
  /// the build do the fighting.
  /// Taps hurt the monster only with Tap cards (0.32.0; never in 0.30).
  void _onMonsterTapped(Vector2 at) {
    final run = _run;
    if (run == null || run.isOver || run.inShop || !run.tapsDeal) return;
    final result = run.tap();
    if (result.damage <= 0 && !result.killed) return;
    add(
      DamageNumber(
        damage: result.damage,
        isCrit: result.isCrit,
        isEcho: result.isEcho,
        position: at,
        drift: ((_tapCount++ * 37) % 80) - 40.0,
      ),
    );
    for (final play in run.takeAutoPlays()) {
      _showCardPlay(run, play);
    }
    if (result.killed) {
      _showKill(run, gold: result.gold, shopOpened: result.shopOpened);
    } else {
      _monster.hit(isCrit: result.isCrit);
    }
  }

  int _tapCount = 0;

  /// Tosses the card in hand slot [slot] (swiped down).
  void tossCard(int slot) {
    if (isPaused) return;
    _run?.toss(slot);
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
    if (run.takeAutoAdvanced()) _monster.showEnemy(run.enemy);
    for (final play in run.takeAutoPlays()) {
      _showCardPlay(run, play);
    }
    _showCompanionActions(run);
    _showAutoAttacks(run);
    _showCoinThrows(run);
    _showCardHits(run);
    _syncBubble(run);
    _showEnemyEvents(run);
    _syncMonster(run);
    if (attack.happened) {
      _monster.attack();
      final at = Vector2(size.x / 2, Hud.heroBarY(size.y) - 20);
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
    overlays.removeAll(const [
      runControlsOverlay,
      pauseOverlay,
      stageClearOverlay,
    ]);
    _handleFinds(run);
    _saveCheckpoints(run);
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
      _raiseHatch();
      return;
    }
    _saveCheckpoints(run);
    lastRunWasBest = run.stage - 1 > meta.bestStage;
    lastRunShards = meta.finishRun(
      stageReached: run.stage,
      runShards: run.bonusShards,
    );
    metaChanged.value++;
    store.save(meta);
    overlays.add(runOverOverlay);
    _raiseHatch();
  }

  /// Coin Barrage throws (Hoard engine).
  void _showCoinThrows(Run run) {
    for (final t in run.takeCoinThrows()) {
      add(
        HurtNumber(
          text: '${t.damage}',
          position:
              _monster.position +
              Vector2(-_monster.size.x * 0.05, -_monster.size.y * 0.3),
          color: const Color(0xFFFFCA28),
          fontSize: t.isCrit ? 26 : 21,
          lifetime: 0.7,
        ),
      );
      if (t.killed) {
        _showKill(run, gold: t.gold, shopOpened: t.shopOpened);
      } else {
        _monster.hit(isCrit: t.isCrit);
      }
    }
  }

  /// Moves the bubble event (if any) next to the monster.
  void _syncBubble(Run run) {
    final spot = run.bubble;
    _bubble.spot = spot;
    if (spot == null) return;
    final half = _monster.size.x * 0.62;
    _bubble.position =
        _monster.position + Vector2(spot.x * half, spot.y * half);
  }

  void _onBubbleTapped() {
    final run = _run;
    if (run == null || run.isOver || run.inShop || isPaused) return;
    final at = _bubble.position.clone();
    final result = run.tapBubble();
    if (result == null) return;
    HapticFeedback.mediumImpact();
    _bubble.spot = null;
    switch (result.kind) {
      case BubbleKind.treasure:
        _bubbleText('+${shardText(result.gold)} Shards!', at, result.kind);
      case BubbleKind.haste:
        _bubbleText('Haste!', at, result.kind);
      case BubbleKind.power:
        _bubbleText('Power!', at, result.kind);
      case BubbleKind.heal:
        _bubbleText('+${result.healed} HP', at, result.kind);
      case BubbleKind.burst:
        add(
          DamageNumber(
            damage: result.damage,
            isCrit: true,
            isEcho: false,
            position: at,
            drift: 0,
          ),
        );
        if (result.killed) {
          _showKill(run, gold: result.gold, shopOpened: result.shopOpened);
        } else {
          _monster.hit(isCrit: true);
        }
    }
  }

  void _bubbleText(String text, Vector2 at, BubbleKind kind) {
    add(
      HurtNumber(
        text: text,
        position: at,
        color: BubbleView.colorOf(kind),
        fontSize: 26,
        lifetime: 1.1,
      ),
    );
  }

  /// Turns card auto-play on or off (this run and the next ones) and
  /// saves.
  void setAutoPlayCards(bool on) {
    meta.autoPlayCards = on;
    _run?.autoPlayCards = on;
    metaChanged.value++;
    store.save(meta);
  }

  /// Adds [c] to the party or takes it out, and saves.
  void toggleCompanion(CompanionDef c) {
    meta.toggleCompanion(c);
    metaChanged.value++;
    store.save(meta);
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
        _companions[action.slot.clamp(0, 2)].glow();
        add(
          HurtNumber(
            text: '+${action.amount}',
            position: Vector2(size.x / 2, Hud.heroBarY(size.y) - 20),
            color: const Color(0xFF81C784),
            fontSize: 24,
          ),
        );
        continue;
      }
      _companions[action.slot.clamp(0, 2)].pounce();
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

/// The main menu's pages, in bottom navigation bar order (left to right).
enum HomeTab {
  armory,
  inventory,
  play,
  deck,
  companions,
  skills,

  /// Challenge Road: not in the bottom bar (0.16.0). It is the second way
  /// to play, picked at the top of the Play tab.
  road,
}
