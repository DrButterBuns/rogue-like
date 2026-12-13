import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../logic/enemies.dart';

/// Placeholder monster: a blob drawn with shapes, no art files needed.
/// Each [EnemyDef] gets its own color and a few features (shell, wings,
/// leaf...), and boss specials show on the body (thorns, shield...).
///
/// Tapping anywhere on it calls [onTapped] with the tap position (in game
/// coordinates) so the game can spawn a damage number there.
class Monster extends PositionComponent with TapCallbacks {
  Monster({required this.onTapped}) : super(anchor: Anchor.center);

  final void Function(Vector2 tapPosition) onTapped;

  EnemyDef _enemy = EnemyCatalog.pebbleGrub;
  EnemyDef get enemy => _enemy;

  /// The boss special in progress (set by the game every frame).
  BossSpecial? special;

  /// Shell Beetle hits left before its shell cracks (set every frame).
  int armorLeft = 0;

  /// True once a Twin Slime has split (set every frame).
  bool split = false;

  /// True while Frost Nova holds the monster (set every frame).
  bool frozen = false;
  double _hitFlash = 0; // seconds of white flash left
  double _squash = 0; // 0..1, how squashed from the last hit
  double _spawn = 1; // 0..1, pop-in animation progress
  double _time = 0;
  double _lunge = 0; // 0..1, the monster lunging at the hero

  /// 0..1, how close the next attack is. Set by the game every frame.
  double windup = 0;

  /// Visual for the monster hitting the hero.
  void attack() {
    _lunge = 1;
  }

  /// True once the monster is beaten and the stage waits for "Next
  /// stage": it shrinks away and can't be tapped.
  bool get defeated => _defeated;
  bool _defeated = false;
  double _fade = 1; // 1 = fully shown, 0 = gone

  /// The monster was beaten (the run waits for the Next stage button).
  void defeat() {
    _defeated = true;
    special = null;
  }

  /// Show the monster for a new stage (pops in).
  void showEnemy(EnemyDef enemy) {
    _defeated = false;
    _fade = 1;
    _enemy = enemy;
    special = null;
    split = false;
    _spawn = 0;
    _hitFlash = 0;
    _squash = 0;
  }

  /// Pops the monster in again (a Twin Slime splitting).
  void popIn() {
    _spawn = 0;
  }

  /// Visual reaction to a tap.
  void hit({required bool isCrit}) {
    _hitFlash = isCrit ? 0.1 : 0.06;
    _squash = isCrit ? 1 : 0.6;
  }

  @override
  bool containsLocalPoint(Vector2 point) {
    if (_defeated) return false;
    // Generous circular hit area.
    final c = size / 2;
    return point.distanceTo(c) <= size.x * 0.55;
  }

  @override
  void onTapDown(TapDownEvent event) {
    onTapped(event.canvasPosition);
  }

  @override
  void update(double dt) {
    _time += dt;
    _hitFlash = max(0, _hitFlash - dt);
    _squash = max(0, _squash - dt * 6);
    _spawn = min(1, _spawn + dt * 4);
    _lunge = max(0, _lunge - dt * 4);
    if (_defeated) _fade = max(0, _fade - dt * 5);
  }

  Color get _bodyColor => Color(_enemy.color);

  @override
  void render(Canvas canvas) {
    if (_defeated && _fade <= 0) return;
    final w = size.x;
    final h = size.y;
    canvas.save();
    canvas.translate(w / 2, h / 2);
    if (_defeated) canvas.scale(_fade, _fade);

    // Pop-in (overshoot) + idle bob + squash from hits.
    final s = _spawn;
    final pop = s < 1 ? 1.15 * sin(s * pi / 2) + 0.15 * (1 - s) : 1.0;
    final bob = frozen ? 0.0 : sin(_time * 3) * 0.02;
    // Swells in the last quarter before a hit, then lunges forward.
    final swell = windup > 0.75 ? (windup - 0.75) * 0.3 : 0.0;
    final lunge = sin(_lunge * pi) * 0.18;
    var grow = 1 + swell + lunge;
    if (split) grow *= 0.75;
    // Ground Slam: rises and shakes as the slam winds up.
    final sp = special;
    var shakeX = 0.0;
    if (sp != null && sp.move == BossMove.groundSlam) {
      canvas.translate(0, -h * 0.12 * sp.progress);
      shakeX = sin(_time * 60) * w * 0.015 * sp.progress;
      grow *= 1 + 0.08 * sp.progress;
    }
    canvas.translate(shakeX, 0);
    final sx = pop * grow * (1 + _squash * 0.12 + bob);
    final sy = pop * grow * (1 - _squash * 0.12 - bob);
    canvas.translate(0, lunge * h * 0.4);
    canvas.scale(sx, sy);

    final r = w * 0.42;
    final flashing = _hitFlash > 0;
    final body = Paint()
      ..color = flashing ? const Color(0xFFFFFFFF) : _bodyColor;
    final dark = Paint()..color = const Color(0xFF1A1A1A);
    final white = Paint()..color = const Color(0xFFFFFFFF);

    // Shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, r * 1.05),
        width: r * 1.6,
        height: r * 0.3,
      ),
      Paint()..color = const Color(0x55000000),
    );

    _drawBehind(canvas, r);

    // Horns for the Ember Wyrm.
    if (_enemy == EnemyCatalog.emberWyrm) {
      final horn = Paint()..color = const Color(0xFFEEE0C0);
      for (final side in [-1.0, 1.0]) {
        final path = Path()
          ..moveTo(side * r * 0.35, -r * 0.8)
          ..lineTo(side * r * 0.85, -r * 1.35)
          ..lineTo(side * r * 0.75, -r * 0.6)
          ..close();
        canvas.drawPath(path, horn);
      }
    }

    // Body.
    canvas.drawCircle(Offset.zero, r, body);
    // Belly highlight.
    canvas.drawCircle(
      Offset(-r * 0.3, -r * 0.35),
      r * 0.25,
      Paint()..color = const Color(0x33FFFFFF),
    );
    if (!flashing) _drawFront(canvas, r);
    _drawShield(canvas, r);

    // Eyes (squint when hit).
    final eyeY = -r * 0.15;
    for (final side in [-1.0, 1.0]) {
      final c = Offset(side * r * 0.35, eyeY);
      if (flashing) {
        canvas.drawLine(
          c.translate(-r * 0.12, -r * 0.05),
          c.translate(r * 0.12, r * 0.05 * side),
          dark..strokeWidth = r * 0.06,
        );
      } else {
        canvas.drawCircle(c, r * 0.17, white);
        canvas.drawCircle(c.translate(0, r * 0.03), r * 0.08, dark);
      }
    }

    // Mouth with teeth.
    final mouth = Rect.fromCenter(
      center: Offset(0, r * 0.35),
      width: r * (_enemy.isBoss ? 0.9 : 0.6),
      height: r * 0.3,
    );
    final breathing =
        special?.move == BossMove.emberBreath && (special?.active ?? false);
    canvas.drawArc(
      mouth,
      0,
      pi,
      true,
      breathing
          ? (Paint()
              ..color = Color.lerp(
                const Color(0xFFFF6D00),
                const Color(0xFFFFEB3B),
                (sin(_time * 20) + 1) / 2,
              )!)
          : dark,
    );
    final tooth = Paint()..color = const Color(0xFFFFFFFF);
    for (final side in [-1.0, 1.0]) {
      final x = side * mouth.width * 0.25;
      final path = Path()
        ..moveTo(x - r * 0.06, mouth.center.dy)
        ..lineTo(x + r * 0.06, mouth.center.dy)
        ..lineTo(x, mouth.center.dy + r * 0.1)
        ..close();
      canvas.drawPath(path, tooth);
    }

    // Frost Nova: an icy shell over the whole monster.
    if (frozen) {
      canvas.drawCircle(
        Offset.zero,
        r * 1.08,
        Paint()..color = const Color(0x664FC3F7),
      );
      canvas.drawCircle(
        Offset.zero,
        r * 1.08,
        Paint()
          ..color = const Color(0xCCE1F5FE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      final shard = Paint()..color = const Color(0xDDE1F5FE);
      for (var i = 0; i < 6; i++) {
        final ang = i * pi / 3 + 0.3;
        final tip = Offset(cos(ang), sin(ang)) * r * 1.22;
        final base = Offset(cos(ang), sin(ang)) * r * 0.98;
        final side = Offset(-sin(ang), cos(ang)) * r * 0.06;
        canvas.drawPath(
          Path()
            ..moveTo(base.dx + side.dx, base.dy + side.dy)
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(base.dx - side.dx, base.dy - side.dy)
            ..close(),
          shard,
        );
      }
    }

    canvas.restore();
  }

  /// Features drawn behind the body (wings, thorns, ears).
  void _drawBehind(Canvas canvas, double r) {
    final sp = special;
    switch (_enemy.id) {
      case 'needle_wasp':
      case 'hive_mother':
        final flap = sin(_time * 30) * 0.25;
        final wing = Paint()..color = const Color(0x88E1F5FE);
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(side * r * 0.7, -r * 0.6);
          canvas.rotate(side * (0.5 + flap));
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: r * 0.9,
              height: r * 0.45,
            ),
            wing,
          );
          canvas.restore();
        }
      case 'pocket_rat':
        final ear = Paint()..color = _bodyColor;
        final inner = Paint()..color = const Color(0xFFF8BBD0);
        for (final side in [-1.0, 1.0]) {
          final c = Offset(side * r * 0.62, -r * 0.78);
          canvas.drawCircle(c, r * 0.3, ear);
          canvas.drawCircle(c, r * 0.18, inner);
        }
      case 'bramble_knight':
        // Thorns: short normally, long when the bloom is up.
        final out = sp == null
            ? 0.12
            : sp.warning
            ? 0.12 +
                  0.15 *
                      (1 -
                          (sp.timeLeft - sp.activeSeconds) /
                              max(0.01, sp.warnSeconds))
            : 0.45;
        final thorn = Paint()
          ..color = sp != null && sp.active
              ? const Color(0xFFC5E1A5)
              : const Color(0xFF33691E);
        const n = 14;
        for (var i = 0; i < n; i++) {
          final a = i * 2 * pi / n + 0.2;
          final dir = Offset(cos(a), sin(a));
          final side = Offset(-dir.dy, dir.dx) * (r * 0.09);
          final base = dir * (r * 0.92);
          final tip = dir * (r * (1 + out));
          canvas.drawPath(
            Path()
              ..moveTo(base.dx + side.dx, base.dy + side.dy)
              ..lineTo(tip.dx, tip.dy)
              ..lineTo(base.dx - side.dx, base.dy - side.dy)
              ..close(),
            thorn,
          );
        }
    }
  }

  /// Features drawn on top of the body (shell, leaf, stripes, cracks).
  void _drawFront(Canvas canvas, double r) {
    final dark = Paint()..color = const Color(0x44000000);
    switch (_enemy.id) {
      case 'pebble_grub':
        // A pebble helmet.
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(0, -r * 0.55),
            width: r * 1.3,
            height: r * 0.9,
          ),
          pi,
          pi,
          true,
          Paint()..color = const Color(0xFF9E9E9E),
        );
      case 'shell_beetle':
        final shell = Paint()..color = const Color(0xFF2E4A66);
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * 1.02),
          pi * 1.05,
          pi * 0.9,
          true,
          shell,
        );
        final line = Paint()
          ..color = const Color(0xFF90CAF9)
          ..strokeWidth = r * 0.04
          ..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(0, -r), Offset(0, -r * 0.1), line);
        if (armorLeft <= 0) {
          // Cracked shell.
          final crack = Paint()
            ..color = const Color(0xFF111111)
            ..strokeWidth = r * 0.05
            ..style = PaintingStyle.stroke;
          canvas.drawPath(
            Path()
              ..moveTo(-r * 0.5, -r * 0.8)
              ..lineTo(-r * 0.3, -r * 0.5)
              ..lineTo(-r * 0.45, -r * 0.3)
              ..moveTo(r * 0.55, -r * 0.7)
              ..lineTo(r * 0.35, -r * 0.45),
            crack,
          );
        }
      case 'needle_wasp':
        for (final y in [0.15, 0.55]) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(0, r * y + r * 0.2),
              width: r * 1.7,
              height: r * 0.16,
            ),
            dark,
          );
        }
        canvas.drawPath(
          Path()
            ..moveTo(-r * 0.1, r * 0.95)
            ..lineTo(r * 0.1, r * 0.95)
            ..lineTo(0, r * 1.3)
            ..close(),
          Paint()..color = const Color(0xFF212121),
        );
      case 'moss_mender':
        canvas.save();
        canvas.translate(r * 0.1, -r * 1.0);
        canvas.rotate(-0.5);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: r * 0.35,
            height: r * 0.7,
          ),
          Paint()..color = const Color(0xFF2E7D32),
        );
        canvas.restore();
        final fuzz = Paint()..color = const Color(0x33FFFFFF);
        for (var i = 0; i < 8; i++) {
          final a = i * 0.8;
          canvas.drawCircle(
            Offset(cos(a) * r * 0.7, sin(a) * r * 0.7),
            r * 0.07,
            fuzz,
          );
        }
      case 'twin_slime':
        final core = Paint()..color = const Color(0x66FFFFFF);
        canvas.drawCircle(Offset(-r * 0.3, r * 0.6), r * 0.14, core);
        if (!split) {
          canvas.drawCircle(Offset(r * 0.3, r * 0.6), r * 0.14, core);
        }
      case 'pocket_rat':
        final sack = Offset(r * 0.85, r * 0.55);
        canvas.drawCircle(
          sack,
          r * 0.32,
          Paint()..color = const Color(0xFF795548),
        );
        canvas.drawCircle(
          sack,
          r * 0.14,
          Paint()..color = const Color(0xFFFFCA28),
        );
      case 'stone_colossus':
        final crack = Paint()
          ..color = const Color(0x88000000)
          ..strokeWidth = r * 0.04
          ..style = PaintingStyle.stroke;
        canvas.drawPath(
          Path()
            ..moveTo(-r * 0.7, -r * 0.5)
            ..lineTo(-r * 0.45, -r * 0.6)
            ..lineTo(-r * 0.3, -r * 0.85)
            ..moveTo(r * 0.75, r * 0.1)
            ..lineTo(r * 0.5, r * 0.3)
            ..lineTo(r * 0.6, r * 0.55),
          crack,
        );
      case 'ember_wyrm':
        final glow = Paint()..color = const Color(0x99FFAB40);
        for (var i = 0; i < 6; i++) {
          final a = i * 1.1 + 0.4;
          canvas.drawCircle(
            Offset(cos(a) * r * 0.65, sin(a) * r * 0.55 + r * 0.1),
            r * 0.06,
            glow,
          );
        }
      case 'hive_mother':
        final crown = Paint()..color = const Color(0xFFFFD54F);
        canvas.drawPath(
          Path()
            ..moveTo(-r * 0.4, -r * 0.85)
            ..lineTo(-r * 0.4, -r * 1.2)
            ..lineTo(-r * 0.2, -r * 1.0)
            ..lineTo(0, -r * 1.3)
            ..lineTo(r * 0.2, -r * 1.0)
            ..lineTo(r * 0.4, -r * 1.2)
            ..lineTo(r * 0.4, -r * 0.85)
            ..close(),
          crown,
        );
        for (final y in [0.35, 0.65]) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(0, r * y),
              width: r * 1.5,
              height: r * 0.12,
            ),
            dark,
          );
        }
    }
  }

  /// Brood Shield: a wax bubble around the boss.
  void _drawShield(Canvas canvas, double r) {
    final sp = special;
    if (sp != null && sp.move == BossMove.broodShield && sp.shieldHp > 0) {
      final share = sp.shieldHp / max(1, sp.shieldMax);
      canvas.drawCircle(
        Offset.zero,
        r * 1.25,
        Paint()
          ..color = Color.fromARGB((60 + 80 * share).round(), 79, 195, 247),
      );
      canvas.drawCircle(
        Offset.zero,
        r * 1.25,
        Paint()
          ..color = const Color(0xFFB3E5FC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.05,
      );
    }
  }
}
