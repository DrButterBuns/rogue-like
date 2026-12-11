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
    this.color,
    this.fontSize = 30,
    this.lifetime = 0.9,
  }) : super(anchor: Anchor.center, priority: 10);

  final String text;
  final bool blocked;

  /// Overrides the red / blue color (companion bites, heals, finds).
  final Color? color;
  final double fontSize;
  final double lifetime;

  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }
    position.y -= 50 * dt;
  }

  @override
  void render(Canvas canvas) {
    final t = _age / lifetime;
    final opacity = (1 - t * t).clamp(0.0, 1.0);
    final pop = 1 + 0.4 * (1 - (t * 5).clamp(0.0, 1.0));
    final color =
        this.color ??
        (blocked ? const Color(0xFF80DEEA) : const Color(0xFFFF5252));
    TextPaint(
      style: TextStyle(
        fontSize: fontSize * pop,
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
