import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

import '../logic/run.dart';

/// Stage label, monster HP bar and timer bar, drawn straight from the [Run].
class Hud extends PositionComponent {
  Hud({required this.runProvider}) : super(priority: 5);

  final Run? Function() runProvider;

  static final _stageText = TextPaint(
    style: const TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w900,
      color: Color(0xFFFFFFFF),
    ),
  );
  static final _bossText = TextPaint(
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: Color(0xFFFF8A80),
      letterSpacing: 4,
    ),
  );
  static final _barText = TextPaint(
    style: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: Color(0xFFFFFFFF),
    ),
  );

  /// Where the monster sits, so the HP bar can go just under it.
  double monsterBottom = 0;

  @override
  void render(Canvas canvas) {
    final run = runProvider();
    if (run == null) return;
    final game = findGame()!;
    final w = game.size.x;
    final safeTop = 60.0;

    // Stage label.
    _stageText.render(
      canvas,
      'Stage ${run.stage}',
      Vector2(w / 2, safeTop),
      anchor: Anchor.topCenter,
    );
    if (run.isBoss) {
      _bossText.render(
        canvas,
        'BOSS',
        Vector2(w / 2, safeTop + 40),
        anchor: Anchor.topCenter,
      );
    }

    // Timer bar.
    final barW = w * 0.8;
    final left = (w - barW) / 2;
    final timeFrac = (run.timeLeft / run.stageTime).clamp(0.0, 1.0);
    final timerY = safeTop + 72;
    final timerColor = timeFrac > 0.5
        ? const Color(0xFF4FC3F7)
        : timeFrac > 0.25
        ? const Color(0xFFFFB74D)
        : const Color(0xFFE57373);
    _bar(canvas, Rect.fromLTWH(left, timerY, barW, 14), timeFrac, timerColor);
    _barText.render(
      canvas,
      '${run.timeLeft.toStringAsFixed(1)}s',
      Vector2(w / 2, timerY + 20),
      anchor: Anchor.topCenter,
    );

    // Monster HP bar.
    final hpY = monsterBottom + 24;
    final hpFrac = run.monsterHp / run.monsterMaxHp;
    _bar(
      canvas,
      Rect.fromLTWH(left, hpY, barW, 22),
      hpFrac,
      const Color(0xFF66BB6A),
    );
    _barText.render(
      canvas,
      '${run.monsterHp} / ${run.monsterMaxHp}',
      Vector2(w / 2, hpY + 11),
      anchor: Anchor.center,
    );
  }

  void _bar(Canvas canvas, Rect rect, double frac, Color color) {
    final radius = Radius.circular(rect.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = const Color(0x66000000),
    );
    if (frac <= 0) return;
    final fill = Rect.fromLTWH(
      rect.left,
      rect.top,
      rect.width * frac,
      rect.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(fill, radius),
      Paint()..color = color,
    );
  }
}
