import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../logic/deck.dart';
import '../logic/run.dart';
import '../ui/style.dart';

/// The hand of deck cards along the bottom of the fight (0.22.0), with the
/// card timer above it. Cards cost nothing (0.24.0): after one is played
/// the timer runs for [DeckRules.playCooldown] seconds, the cards fill up
/// from the bottom, and when it is done they glow and a tap plays one.
///
/// Swiping a card down tosses it (0.31.0): it goes to the bottom of the
/// deck and the next card comes in.
class CardHand extends PositionComponent with TapCallbacks, DragCallbacks {
  CardHand({required this.runProvider, required this.onPlay, this.onToss})
    : super(priority: 6);

  final Run? Function() runProvider;

  /// Called with the hand slot the player tapped, when it can be played.
  final void Function(int slot) onPlay;

  /// Called with the hand slot the player swiped down, when it can be
  /// tossed.
  final void Function(int slot)? onToss;

  /// Most hand slots (Bottomless Bag adds one to [DeckRules.handSize]).
  static const maxSlots = DeckRules.handSize + 1;

  /// Height of the status line, the card timer bar and the gap under it.
  static const topHeight = 16.0 + 8 + 8;
  static const cardHeight = 104.0;
  static const totalHeight = topHeight + cardHeight;
  static const gap = 8.0;

  double _time = 0;

  /// Seconds of slide-in left for each slot (a new card was drawn).
  final List<double> _drawAnim = List.filled(maxSlots, 0);
  final List<PlayCard?> _shown = List.filled(maxSlots, null);

  /// The slot being dragged and how far down (toss).
  int _dragSlot = -1;
  double _dragY = 0;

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

  /// Four cards across since 0.27.0 (was three); five while Bottomless
  /// Bag is held.
  int get slots => max(1, runProvider()?.hand.length ?? DeckRules.handSize);

  double get _cardWidth => (size.x - gap * (slots - 1)) / slots;

  int _slotAt(Vector2 p) =>
      (p.x / (_cardWidth + gap)).floor().clamp(0, slots - 1);

  @override
  void onTapUp(TapUpEvent event) {
    final run = runProvider();
    if (run == null) return;
    final p = event.localPosition;
    if (p.y < topHeight - 4) return;
    final slot = _slotAt(p);
    if (run.canPlay(slot)) onPlay(slot);
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    final p = event.localPosition;
    _dragSlot = p.y < topHeight - 4 ? -1 : _slotAt(p);
    _dragY = 0;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (_dragSlot >= 0) _dragY = max(0, _dragY + event.localDelta.y);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    final run = runProvider();
    final slot = _dragSlot;
    _dragSlot = -1;
    final far = _dragY > 30;
    _dragY = 0;
    if (run == null || slot < 0 || !far || !run.canToss) return;
    onToss?.call(slot);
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
      var lift = ready ? -4.0 - 2 * sin(_time * 6) : 0.0;
      if (i == _dragSlot) lift += min(_dragY, 60);
      final rect = Rect.fromLTWH(
        i * (w + gap),
        topHeight + lift + 50 * slide,
        w,
        cardHeight,
      );
      _renderCard(canvas, rect, card, run, ready, 1 - slide, i);
    }
  }

  /// Buffs, shields and freezes running now, above the charge bar.
  void _renderStatus(Canvas canvas, Run run) {
    final parts = [
      for (final b in run.buffs) '${b.card.name} ${b.seconds.ceil()}s',
      if (run.isFrozen) 'Frozen ${run.frozenSeconds.ceil()}s',
      if (run.shieldLeft > 0) 'Shield x${run.shieldLeft}',
      for (final s in run.summons) '${s.def.name} ${s.seconds.ceil()}s',
      if (run.bounty > 0) 'Bounty',
      if (run.hasteSeconds > 0) 'Haste ${run.hasteSeconds.ceil()}s',
      if (run.bubblePowerSeconds > 0) 'Power ${run.bubblePowerSeconds.ceil()}s',
      if (run.prime > 0)
        'Next ${run.primeType?.label ?? 'card'} +${(run.prime * 100).round()}%',
      if (run.markBonus > 0) 'Marked',
      if (run.doomed) 'Death Mark',
      for (final t in run.traps) t.card.name,
      if (run.burn > 0) 'Burn ${run.burn.ceil()}',
      if (run.chill > 0) 'Chill ${run.chill}',
      if (run.echoesLeft > 0) 'Echo x${run.echoesLeft}',
      if (run.freeCards > 0) 'Free x${run.freeCards}',
      if (run.tapCharges > 0) 'Fists ${run.tapCharges}',
    ];
    if (parts.isNotEmpty) {
      _statusText.render(
        canvas,
        parts.join('  ·  '),
        Vector2(0, 12),
        anchor: Anchor.bottomLeft,
      );
    }
  }

  void _renderBar(Canvas canvas, Run run) {
    final rect = Rect.fromLTWH(0, 16, size.x, 8);
    final outer = RRect.fromRectAndRadius(
      rect.inflate(2),
      const Radius.circular(6),
    );
    canvas.drawRRect(outer, Paint()..color = Palette.ink);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()..color = Palette.panelBorder,
    );
    final frac = run.cardReadyProgress;
    if (frac > 0) {
      final fill = Rect.fromLTWH(
        rect.left,
        rect.top,
        max(rect.height, rect.width * frac),
        rect.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(fill, const Radius.circular(4)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF59D), Color(0xFFFFB300)],
          ).createShader(fill),
      );
    }
  }

  void _renderCard(
    Canvas canvas,
    Rect rect,
    PlayCard card,
    Run run,
    bool ready,
    double opacity,
    int slot,
  ) {
    final color = Color(card.type.color);
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    if (ready) {
      canvas.drawRRect(
        r.inflate(5 + 1.5 * sin(_time * 6)),
        Paint()..color = const Color(0xFFFFE766).withValues(alpha: 0.55),
      );
    }
    // While-in-hand cards glow purple: they work just by being held.
    if (card.hold != null) {
      canvas.drawRRect(
        r.inflate(3.5),
        Paint()..color = const Color(0xFFE040FB).withValues(alpha: 0.7),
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

    // Name and effect.
    final name = _layout(
      'n${card.id}',
      card.name,
      rect.width - 8,
      const TextStyle(
        fontSize: 12,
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
    name.paint(canvas, Offset(rect.center.dx - name.width / 2, rect.top + 12));
    final panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        rect.left + 5,
        rect.top + 30,
        rect.width - 10,
        rect.height - 40,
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
        fontSize: 9.5,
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

    _renderFamily(canvas, rect, card, run, slot);

    // The card timer is still running: dim the part not filled yet.
    if (!ready) {
      final have = run.cardReadyProgress;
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

  /// Card families (0.30.0): a small badge on the top edge, lit gold when
  /// the card is at its best right now, and a fill line on Charge cards.
  void _renderFamily(
    Canvas canvas,
    Rect rect,
    PlayCard card,
    Run run,
    int slot,
  ) {
    if (card.tag == CardTag.none) return;
    final charge = run.chargeOf(slot);
    final last = run.lastPlayed;
    final lit = switch (card.tag) {
      CardTag.combo =>
        (card.comboAfter != null && last?.type == card.comboAfter) ||
            (card.damagePerType > 0 && run.typesThisMonster.length >= 2) ||
            (card.prime > 0 && run.quickReady),
      CardTag.charge => charge >= card.chargeMax - 0.01,
      CardTag.hand || CardTag.mark => card.quick && run.quickReady,
      CardTag.trap || CardTag.none => false,
    };
    final label = _layout(
      'g${card.tag.name}',
      card.tag.label,
      rect.width,
      const TextStyle(
        fontSize: 8.5,
        fontFamily: Fonts.body,
        fontWeight: FontWeight.w800,
        color: Palette.ink,
        height: 1.0,
      ),
      maxLines: 1,
    );
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(rect.center.dx, rect.top + 1),
        width: label.width + 12,
        height: 13,
      ),
      const Radius.circular(7),
    );
    canvas.drawRRect(pill.inflate(1.5), Paint()..color = Palette.ink);
    canvas.drawRRect(
      pill,
      Paint()..color = lit ? const Color(0xFFFFD54F) : const Color(0xFFFFFFFF),
    );
    label.paint(
      canvas,
      Offset(
        pill.center.dx - label.width / 2,
        pill.center.dy - label.height / 2,
      ),
    );
    if (card.chargeRate > 0) {
      final frac = ((charge - 1) / (card.chargeMax - 1)).clamp(0.0, 1.0);
      final bar = Rect.fromLTWH(
        rect.left + 8,
        rect.top + 26,
        rect.width - 16,
        3,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar.inflate(1), const Radius.circular(3)),
        Paint()..color = Palette.ink,
      );
      if (frac > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(bar.left, bar.top, bar.width * frac, bar.height),
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xFFFFD54F),
        );
      }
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
