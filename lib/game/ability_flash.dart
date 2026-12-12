import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

/// A quick burst of color over the monster when an ability fires: a filled
/// flash plus a ring that grows and fades.
class AbilityFlash extends PositionComponent {
  AbilityFlash({
    required Vector2 position,
    required this.radius,
    required this.color,
  }) : super(position: position, anchor: Anchor.center, priority: 3);

  final double radius;
  final Color color;
  static const _life = 0.5;
  double _t = 0;

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final p = (_t / _life).clamp(0.0, 1.0);
    final fade = 1 - p;
    canvas.drawCircle(
      Offset.zero,
      radius * (0.6 + 0.5 * p),
      Paint()..color = color.withValues(alpha: 0.35 * fade),
    );
    canvas.drawCircle(
      Offset.zero,
      radius * (0.8 + 0.7 * p),
      Paint()
        ..color = color.withValues(alpha: fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * fade + 2,
    );
  }
}
