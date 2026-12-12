import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

import '../logic/cards.dart';
import '../logic/run.dart';
import '../ui/style.dart';

/// The special ability button, bottom right (0.17.0). A ring fills as taps
/// and auto attacks charge the ability; once full it pulses and a tap
/// fires it. Hidden when the hero holds no ability card.
class AbilityButton extends PositionComponent with TapCallbacks {
  AbilityButton({required this.runProvider, required this.onFired})
    : super(anchor: Anchor.center, size: Vector2.all(76), priority: 6);

  final Run? Function() runProvider;

  /// Called when the player taps the button while the ability is ready.
  final void Function() onFired;

  double _time = 0;

  static final _nameText = TextPaint(
    style: const TextStyle(
      fontSize: 12,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      letterSpacing: 0.5,
      shadows: [
        Shadow(color: Palette.ink, offset: Offset(1, 1)),
        Shadow(color: Palette.ink, offset: Offset(-1, -1)),
        Shadow(color: Palette.ink, offset: Offset(0, 2)),
      ],
    ),
  );
  static final _readyText = TextPaint(
    style: const TextStyle(
      fontSize: 18,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: kOutline,
    ),
  );
  static final _pctText = TextPaint(
    style: const TextStyle(
      fontSize: 17,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: kOutline,
    ),
  );
  static final _statusText = TextPaint(
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      color: Color(0xFFFFFFFF),
      shadows: [Shadow(blurRadius: 4, color: Color(0xFF000000))],
    ),
  );

  Ability? get _ability => runProvider()?.ability;

  @override
  bool containsLocalPoint(Vector2 point) =>
      _ability != null && point.distanceTo(size / 2) <= size.x * 0.6;

  @override
  void onTapDown(TapDownEvent event) {
    if (runProvider()?.abilityReady ?? false) onFired();
  }

  @override
  void update(double dt) {
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final run = runProvider();
    final a = run?.ability;
    if (run == null || a == null) return;
    final color = Color(a.color);
    final c = Offset(size.x / 2, size.y / 2);
    final r = size.x / 2 - 4;
    final ready = run.abilityReady;
    final pulse = ready ? 1 + 0.06 * sin(_time * 10) : 1.0;

    if (ready) {
      canvas.drawCircle(
        c,
        r * 1.25 * pulse,
        Paint()..color = color.withValues(alpha: 0.35),
      );
    }
    // Hard navy drop shadow and outline, then a glossy face.
    canvas.drawCircle(
      c + const Offset(0, 4),
      r * pulse + 3,
      Paint()..color = Palette.ink,
    );
    canvas.drawCircle(c, r * pulse + 3, Paint()..color = Palette.ink);
    final face = Rect.fromCircle(center: c, radius: r * pulse);
    canvas.drawCircle(
      c,
      r * pulse,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: ready
              ? [Color.lerp(color, const Color(0xFFFFFFFF), 0.35)!, color]
              : const [Color(0xFF2F5FD8), Color(0xFF1A3590)],
        ).createShader(face),
    );
    // Charge ring.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r - 5, ring..color = const Color(0x660E1640));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 5),
      -pi / 2,
      2 * pi * run.abilityProgress,
      false,
      ring..color = ready ? const Color(0xFFFFE766) : color,
    );

    _nameText.render(
      canvas,
      a.label.toUpperCase(),
      Vector2(c.dx, c.dy - 10),
      anchor: Anchor.center,
    );
    if (ready) {
      _readyText.render(
        canvas,
        'TAP!',
        Vector2(c.dx, c.dy + 9),
        anchor: Anchor.center,
      );
    } else {
      _pctText.render(
        canvas,
        '${(run.abilityProgress * 100).floor()}%',
        Vector2(c.dx, c.dy + 9),
        anchor: Anchor.center,
      );
    }

    // What is running right now, above the button.
    final status = [
      if (run.isFrozen) 'Frozen ${run.frozenSeconds.ceil()}s',
      if (run.frenzyActive) 'Frenzy ${run.frenzySeconds.ceil()}s',
      if (run.rampageActive) 'Rampage ${run.rampageSeconds.ceil()}s',
      if (run.aegisLeft > 0)
        '${run.ability == Ability.shieldBash ? 'Block' : 'Aegis'} '
            'x${run.aegisLeft}',
    ];
    if (status.isNotEmpty) {
      _statusText.render(
        canvas,
        status.join('  '),
        Vector2(size.x, -6),
        anchor: Anchor.bottomRight,
      );
    }
  }
}
