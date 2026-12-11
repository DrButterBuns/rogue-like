import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

/// A number that floats up from a tap and fades out.
class DamageNumber extends PositionComponent {
  DamageNumber({
    required this.damage,
    required this.isCrit,
    required super.position,
    this.isEcho = false,
    this.drift = 0,
    this.label,
  }) : super(anchor: Anchor.center, priority: 10);

  final int damage;
  final bool isCrit;

  /// The tap hit twice (Echo Strike): shown with an "x2" in light blue.
  final bool isEcho;

  /// Text before the number, e.g. "AUTO" for the hero's auto attack.
  final String? label;

  /// Sideways speed, so rapid taps don't stack on top of each other.
  final double drift;

  static const _lifetime = 0.8;
  double _age = 0;
  late final Vector2 _velocity;

  @override
  Future<void> onLoad() async {
    _velocity = Vector2(drift, isCrit ? -160 : -120);
  }

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= _lifetime) {
      removeFromParent();
      return;
    }
    position += _velocity * dt;
    _velocity.y += 140 * dt; // slow down as it rises
  }

  @override
  void render(Canvas canvas) {
    final t = _age / _lifetime;
    final opacity = (1 - t * t).clamp(0.0, 1.0);
    // Pop in slightly larger, then settle.
    final pop = 1 + 0.4 * (1 - (t * 5).clamp(0.0, 1.0));
    final baseSize = isCrit ? 40.0 : 28.0;
    final color = isCrit
        ? const Color(0xFFFFD54F)
        : isEcho
        ? const Color(0xFF80DEEA)
        : const Color(0xFFFFFFFF);
    final paint = TextPaint(
      style: TextStyle(
        fontSize: baseSize * pop,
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
    );
    paint.render(
      canvas,
      '${label == null ? '' : '$label '}$damage${isCrit ? '!' : ''}'
      '${isEcho ? ' x2' : ''}',
      Vector2.zero(),
      anchor: Anchor.center,
    );
  }
}
