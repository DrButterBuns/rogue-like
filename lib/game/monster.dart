import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

/// Placeholder monster: a blob drawn with shapes, no art files needed.
///
/// Tapping anywhere on it calls [onTapped] with the tap position (in game
/// coordinates) so the game can spawn a damage number there.
class Monster extends PositionComponent with TapCallbacks {
  Monster({required this.onTapped}) : super(anchor: Anchor.center);

  final void Function(Vector2 tapPosition) onTapped;

  int _stage = 1;
  bool _isBoss = false;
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

  /// Show the monster for a new stage (pops in).
  void showStage(int stage, {required bool isBoss}) {
    _stage = stage;
    _isBoss = isBoss;
    _spawn = 0;
    _hitFlash = 0;
    _squash = 0;
  }

  /// Visual reaction to a tap.
  void hit({required bool isCrit}) {
    _hitFlash = isCrit ? 0.1 : 0.06;
    _squash = isCrit ? 1 : 0.6;
  }

  @override
  bool containsLocalPoint(Vector2 point) {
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
  }

  Color get _bodyColor {
    if (_isBoss) return const Color(0xFFD32F2F);
    final hue = (_stage * 47.0 + 120) % 360;
    return HSVColor.fromAHSV(1, hue, 0.55, 0.85).toColor();
  }

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    canvas.save();
    canvas.translate(w / 2, h / 2);

    // Pop-in (overshoot) + idle bob + squash from hits.
    final s = _spawn;
    final pop = s < 1 ? 1.15 * sin(s * pi / 2) + 0.15 * (1 - s) : 1.0;
    final bob = sin(_time * 3) * 0.02;
    // Swells in the last quarter before a hit, then lunges forward.
    final swell = windup > 0.75 ? (windup - 0.75) * 0.3 : 0.0;
    final lunge = sin(_lunge * pi) * 0.18;
    final grow = 1 + swell + lunge;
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

    // Horns for bosses.
    if (_isBoss) {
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
      width: r * (_isBoss ? 0.9 : 0.6),
      height: r * 0.3,
    );
    canvas.drawArc(mouth, 0, pi, true, dark);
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

    canvas.restore();
  }
}
