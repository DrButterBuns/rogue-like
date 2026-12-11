import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

/// Red damage text that floats up from the hero's HP bar when a monster
/// hits, or blue text for a blocked hit or a revive.
class HurtNumber extends PositionComponent {
  HurtNumber({
    required this.text,
    required super.position,
    this.blocked = false,
  }) : super(anchor: Anchor.center, priority: 10);

  final String text;
  final bool blocked;

  static const _lifetime = 0.9;
  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= _lifetime) {
      removeFromParent();
      return;
    }
    position.y -= 50 * dt;
  }

  @override
  void render(Canvas canvas) {
    final t = _age / _lifetime;
    final opacity = (1 - t * t).clamp(0.0, 1.0);
    final pop = 1 + 0.4 * (1 - (t * 5).clamp(0.0, 1.0));
    final color = blocked ? const Color(0xFF80DEEA) : const Color(0xFFFF5252);
    TextPaint(
      style: TextStyle(
        fontSize: 30 * pop,
        fontWeight: FontWeight.w900,
        color: color.withValues(alpha: opacity),
        shadows: [
          Shadow(
            color: const Color(0xFF000000).withValues(alpha: opacity * 0.8),
            offset: const Offset(2, 2),
            blurRadius: 2,
          ),
        ],
      ),
    ).render(canvas, text, Vector2.zero(), anchor: Anchor.center);
  }
}
