import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../logic/run.dart';
import '../ui/style.dart';

/// A bubble (0.30.0; goblins and orbs before) that floats up near the
/// monster for a few seconds. Popping it gives a short boost; ignoring it
/// costs nothing. The game moves it and sets [spot] every frame.
class BubbleView extends PositionComponent with TapCallbacks {
  BubbleView({required this.onTapped})
    : super(anchor: Anchor.center, size: Vector2.all(76), priority: 6);

  final void Function() onTapped;

  /// The event on screen, or null (nothing drawn, taps fall through).
  Bubble? spot;
  double _time = 0;

  @override
  bool containsLocalPoint(Vector2 point) =>
      spot != null && point.distanceTo(size / 2) <= size.x * 0.65;

  @override
  void onTapDown(TapDownEvent event) {
    if (spot != null) onTapped();
  }

  @override
  void update(double dt) {
    _time += dt;
  }

  static Color colorOf(BubbleKind kind) => switch (kind) {
    BubbleKind.burst => const Color(0xFFFF7043),
    BubbleKind.treasure => const Color(0xFFFFCA28),
    BubbleKind.haste => const Color(0xFF4FC3F7),
    BubbleKind.heal => const Color(0xFF66BB6A),
    BubbleKind.power => const Color(0xFFB388FF),
  };

  @override
  void render(Canvas canvas) {
    final s = spot;
    if (s == null) return;
    final c = Offset(size.x / 2, size.y / 2 + sin(_time * 3) * 5);
    final r = size.x * 0.36;
    final color = colorOf(s.kind);
    // A glassy bubble: soft fill, ink rim, a shine.
    canvas.drawCircle(c, r + 3, Paint()..color = Palette.ink);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [Color.lerp(color, const Color(0xFFFFFFFF), 0.6)!, color],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: c.translate(-r * 0.38, -r * 0.45),
        width: r * 0.55,
        height: r * 0.32,
      ),
      Paint()..color = const Color(0xCCFFFFFF),
    );
    _icon(canvas, s.kind, c, r * 0.5);
    // A ring that runs down until it floats away.
    final left = (s.timeLeft / s.seconds).clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r + 8),
      -pi / 2,
      2 * pi * left,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF),
    );
  }

  /// A simple ink symbol for each kind.
  static void _icon(Canvas canvas, BubbleKind kind, Offset c, double r) {
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (kind) {
      case BubbleKind.burst:
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final a = -pi / 2 + i * pi / 5;
          final rr = i.isEven ? r : r * 0.45;
          final p = c + Offset(cos(a) * rr, sin(a) * rr);
          i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
        }
        star.close();
        canvas.drawPath(star, ink);
      case BubbleKind.treasure:
        final gem = Path()
          ..moveTo(c.dx - r, c.dy - r * 0.3)
          ..lineTo(c.dx - r * 0.5, c.dy - r * 0.8)
          ..lineTo(c.dx + r * 0.5, c.dy - r * 0.8)
          ..lineTo(c.dx + r, c.dy - r * 0.3)
          ..lineTo(c.dx, c.dy + r)
          ..close();
        canvas.drawPath(gem, ink);
      case BubbleKind.haste:
        for (final dx in [-0.45, 0.25]) {
          final chev = Path()
            ..moveTo(c.dx + (dx - 0.3) * r, c.dy - r * 0.7)
            ..lineTo(c.dx + (dx + 0.3) * r, c.dy)
            ..lineTo(c.dx + (dx - 0.3) * r, c.dy + r * 0.7);
          canvas.drawPath(chev, ink);
        }
      case BubbleKind.heal:
        canvas.drawLine(c.translate(0, -r * 0.8), c.translate(0, r * 0.8), ink);
        canvas.drawLine(c.translate(-r * 0.8, 0), c.translate(r * 0.8, 0), ink);
      case BubbleKind.power:
        final up = Path()
          ..moveTo(c.dx - r * 0.7, c.dy + r * 0.1)
          ..lineTo(c.dx, c.dy - r * 0.8)
          ..lineTo(c.dx + r * 0.7, c.dy + r * 0.1);
        canvas.drawPath(up, ink);
        canvas.drawLine(
          c.translate(0, -r * 0.7),
          c.translate(0, r * 0.85),
          ink,
        );
    }
  }
}
