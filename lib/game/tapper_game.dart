import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/meta_store.dart';
import '../logic/meta.dart';
import '../logic/run.dart';
import 'damage_number.dart';
import 'gold_popup.dart';
import 'hurt_number.dart';
import 'hud.dart';
import 'monster.dart';

/// The Flame side of the game. All the rules live in [Run]; this class only
/// turns taps into [Run.tap] calls and draws what the run says.
class TapperGame extends FlameGame {
  static const startOverlay = 'start';
  static const runOverOverlay = 'runOver';
  static const shopOverlay = 'shop';
  static const upgradesOverlay = 'upgrades';

  TapperGame({MetaStore? store}) : store = store ?? PrefsMetaStore();

  /// Where Shards and upgrade levels are saved between sessions.
  final MetaStore store;

  /// Shards, upgrade levels and best stage. Loaded in [onLoad].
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

  /// The overlay to go back to when the upgrades screen closes.
  String _upgradesReturnTo = startOverlay;

  late final Monster _monster = Monster(onTapped: _onMonsterTapped);
  Monster get monster => _monster;
  late final Hud _hud = Hud(runProvider: () => _run);
  int _tapCount = 0;

  @override
  Color backgroundColor() => const Color(0xFF263238);

  @override
  Future<void> onLoad() async {
    meta = await store.load();
    metaChanged.value++;
    add(_monster);
    add(_hud);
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
  }

  /// Starts a fresh run (from the start or run-over screen).
  void startRun() {
    _run = Run(meta: meta.bonuses);
    _monster.showStage(1, isBoss: _run!.isBoss);
    children.whereType<DamageNumber>().forEach((d) => d.removeFromParent());
    children.whereType<GoldPopup>().forEach((g) => g.removeFromParent());
    children.whereType<HurtNumber>().forEach((h) => h.removeFromParent());
    overlays
      ..remove(startOverlay)
      ..remove(runOverOverlay)
      ..remove(shopOverlay)
      ..remove(upgradesOverlay);
  }

  /// Opens the permanent upgrades screen from the start or run-over screen.
  void openUpgrades() {
    _upgradesReturnTo = overlays.isActive(runOverOverlay)
        ? runOverOverlay
        : startOverlay;
    overlays
      ..remove(startOverlay)
      ..remove(runOverOverlay)
      ..add(upgradesOverlay);
  }

  /// Goes back from the upgrades screen.
  void closeUpgrades() {
    overlays
      ..remove(upgradesOverlay)
      ..add(_upgradesReturnTo);
  }

  /// Buys the next level of [upgrade] with Shards and saves.
  bool buyUpgrade(UpgradeDef upgrade) {
    final bought = meta.buy(upgrade);
    if (bought) {
      metaChanged.value++;
      store.save(meta);
    }
    return bought;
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
      HapticFeedback.mediumImpact();
      add(
        GoldPopup(
          gold: result.gold,
          position: _monster.position - Vector2(0, _monster.size.y * 0.42),
        ),
      );
      if (result.shopOpened) {
        overlays.add(shopOverlay);
      } else {
        _monster.showStage(run.stage, isBoss: run.isBoss);
      }
    } else {
      _monster.hit(isCrit: result.isCrit);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final run = _run;
    if (run == null || run.isOver) return;
    final attack = run.tick(dt);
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
      if (attack.revived) {
        add(
          HurtNumber(
            text: 'Second Wind!',
            position: at - Vector2(0, 40),
            blocked: true,
          ),
        );
      }
    }
    if (run.isOver) {
      lastRunWasBest = run.stage > meta.bestStage;
      lastRunShards = meta.finishRun(
        stageReached: run.stage,
        bossesKilled: run.bossesKilled,
      );
      metaChanged.value++;
      store.save(meta);
      overlays.add(runOverOverlay);
    }
  }
}
