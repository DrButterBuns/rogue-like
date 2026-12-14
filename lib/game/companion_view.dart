import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

import '../logic/companions.dart';
import '../logic/run.dart';

/// Color for a companion, by role. Shared with the roster screen.
Color companionColor(CompanionRole role) => switch (role) {
  CompanionRole.attacker => const Color(0xFFFF7043),
  CompanionRole.healer => const Color(0xFF81C784),
  CompanionRole.crit => const Color(0xFF9575CD),
  CompanionRole.gold => const Color(0xFFFFCA28),
  CompanionRole.guard => const Color(0xFF90A4AE),
};

/// The active companion on the combat screen: a placeholder creature drawn
/// with shapes, its name and level, and a ring that fills up to its next
/// bite or heal. Draws nothing when the run has no companion.
class CompanionView extends PositionComponent {
  CompanionView({required this.runProvider, this.slot = 0})
    : super(anchor: Anchor.center, priority: 4);

  final Run? Function() runProvider;

  /// Which member of the party this draws (0 = the lead; Pack engine).
  final int slot;

  double _time = 0;
  double _pounce = 0; // 0..1, the companion jumping at the monster
  double _glow = 0; // 0..1, healing glow

  static final _nameText = TextPaint(
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      color: Color(0xFFFFFFFF),
    ),
  );

  void pounce() => _pounce = 1;
  void glow() => _glow = 1;

  @override
  void update(double dt) {
    _time += dt;
    _pounce = max(0, _pounce - dt * 5);
    _glow = max(0, _glow - dt * 2.5);
  }

  @override
  void render(Canvas canvas) {
    final run = runProvider();
    if (run == null || slot >= run.party.length) return;
    final member = run.party[slot];
    final companion = member.companion;
    final def = companion.def;
    final color = companionColor(def.role);
    final r = size.x / 2;
    final bob = sin(_time * 3) * 3;
    final jump = -sin(_pounce * pi) * 18;
    final c = Offset(r, r + bob + jump);

    if (_glow > 0) {
      canvas.drawCircle(
        c,
        r * (1 + 0.4 * (1 - _glow)),
        Paint()..color = const Color(0xFF81C784).withValues(alpha: 0.5 * _glow),
      );
    }

    // Body, ears, eyes.
    final body = Paint()..color = color;
    canvas.drawCircle(c, r * 0.72, body);
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(c.dx + side * r * 0.25, c.dy - r * 0.55)
        ..lineTo(c.dx + side * r * 0.62, c.dy - r * 0.95)
        ..lineTo(c.dx + side * r * 0.65, c.dy - r * 0.35)
        ..close();
      canvas.drawPath(ear, body);
      canvas.drawCircle(
        Offset(c.dx + side * r * 0.25, c.dy - r * 0.1),
        r * 0.12,
        Paint()..color = const Color(0xFF212121),
      );
    }

    // Ring that fills up to the next action (attackers and healers only).
    final stats = member.stats;
    if (stats.acts) {
      final frac = (1 - member.timer / run.companionActionSecondsOf(member))
          .clamp(0.0, 1.0);
      final rect = Rect.fromCircle(center: Offset(r, r), radius: r * 0.95);
      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x44FFFFFF),
      );
      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi * frac,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }

    _nameText.render(
      canvas,
      'Lv ${companion.level}',
      Vector2(r, -2),
      anchor: Anchor.bottomCenter,
    );
  }
}
