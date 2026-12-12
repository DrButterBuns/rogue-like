import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

/// Ember Breath's glowing weak spot. The game moves it onto the boss and
/// shows it while [open]; tapping it calls [onTapped].
class WeakSpot extends PositionComponent with TapCallbacks {
  WeakSpot({required this.onTapped})
    : super(anchor: Anchor.center, size: Vector2.all(72), priority: 4);

  final void Function() onTapped;

  /// True while it can be tapped (set by the game every frame).
  bool open = false;
  double _time = 0;

  @override
  bool containsLocalPoint(Vector2 point) =>
      open && point.distanceTo(size / 2) <= size.x * 0.6;

  @override
  void onTapDown(TapDownEvent event) {
    if (open) onTapped();
  }

  @override
  void update(double dt) {
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    if (!open) return;
    final c = Offset(size.x / 2, size.y / 2);
    final pulse = 1 + 0.15 * sin(_time * 12);
    final r = size.x * 0.32 * pulse;
    canvas.drawCircle(c, r * 1.6, Paint()..color = const Color(0x55FFEB3B));
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFC107));
    canvas.drawCircle(c, r * 0.5, Paint()..color = const Color(0xFFFFFDE7));
    canvas.drawCircle(
      c,
      r * 1.25,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }
}
