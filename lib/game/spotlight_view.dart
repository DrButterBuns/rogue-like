import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

import '../logic/run.dart';
import '../ui/style.dart';

/// A spotlight event (0.25.0): a treasure goblin, rally star or power orb
/// that pops up near the monster for a few seconds. Tapping it is the
/// best use of a tap; ignoring it costs nothing. The game moves it and
/// sets [spot] every frame.
class SpotlightView extends PositionComponent with TapCallbacks {
  SpotlightView({required this.onTapped})
    : super(anchor: Anchor.center, size: Vector2.all(76), priority: 6);

  final void Function() onTapped;

  /// The event on screen, or null (nothing drawn, taps fall through).
  Spotlight? spot;
  double _time = 0;

  static final _hintText = TextPaint(
    style: const TextStyle(
      fontSize: 13,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: kOutline,
    ),
  );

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

  static Color colorOf(SpotlightKind kind) => switch (kind) {
    SpotlightKind.goblin => const Color(0xFFFFCA28),
    SpotlightKind.star => const Color(0xFFFF7043),
    SpotlightKind.orb => const Color(0xFFB388FF),
  };

  @override
  void render(Canvas canvas) {
    final s = spot;
    if (s == null) return;
    final c = Offset(size.x / 2, size.y / 2 + sin(_time * 6) * 4);
    final r = size.x * 0.3;
    final color = colorOf(s.kind);
    canvas.drawCircle(
      c,
      r * 1.7,
      Paint()..color = color.withValues(alpha: 0.25),
    );
    switch (s.kind) {
      case SpotlightKind.goblin:
        // A little green goblin with a gold sack.
        canvas.drawCircle(c, r, Paint()..color = Palette.ink);
        canvas.drawCircle(c, r - 3, Paint()..color = const Color(0xFF8BC34A));
        for (final side in [-1.0, 1.0]) {
          final ear = Path()
            ..moveTo(c.dx + side * r * 0.6, c.dy - r * 0.2)
            ..lineTo(c.dx + side * r * 1.35, c.dy - r * 0.6)
            ..lineTo(c.dx + side * r * 0.8, c.dy + r * 0.15)
            ..close();
          canvas.drawPath(ear, Paint()..color = const Color(0xFF7CB342));
          canvas.drawCircle(
            Offset(c.dx + side * r * 0.32, c.dy - r * 0.15),
            r * 0.13,
            Paint()..color = Palette.ink,
          );
        }
        final sack = Offset(c.dx + r * 0.7, c.dy + r * 0.6);
        canvas.drawCircle(sack, r * 0.45, Paint()..color = Palette.ink);
        canvas.drawCircle(sack, r * 0.38, Paint()..color = color);
      case SpotlightKind.star:
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final a = -pi / 2 + i * pi / 5 + _time;
          final rr = i.isEven ? r * 1.15 : r * 0.5;
          final p = Offset(c.dx + cos(a) * rr, c.dy + sin(a) * rr);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        path.close();
        canvas.drawPath(
          path,
          Paint()
            ..color = Palette.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeJoin = StrokeJoin.round,
        );
        canvas.drawPath(path, Paint()..color = color);
      case SpotlightKind.orb:
        canvas.drawCircle(c, r, Paint()..color = Palette.ink);
        canvas.drawCircle(c, r - 3, Paint()..color = color);
        canvas.drawCircle(
          c.translate(-r * 0.3, -r * 0.3),
          r * 0.25,
          Paint()..color = const Color(0xCCFFFFFF),
        );
    }
    // A ring that runs down until it leaves.
    final left = (s.timeLeft / s.seconds).clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 1.45),
      -pi / 2,
      2 * pi * left,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF),
    );
    _hintText.render(
      canvas,
      s.kind.hint,
      Vector2(size.x / 2, size.y + 6),
      anchor: Anchor.topCenter,
    );
  }
}
