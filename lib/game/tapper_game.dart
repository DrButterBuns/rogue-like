import 'package:flame/game.dart';
import 'package:flutter/services.dart';

import '../logic/run.dart';
import 'damage_number.dart';
import 'hud.dart';
import 'monster.dart';

/// The Flame side of the game. All the rules live in [Run]; this class only
/// turns taps into [Run.tap] calls and draws what the run says.
class TapperGame extends FlameGame {
  static const startOverlay = 'start';
  static const runOverOverlay = 'runOver';

  Run? _run;
  Run? get run => _run;

  /// Best stage reached since the app was opened (not saved yet).
  int bestStage = 0;

  late final Monster _monster = Monster(onTapped: _onMonsterTapped);
  Monster get monster => _monster;
  late final Hud _hud = Hud(runProvider: () => _run);
  int _tapCount = 0;

  @override
  Color backgroundColor() => const Color(0xFF263238);

  @override
  Future<void> onLoad() async {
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
    final side = (size.x < size.y ? size.x : size.y) * 0.7;
    _monster
      ..size = Vector2.all(side)
      ..position = Vector2(size.x / 2, size.y * 0.5);
    _hud.monsterBottom = _monster.position.y + side / 2;
  }

  /// Starts a fresh run (from the start or run-over screen).
  void startRun() {
    _run = Run();
    _monster.showStage(1, isBoss: _run!.isBoss);
    children.whereType<DamageNumber>().forEach((d) => d.removeFromParent());
    overlays
      ..remove(startOverlay)
      ..remove(runOverOverlay);
  }

  void _onMonsterTapped(Vector2 at) {
    final run = _run;
    if (run == null || run.isOver) return;
    final result = run.tap();
    add(
      DamageNumber(
        damage: result.damage,
        isCrit: result.isCrit,
        position: at,
        drift: ((_tapCount++ * 37) % 80) - 40.0,
      ),
    );
    if (result.killed) {
      HapticFeedback.mediumImpact();
      _monster.showStage(run.stage, isBoss: run.isBoss);
    } else {
      _monster.hit(isCrit: result.isCrit);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final run = _run;
    if (run == null || run.isOver) return;
    run.tick(dt);
    if (run.isOver) {
      if (run.stage > bestStage) bestStage = run.stage;
      overlays.add(runOverOverlay);
    }
  }
}
