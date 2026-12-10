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

  static final _goldText = TextPaint(
    style: const TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w900,
      color: Color(0xFFFFCA28),
    ),
  );
  static final _cardsText = TextPaint(
    style: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: Color(0xFFB0BEC5),
    ),
  );

  static final _statLabel = TextPaint(
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: Color(0xFF90A4AE),
      letterSpacing: 2,
    ),
  );
  static final _statValue = TextPaint(
    style: const TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w900,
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

    // Gold, top left, with a drawn coin.
    final coin = Offset(28, safeTop - 34);
    canvas.drawCircle(coin, 11, Paint()..color = const Color(0xFFFFB300));
    canvas.drawCircle(coin, 7, Paint()..color = const Color(0xFFFFD54F));
    _goldText.render(
      canvas,
      '${run.gold}',
      Vector2(coin.dx + 18, coin.dy),
      anchor: Anchor.centerLeft,
    );
    if (run.cards.isNotEmpty) {
      _cardsText.render(
        canvas,
        '${run.cards.length} card${run.cards.length == 1 ? '' : 's'}',
        Vector2(w - 16, coin.dy),
        anchor: Anchor.centerRight,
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

    // Attack and crit chance, bottom of the screen, so the effect of cards
    // and upgrades is visible.
    final statsY = game.size.y - 52;
    _stat(canvas, 'ATTACK', run.tapDamage.toStringAsFixed(1), w * 0.3, statsY);
    _stat(canvas, 'CRIT', '${_pct(run.critChance)}%', w * 0.7, statsY);
  }

  static String _pct(double v) {
    final p = v * 100;
    return p == p.roundToDouble() ? p.toStringAsFixed(0) : p.toStringAsFixed(1);
  }

  void _stat(Canvas canvas, String label, String value, double x, double y) {
    _statLabel.render(
      canvas,
      label,
      Vector2(x, y - 2),
      anchor: Anchor.bottomCenter,
    );
    _statValue.render(canvas, value, Vector2(x, y), anchor: Anchor.topCenter);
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
