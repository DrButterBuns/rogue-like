import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../logic/deck.dart';
import '../logic/run.dart';
import '../ui/style.dart';

/// The hand of deck cards along the bottom of the fight (0.22.0), with the
/// charge meter above it. Taps and auto attacks fill the meter; a card
/// whose cost is covered glows and a tap plays it. A card that can't be
/// afforded yet fills up from the bottom as charge comes in.
class CardHand extends PositionComponent with TapCallbacks {
  CardHand({required this.runProvider, required this.onPlay})
    : super(priority: 6);

  final Run? Function() runProvider;

  /// Called with the hand slot the player tapped, when it can be played.
  final void Function(int slot) onPlay;

  /// Height of the status line, the charge bar and the gap under it.
  static const topHeight = 16.0 + 14 + 8;
  static const cardHeight = 104.0;
  static const totalHeight = topHeight + cardHeight;
  static const gap = 8.0;

  double _time = 0;

  /// Seconds of slide-in left for each slot (a new card was drawn).
  final List<double> _drawAnim = [0, 0, 0];
  final List<PlayCard?> _shown = [null, null, null];

  static final _costText = TextPaint(
    style: const TextStyle(
      fontSize: 15,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: [
        Shadow(color: Palette.ink, offset: Offset(1, 1)),
        Shadow(color: Palette.ink, offset: Offset(-1, -1)),
      ],
    ),
  );
  static final _typeText = TextPaint(
    style: const TextStyle(
      fontSize: 9.5,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      letterSpacing: 0.6,
    ),
  );
  static final _barText = TextPaint(
    style: const TextStyle(
      fontSize: 11,
      fontFamily: Fonts.display,
      color: Color(0xFFFFFFFF),
      shadows: [
        Shadow(color: Palette.ink, offset: Offset(1, 1)),
        Shadow(color: Palette.ink, offset: Offset(-1, -1)),
      ],
    ),
  );
  static final _statusText = TextPaint(
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      fontFamily: Fonts.body,
      color: Color(0xFFFFFFFF),
      shadows: [Shadow(blurRadius: 3, color: Color(0xFF000000))],
    ),
  );

  /// Text layouts, cached by card and width.
  final Map<String, TextPainter> _layouts = {};

  double get _cardWidth => (size.x - gap * 2) / 3;

  @override
  void onTapDown(TapDownEvent event) {
    final run = runProvider();
    if (run == null) return;
    final p = event.localPosition;
    if (p.y < topHeight - 4) return;
    final slot = (p.x / (_cardWidth + gap)).floor().clamp(0, 2);
    if (run.canPlay(slot)) onPlay(slot);
  }

  @override
  void update(double dt) {
    _time += dt;
    final run = runProvider();
    if (run == null) return;
    final hand = run.hand;
    for (var i = 0; i < _shown.length; i++) {
      final c = i < hand.length ? hand[i] : null;
      if (c != _shown[i]) {
        // The first deal shows at once; later draws slide in.
        if (_shown[i] != null) _drawAnim[i] = 0.25;
        _shown[i] = c;
      }
      if (_drawAnim[i] > 0) _drawAnim[i] = max(0, _drawAnim[i] - dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final run = runProvider();
    if (run == null || run.hand.every((c) => c == null)) return;
    _renderStatus(canvas, run);
    _renderBar(canvas, run);
    final w = _cardWidth;
    for (var i = 0; i < run.hand.length; i++) {
      final card = run.hand[i];
      if (card == null) continue;
      final slide = _drawAnim[i] / 0.25;
      final ready = run.canPlay(i);
      final lift = ready ? -4.0 - 2 * sin(_time * 6) : 0.0;
      final rect = Rect.fromLTWH(
        i * (w + gap),
        topHeight + lift + 50 * slide,
        w,
        cardHeight,
      );
      _renderCard(canvas, rect, card, run, ready, 1 - slide);
    }
  }

  /// Buffs, shields and freezes running now, above the charge bar.
  void _renderStatus(Canvas canvas, Run run) {
    final parts = [
      for (final b in run.buffs) '${b.card.name} ${b.seconds.ceil()}s',
      if (run.isFrozen) 'Frozen ${run.frozenSeconds.ceil()}s',
      if (run.shieldLeft > 0) 'Shield x${run.shieldLeft}',
      for (final s in run.summons) '${s.def.name} ${s.seconds.ceil()}s',
      if (run.burns.isNotEmpty) 'Burning',
      if (run.bounty > 0) 'Bounty',
    ];
    if (parts.isNotEmpty) {
      _statusText.render(
        canvas,
        parts.join('  ·  '),
        Vector2(0, 12),
        anchor: Anchor.bottomLeft,
      );
    }
    final next = run.nextCard;
    if (next != null) {
      _statusText.render(
        canvas,
        'Next: ${next.name}',
        Vector2(size.x, 12),
        anchor: Anchor.bottomRight,
      );
    }
  }

  void _renderBar(Canvas canvas, Run run) {
    final rect = Rect.fromLTWH(0, 16, size.x, 14);
    final outer = RRect.fromRectAndRadius(
      rect.inflate(2),
      const Radius.circular(9),
    );
    canvas.drawRRect(outer, Paint()..color = Palette.ink);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(7)),
      Paint()..color = Palette.panelBorder,
    );
    final frac = run.chargeProgress.clamp(0.0, 1.0);
    if (frac > 0) {
      final fill = Rect.fromLTWH(
        rect.left,
        rect.top,
        max(rect.height, rect.width * frac),
        rect.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(fill, const Radius.circular(7)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF59D), Color(0xFFFFB300)],
          ).createShader(fill),
      );
    }
    // A tick where each card in hand becomes playable.
    for (final c in run.hand.nonNulls) {
      final x = rect.left + rect.width * c.cost / DeckRules.chargeMax;
      canvas.drawRect(
        Rect.fromLTWH(x - 1.5, rect.top - 3, 3, rect.height + 6),
        Paint()..color = Palette.ink,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 0.75, rect.top - 2, 1.5, rect.height + 4),
        Paint()..color = Color(c.type.color),
      );
    }
    _barText.render(
      canvas,
      'CHARGE ${run.charge.floor()}',
      Vector2(rect.left + 8, rect.center.dy),
      anchor: Anchor.centerLeft,
    );
  }

  void _renderCard(
    Canvas canvas,
    Rect rect,
    PlayCard card,
    Run run,
    bool ready,
    double opacity,
  ) {
    final color = Color(card.type.color);
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    if (ready) {
      canvas.drawRRect(
        r.inflate(5 + 1.5 * sin(_time * 6)),
        Paint()..color = const Color(0xFFFFE766).withValues(alpha: 0.55),
      );
    }
    canvas.drawRRect(
      r.shift(const Offset(0, 4)).inflate(2.5),
      Paint()..color = Palette.ink,
    );
    canvas.drawRRect(r.inflate(2.5), Paint()..color = Palette.ink);
    canvas.drawRRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, const Color(0xFFFFFFFF), 0.3)!, color],
        ).createShader(rect),
    );
    // Rarity stripe along the bottom.
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.bottom - 5, rect.width, 5),
      Paint()..color = Color(card.rarity.color),
    );
    canvas.restore();

    // Cost bubble, top left.
    final bubble = Offset(rect.left + 15, rect.top + 14);
    canvas.drawCircle(bubble, 13, Paint()..color = Palette.ink);
    canvas.drawCircle(
      bubble,
      11,
      Paint()
        ..color = ready ? const Color(0xFFFFB300) : const Color(0xFF2F3E8F),
    );
    _costText.render(
      canvas,
      '${card.cost}',
      Vector2(bubble.dx, bubble.dy + 0.5),
      anchor: Anchor.center,
    );
    // Type tag, top right.
    final tag = card.isHeroCard ? 'HERO' : card.type.label.toUpperCase();
    _typeText.render(
      canvas,
      tag,
      Vector2(rect.right - 7, rect.top + 8),
      anchor: Anchor.topRight,
    );

    // Name and effect.
    final name = _layout(
      'n${card.id}',
      card.name,
      rect.width - 8,
      const TextStyle(
        fontSize: 13.5,
        fontFamily: Fonts.display,
        color: Color(0xFFFFFFFF),
        height: 1.0,
        shadows: [
          Shadow(color: Palette.ink, offset: Offset(1.2, 1.2)),
          Shadow(color: Palette.ink, offset: Offset(-1.2, -1.2)),
          Shadow(color: Palette.ink, offset: Offset(0, 2)),
        ],
      ),
      maxLines: 1,
    );
    name.paint(canvas, Offset(rect.center.dx - name.width / 2, rect.top + 30));
    final panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        rect.left + 5,
        rect.top + 48,
        rect.width - 10,
        rect.height - 58,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      panel,
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.88),
    );
    final text = _layout(
      't${card.id}',
      card.text,
      panel.width - 8,
      const TextStyle(
        fontSize: 10.5,
        fontFamily: Fonts.body,
        fontWeight: FontWeight.w700,
        color: Palette.ink,
        height: 1.1,
      ),
      maxLines: 3,
    );
    text.paint(
      canvas,
      Offset(
        panel.center.dx - text.width / 2,
        panel.center.dy - text.height / 2,
      ),
    );

    // Not enough charge: dim the part that isn't filled yet.
    if (!ready) {
      final have = (run.charge / card.cost).clamp(0.0, 1.0);
      canvas.save();
      canvas.clipRRect(r);
      canvas.drawRect(
        Rect.fromLTWH(
          rect.left,
          rect.top,
          rect.width,
          rect.height * (1 - have),
        ),
        Paint()..color = Palette.ink.withValues(alpha: 0.5),
      );
      canvas.restore();
    }
    if (opacity < 1) {
      canvas.drawRRect(
        r.inflate(3),
        Paint()..color = const Color(0xFF2140B4).withValues(alpha: 1 - opacity),
      );
    }
  }

  TextPainter _layout(
    String key,
    String text,
    double width,
    TextStyle style, {
    required int maxLines,
  }) {
    final k = '$key@${width.round()}';
    return _layouts.putIfAbsent(k, () {
      final p = TextPainter(
        text: TextSpan(text: text, style: style),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: maxLines,
        ellipsis: '…',
      );
      // Shrink names that don't fit one line.
      p.layout(maxWidth: width);
      if (maxLines == 1 && p.didExceedMaxLines) {
        p.text = TextSpan(
          text: text,
          style: style.copyWith(fontSize: (style.fontSize ?? 13) * 0.82),
        );
        p.layout(maxWidth: width);
      }
      return p;
    });
  }
}
