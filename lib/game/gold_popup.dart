import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

import '../logic/balance.dart';

/// "+1.2" Shards (banked dust, 0.27.0: was gold) that rise from a killed
/// monster and fade out.
/// [dust] as Shards for the screen: "0.3", "2".
String shardText(int dust) {
  final v = dust / Balance.dustPerShard;
  return v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

class GoldPopup extends PositionComponent {
  GoldPopup({required this.gold, required super.position})
    : super(anchor: Anchor.center, priority: 11);

  /// Shard dust (10 dust = 1 Shard).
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
        color: const Color(0xFF7FE3FF).withValues(alpha: opacity),
        shadows: [
          Shadow(
            color: const Color(0xFF000000).withValues(alpha: opacity * 0.8),
            offset: const Offset(2, 2),
            blurRadius: 2,
          ),
        ],
      ),
    ).render(
      canvas,
      '+${shardText(gold)} Shards',
      Vector2.zero(),
      anchor: Anchor.center,
    );
  }
}
