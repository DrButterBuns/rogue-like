import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/painting.dart';

import '../logic/challenges.dart';
import '../logic/enemies.dart';
import '../logic/run.dart';
import '../ui/style.dart';
import 'card_hand.dart';
import 'gold_popup.dart';

/// Stage label, monster HP bar and hero HP bar, drawn straight from the
/// [Run].
class Hud extends PositionComponent {
  Hud({required this.runProvider, this.challengeProvider}) : super(priority: 5);

  final Run? Function() runProvider;

  /// The challenge being played, or null in the endless run.
  final ChallengeDef? Function()? challengeProvider;

  static final _stageText = TextPaint(
    style: const TextStyle(
      fontSize: 32,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: kOutline,
    ),
  );
  static final _bossText = TextPaint(
    style: const TextStyle(
      fontSize: 19,
      fontFamily: Fonts.display,
      color: Color(0xFFB8233A),
      letterSpacing: 1,
    ),
  );
  static final _enemyText = TextPaint(
    style: const TextStyle(
      fontSize: 19,
      fontFamily: Fonts.display,
      color: Palette.ink,
      letterSpacing: 1,
    ),
  );
  static final _promptText = TextPaint(
    style: const TextStyle(
      fontSize: 26,
      fontFamily: Fonts.display,
      color: Color(0xFFFFE766),
      shadows: kOutline,
    ),
  );
  static final _warnText = TextPaint(
    style: const TextStyle(
      fontSize: 21,
      fontFamily: Fonts.display,
      color: Color(0xFFFFCC80),
      shadows: kOutline,
    ),
  );
  static final _barText = TextPaint(
    style: const TextStyle(
      fontSize: 16,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: _thinOutline,
    ),
  );

  static final _goldText = TextPaint(
    style: const TextStyle(
      fontSize: 22,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: _thinOutline,
    ),
  );
  static final _cardsText = TextPaint(
    style: const TextStyle(
      fontSize: 15,
      fontFamily: Fonts.display,
      color: Palette.textSoft,
      shadows: _thinOutline,
    ),
  );

  static final _smallText = TextPaint(
    style: const TextStyle(
      fontSize: 13,
      fontFamily: Fonts.body,
      fontWeight: FontWeight.w600,
      color: Palette.textSoft,
      shadows: _thinOutline,
    ),
  );

  /// A 1 px navy outline for small HUD text.
  static const _thinOutline = [
    Shadow(color: Palette.ink, offset: Offset(1, 1)),
    Shadow(color: Palette.ink, offset: Offset(-1, 1)),
    Shadow(color: Palette.ink, offset: Offset(1, -1)),
    Shadow(color: Palette.ink, offset: Offset(-1, -1)),
    Shadow(color: Palette.ink, offset: Offset(0, 2)),
  ];

  /// Space under the hand of cards.
  static const bottomMargin = 10.0;

  /// The top of the hero's HP bar on a screen [height] tall: just above
  /// the hand of cards (see CardHand).
  static double heroBarY(double height) =>
      height - bottomMargin - CardHand.totalHeight - 36;

  /// Where the monster sits, so the HP bar can go just under it.
  double monsterBottom = 0;

  /// The top of the monster, for boss special prompts.
  double monsterTop = 0;

  /// Seconds of white flash left on the hero HP bar after a hit.
  double hurtFlash = 0;

  @override
  void update(double dt) {
    if (hurtFlash > 0) hurtFlash -= dt;
  }

  @override
  void render(Canvas canvas) {
    final run = runProvider();
    if (run == null) return;
    final game = findGame()!;
    final w = game.size.x;
    final safeTop = 60.0;

    // Stage label (level in a challenge, with its name and the clock).
    final challenge = challengeProvider?.call();
    _stageText.render(
      canvas,
      challenge == null
          ? 'Stage ${run.stage}'
          : 'Level ${run.stage} / ${ChallengeDef.levels}',
      Vector2(w / 2, safeTop),
      anchor: Anchor.topCenter,
    );
    var below = safeTop + 40;
    if (challenge == null && run.balance.worldLength > 0) {
      // Where in the World the run is, and the next checkpoint (0.27.0).
      final b = run.balance;
      final inWorld = run.stage - b.worldStart(run.stage) + 1;
      final nextBoss = ((run.stage - 1) ~/ b.bossEvery + 1) * b.bossEvery;
      _smallText.render(
        canvas,
        'World ${b.worldOf(run.stage) + 1}  ·  $inWorld / ${b.worldLength}'
        '${run.isBoss ? '  ·  checkpoint boss' : '  ·  checkpoint at $nextBoss'}',
        Vector2(w / 2, below),
        anchor: Anchor.topCenter,
      );
      below += 18;
    }
    if (challenge != null) {
      final secs = run.fightSeconds.floor();
      final par = secs <= ChallengeDef.parSeconds;
      (par ? _smallText : _overParText).render(
        canvas,
        'Challenge ${challenge.number}  ·  ${_clock(secs)} '
        '(par ${_clock(ChallengeDef.parSeconds)})',
        Vector2(w / 2, below),
        anchor: Anchor.topCenter,
      );
      below += 18;
    }
    // Who you are fighting, and its trick.
    final enemy = run.enemy;
    final nameStyle = enemy.isBoss ? _bossText : _enemyText;
    final name = [
      if (enemy.isBoss) run.isElite ? 'ELITE BOSS' : 'BOSS',
      enemy.name,
      if (run.isEnraged) 'ENRAGED x${run.enrage.toStringAsFixed(1)}',
    ].join('  ·  ');
    // A cream name plate with a navy outline.
    final plateW = nameStyle.getLineMetrics(name).width + 28;
    final plate = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w / 2, below + 12),
        width: plateW,
        height: 30,
      ),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      plate.shift(const Offset(0, 3)),
      Paint()..color = Palette.ink,
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF6DA), Color(0xFFFFE08A)],
        ).createShader(plate.outerRect),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Palette.ink,
    );
    nameStyle.render(
      canvas,
      name,
      Vector2(w / 2, below + 12),
      anchor: Anchor.center,
    );
    if (enemy.trait != EnemyTrait.none || enemy.isBoss) {
      _smallText.render(
        canvas,
        enemy.tag,
        Vector2(w / 2, below + 34),
        anchor: Anchor.topCenter,
      );
    }

    // A boss special in progress: what to do, and how long is left.
    final special = run.special;
    if (special != null) {
      final y = monsterTop - 12;
      final urgent = special.active;
      (urgent ? _promptText : _warnText).render(
        canvas,
        special.prompt,
        Vector2(w / 2, y - 10),
        anchor: Anchor.bottomCenter,
      );
      final left = 1 - special.progress;
      _bar(
        canvas,
        Rect.fromLTWH(w * 0.3, y - 6, w * 0.4, 6),
        special.warning ? 1 : left,
        special.move == BossMove.thornBloom
            ? const Color(0xFF9CCC65)
            : const Color(0xFFFFD54F),
      );
    }

    // Banked Shards, top left, with a drawn gem (0.27.0: was gold). In
    // Challenge Road (no run Shards) the pill shows the upgrades instead.
    final coin = Offset(28, safeTop - 34);
    final pill = RRect.fromRectAndRadius(
      Rect.fromLTWH(coin.dx - 15, coin.dy - 17, 96, 34),
      const Radius.circular(17),
    );
    canvas.drawRRect(pill, Paint()..color = Palette.panel);
    canvas.drawRRect(
      pill,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Palette.panelBorder,
    );
    final gem = Path()
      ..moveTo(coin.dx, coin.dy - 11)
      ..lineTo(coin.dx + 9, coin.dy - 2)
      ..lineTo(coin.dx, coin.dy + 11)
      ..lineTo(coin.dx - 9, coin.dy - 2)
      ..close();
    canvas.drawPath(
      gem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = Palette.ink,
    );
    canvas.drawPath(gem, Paint()..color = const Color(0xFF7FE3FF));
    _goldText.render(
      canvas,
      run.finalStage == null
          ? shardText(run.dust)
          : '${run.upgrades.length} up',
      Vector2(coin.dx + 18, coin.dy),
      anchor: Anchor.centerLeft,
    );
    // Attack, crit and auto attack under the pill, so upgrades show.
    _cardsText.render(
      canvas,
      'PWR ${run.power.toStringAsFixed(1)}  ·  '
      'DPS ${run.dps.round()}  ·  '
      'CRIT ${_pct(run.critChance)}%',
      Vector2(coin.dx - 11, coin.dy + 32),
      anchor: Anchor.centerLeft,
    );

    final barW = w * 0.8;
    final left = (w - barW) / 2;

    // Monster HP bar (hidden on a cleared stage, under Next stage).
    if (!run.awaitingNext) _monsterBars(canvas, run, left, barW);

    // Hero HP bar, near the bottom.
    final heroY = heroBarY(game.size.y);
    final heroFrac = (run.hp / run.playerMaxHp).clamp(0.0, 1.0);
    final heroColor = heroFrac > 0.5
        ? const Color(0xFFEF5350)
        : heroFrac > 0.25
        ? const Color(0xFFFF7043)
        : const Color(0xFFFF1744);
    // Flash the bar white right after a hit.
    final flash = hurtFlash > 0 ? const Color(0xFFFFFFFF) : heroColor;
    _bar(canvas, Rect.fromLTWH(left, heroY, barW, 24), heroFrac, flash);
    _barText.render(
      canvas,
      'HP ${run.hp} / ${run.playerMaxHp}',
      Vector2(w / 2, heroY + 12),
      anchor: Anchor.center,
    );
    // Hero auto attack charge: a thin bar just above the HP bar.
    final autoFrac = run.autoAttackSeconds <= 0
        ? 0.0
        : (1 - run.autoAttackTimer / run.autoAttackSeconds).clamp(0.0, 1.0);
    _bar(
      canvas,
      Rect.fromLTWH(left, heroY - 10, barW * 0.35, 5),
      autoFrac,
      const Color(0xFF80DEEA),
    );
    _rallyBar(canvas, run, left + barW * 0.45, heroY - 16, barW * 0.55);
    if (run.revivesLeft > 0) {
      _smallText.render(
        canvas,
        'Revive ready',
        Vector2(left, heroY - 14),
        anchor: Anchor.bottomLeft,
      );
    }
  }

  static final _rallyText = TextPaint(
    style: const TextStyle(
      fontSize: 13,
      fontFamily: Fonts.display,
      color: Color(0xFFFFE082),
      shadows: _thinOutline,
    ),
  );

  /// The Rally meter (0.25.0): taps fill it; a full one makes the whole
  /// build run faster for a while.
  void _rallyBar(Canvas canvas, Run run, double x, double y, double width) {
    final active = run.rallyActive;
    final frac = active
        ? run.rallyLeft / max(0.1, run.rallySeconds)
        : run.rallyMeter;
    _bar(
      canvas,
      Rect.fromLTWH(x, y + 6, width, 8),
      frac,
      active ? const Color(0xFFFF7043) : const Color(0xFFFFCA28),
    );
    _rallyText.render(
      canvas,
      active
          ? 'RALLY! build x${run.balance.rallyHaste.toStringAsFixed(1)} '
                'speed'
          : 'RALLY ${(run.rallyMeter * 100).floor()}%  ·  tap to fill',
      Vector2(x + width, y + 3),
      anchor: Anchor.bottomRight,
    );
  }

  static final _overParText = TextPaint(
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: Color(0xFFFF8A80),
    ),
  );

  static String _clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  static String _pct(double v) {
    final p = v * 100;
    return p == p.roundToDouble() ? p.toStringAsFixed(0) : p.toStringAsFixed(1);
  }

  /// The monster's HP bar, attack wind-up and the line of facts under it.
  void _monsterBars(Canvas canvas, Run run, double left, double barW) {
    final w = findGame()!.size.x;
    final hpY = monsterBottom + 24;
    final hpFrac = run.monsterHp / run.monsterMaxHp;
    _bar(
      canvas,
      Rect.fromLTWH(left, hpY, barW, 22),
      hpFrac,
      const Color(0xFF66BB6A),
    );
    // Brood Shield: a blue bar over the HP bar while it holds.
    final shield = run.special;
    final shielded =
        shield != null &&
        shield.move == BossMove.broodShield &&
        shield.shieldHp > 0;
    if (shielded) {
      _bar(
        canvas,
        Rect.fromLTWH(left, hpY, barW, 22),
        shield.shieldHp / shield.shieldMax,
        const Color(0xFF4FC3F7),
      );
    }
    _barText.render(
      canvas,
      shielded
          ? 'Shield ${shield.shieldHp} / ${shield.shieldMax}'
          : '${run.monsterHp} / ${run.monsterMaxHp}',
      Vector2(w / 2, hpY + 11),
      anchor: Anchor.center,
    );

    // Monster attack wind-up: fills as the next hit gets closer.
    final windY = hpY + 28;
    final wind = (1 - run.attackTimer / run.attackSeconds).clamp(0.0, 1.0);
    _bar(
      canvas,
      Rect.fromLTWH(left + barW * 0.2, windY, barW * 0.6, 6),
      wind,
      wind > 0.75 ? const Color(0xFFFF5252) : const Color(0xFFFF8A65),
    );
    _smallText.render(
      canvas,
      [
        'Hits for ${run.monsterDamage}',
        if (run.armorLeft > 0) 'Shell ${run.armorLeft}',
        if (run.stolenGold > 0) 'Holding ${shardText(run.stolenGold)} Shards',
        if (run.blocksLeft > 0) 'Block ready',
      ].join('  ·  '),
      Vector2(w / 2, windY + 10),
      anchor: Anchor.topCenter,
    );
  }

  /// A chunky bar: navy outline, dark trough, glossy fill.
  void _bar(Canvas canvas, Rect rect, double frac, Color color) {
    final radius = Radius.circular(rect.height / 2);
    final outer = RRect.fromRectAndRadius(rect.inflate(2), radius);
    // Thick bars get a hard drop shadow, thin ones stay flat.
    if (rect.height >= 16) {
      canvas.drawRRect(
        outer.shift(const Offset(0, 3)),
        Paint()..color = Palette.ink,
      );
    }
    canvas.drawRRect(outer, Paint()..color = Palette.ink);
    final trough = RRect.fromRectAndRadius(rect, radius);
    canvas.drawRRect(trough, Paint()..color = Palette.panelBorder);
    if (frac <= 0) return;
    final fill = Rect.fromLTWH(
      rect.left,
      rect.top,
      max(rect.height, rect.width * frac.clamp(0.0, 1.0)),
      rect.height,
    );
    final fillR = RRect.fromRectAndRadius(fill, radius);
    canvas.drawRRect(
      fillR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, const Color(0xFFFFFFFF), 0.35)!, color],
        ).createShader(fill),
    );
    if (rect.height >= 12) {
      // Darker band along the bottom and a shine along the top.
      canvas.save();
      canvas.clipRRect(fillR);
      canvas.drawRect(
        Rect.fromLTWH(
          fill.left,
          fill.bottom - rect.height * 0.22,
          fill.width,
          rect.height * 0.22,
        ),
        Paint()..color = const Color(0x2E000000),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            fill.left + 6,
            fill.top + 3,
            max(0, fill.width - 12),
            3,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0x73FFFFFF),
      );
      canvas.restore();
    }
  }
}
