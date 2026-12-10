import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

/// "+15 gold" that rises from a killed monster and fades out.
class GoldPopup extends PositionComponent {
  GoldPopup({required this.gold, required super.position})
    : super(anchor: Anchor.center, priority: 11);

  final int gold;

  static const _lifetime = 1.1;
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= _lifetime) {
      removeFromParent();
      return;
    }
    position.y -= 70 * dt;
  }

  @override
  void render(Canvas canvas) {
    final t = _age / _lifetime;
    final opacity = (1 - t * t * t).clamp(0.0, 1.0);
    TextPaint(
      style: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w900,
        color: const Color(0xFFFFCA28).withValues(alpha: opacity),
        shadows: [
          Shadow(
            color: const Color(0xFF000000).withValues(alpha: opacity * 0.8),
            offset: const Offset(2, 2),
            blurRadius: 2,
          ),
        ],
      ),
    ).render(canvas, '+$gold gold', Vector2.zero(), anchor: Anchor.center);
  }
}
