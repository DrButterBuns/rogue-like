part of 'overlays.dart';

/// The Beast Egg hatch (0.29.0). The screen dims, the egg wobbles, and
/// the player taps it open: each tap cracks it more, with light in the
/// rarity's colour leaking out (purple Epic, gold Legendary). On the last
/// tap it bursts and the companion hops out. No text until the reveal.
class EggHatchOverlay extends StatelessWidget {
  const EggHatchOverlay({super.key, required this.game});

  final TapperGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: game.hatchChanged,
      builder: (context, n, _) {
        final hatch = game.pendingHatches.firstOrNull;
        if (hatch == null) return const SizedBox.shrink();
        return _EggHatch(key: ValueKey(n), game: game, hatch: hatch);
      },
    );
  }
}

class _EggHatch extends StatefulWidget {
  const _EggHatch({super.key, required this.game, required this.hatch});

  final TapperGame game;
  final EggHatch hatch;

  @override
  State<_EggHatch> createState() => _EggHatchState();
}

class _EggHatchState extends State<_EggHatch> with TickerProviderStateMixin {
  int _taps = 0;

  /// A wobble after every tap, and a slow idle wobble.
  late final AnimationController _wobble = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  /// The burst and reveal, after the last tap.
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.hatch.firstEgg ? 2200 : 1300),
  );

  /// Turns the light rays slowly while the companion is on screen.
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  bool get _open => _taps >= widget.hatch.taps;

  @override
  void dispose() {
    _wobble.dispose();
    _idle.dispose();
    _reveal.dispose();
    _spin.dispose();
    super.dispose();
  }

  void _tap() {
    if (_open) return;
    setState(() => _taps++);
    _wobble.forward(from: 0);
    if (_open) {
      HapticFeedback.heavyImpact();
      _reveal.forward(from: 0);
      _spin.repeat();
    } else {
      HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hatch = widget.hatch;
    final light = Color(hatch.rarity.color);
    return Material(
      color: const Color(0xD9060A24),
      child: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_wobble, _idle, _reveal, _spin]),
          builder: (context, _) {
            final r = Curves.easeOutBack.transform(_reveal.value.clamp(0, 1));
            return Stack(
              alignment: Alignment.center,
              children: [
                if (_open)
                  Positioned.fill(
                    child: Opacity(
                      opacity: _reveal.value.clamp(0.0, 1.0),
                      child: CustomPaint(
                        painter: _RaysPainter(light, _spin.value),
                      ),
                    ),
                  ),
                if (!_open) _egg(light),
                if (_open) _revealed(hatch, r),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _egg(Color light) {
    final crack = _taps / widget.hatch.taps;
    final w = sin(_wobble.value * pi * 3) * (1 - _wobble.value) * 0.28;
    final idle = (_idle.value - 0.5) * 0.08;
    return GestureDetector(
      key: const Key('egg'),
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.rotate(
              angle: w * (1 + crack) + idle,
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 160,
                height: 200,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(
                    Radius.elliptical(80, 110),
                  ),
                  gradient: const RadialGradient(
                    center: Alignment(-0.3, -0.4),
                    colors: [Color(0xFFFFF8E7), Color(0xFFE8D6B0)],
                  ),
                  border: Border.all(color: Palette.ink, width: 5),
                  boxShadow: [
                    BoxShadow(
                      color: light.withValues(alpha: 0.25 + crack * 0.6),
                      blurRadius: 30 + crack * 50,
                      spreadRadius: crack * 14,
                    ),
                  ],
                ),
                child: CustomPaint(painter: _EggPainter(_taps, light)),
              ),
            ),
            const SizedBox(height: 36),
            Opacity(
              opacity: 0.5 + _idle.value * 0.5,
              child: const Icon(
                Icons.touch_app_rounded,
                size: 44,
                color: Palette.text,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _revealed(EggHatch hatch, double r) {
    final c = hatch.companion;
    final color = companionColor(c.role);
    final meta = widget.game.meta;
    // The silhouette fills in with colour as it hops out.
    final fill = ((_reveal.value - 0.35) / 0.5).clamp(0.0, 1.0);
    final textIn = ((_reveal.value - 0.6) / 0.4).clamp(0.0, 1.0);
    final room = hatch.isNew && meta.hasRoomFor(c);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Transform.scale(
            scale: 0.3 + 0.7 * r,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color.lerp(const Color(0xFF0B0F2A), color, fill),
                border: Border.all(color: Palette.ink, width: 5),
                boxShadow: [
                  BoxShadow(
                    color: Color(hatch.rarity.color).withValues(alpha: 0.7),
                    blurRadius: 40,
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: Icon(
                Icons.pets,
                size: 84,
                color: Color.lerp(Colors.black, Colors.white, fill),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Opacity(
            opacity: textIn,
            child: Column(
              children: [
                OutlinedText(
                  hatch.rarity.label,
                  size: 18,
                  color: Color(hatch.rarity.color),
                ),
                OutlinedText(c.name, size: 40, textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  c.describe(hatch.levelAfter),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Palette.text),
                ),
                const SizedBox(height: 12),
                _HatchBadge(hatch: hatch),
                const SizedBox(height: 24),
                if (room)
                  Row(
                    children: [
                      Expanded(
                        child: ChunkyButton(
                          label: 'Later',
                          color: ChunkyColor.grey,
                          onPressed: textIn < 1
                              ? null
                              : () => widget.game.finishHatch(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChunkyButton(
                          label: 'Take along',
                          onPressed: textIn < 1
                              ? null
                              : () => widget.game.finishHatch(takeAlong: true),
                        ),
                      ),
                    ],
                  )
                else
                  ChunkyButton(
                    label: 'Continue',
                    onPressed: textIn < 1
                        ? null
                        : () => widget.game.finishHatch(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// NEW for a new companion, the level jump for a duplicate, or the Shards
/// a maxed duplicate paid.
class _HatchBadge extends StatelessWidget {
  const _HatchBadge({required this.hatch});

  final EggHatch hatch;

  @override
  Widget build(BuildContext context) {
    final String text;
    final Color color;
    if (hatch.isNew) {
      text = 'NEW';
      color = Palette.ruby;
    } else if (hatch.shards > 0) {
      text = '+${hatch.shards} Shards';
      color = Palette.shard;
    } else {
      text = 'Lv ${hatch.levelBefore} → ${hatch.levelAfter}';
      color = Palette.leaf;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.ink, width: 3),
      ),
      child: OutlinedText(text, size: 18),
    );
  }
}

/// Cracks on the egg: one more jagged line for every tap, glowing in the
/// rarity's colour.
class _EggPainter extends CustomPainter {
  _EggPainter(this.cracks, this.light);

  final int cracks;
  final Color light;

  static const _lines = [
    [
      Offset(0.5, 0.08),
      Offset(0.42, 0.22),
      Offset(0.55, 0.32),
      Offset(0.47, 0.45),
    ],
    [
      Offset(0.15, 0.5),
      Offset(0.3, 0.46),
      Offset(0.36, 0.56),
      Offset(0.5, 0.5),
    ],
    [
      Offset(0.85, 0.42),
      Offset(0.7, 0.5),
      Offset(0.66, 0.62),
      Offset(0.52, 0.6),
    ],
    [Offset(0.3, 0.8), Offset(0.4, 0.7), Offset(0.48, 0.76), Offset(0.5, 0.62)],
    [Offset(0.72, 0.82), Offset(0.62, 0.72), Offset(0.56, 0.68)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = light
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final line = Paint()
      ..color = const Color(0xFF3B2A12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    // Spots, so it reads as an egg before any crack.
    final spot = Paint()..color = const Color(0x33A07A3A);
    for (final o in const [
      Offset(0.3, 0.3),
      Offset(0.7, 0.25),
      Offset(0.65, 0.7),
      Offset(0.25, 0.65),
    ]) {
      canvas.drawCircle(Offset(o.dx * size.width, o.dy * size.height), 9, spot);
    }
    for (var i = 0; i < min(cracks, _lines.length); i++) {
      final path = Path();
      final pts = _lines[i];
      path.moveTo(pts[0].dx * size.width, pts[0].dy * size.height);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx * size.width, p.dy * size.height);
      }
      canvas.drawPath(path, glow);
      canvas.drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(_EggPainter old) => old.cracks != cracks;
}

/// Light rays behind the companion as it hops out.
class _RaysPainter extends CustomPainter {
  _RaysPainter(this.color, this.turn);

  final Color color;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.36);
    final len = size.longestSide;
    final paint = Paint()..color = color.withValues(alpha: 0.22);
    const rays = 14;
    for (var i = 0; i < rays; i++) {
      final a = (i / rays + turn) * 2 * pi;
      final w = pi / rays / 2;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + cos(a - w) * len, c.dy + sin(a - w) * len)
        ..lineTo(c.dx + cos(a + w) * len, c.dy + sin(a + w) * len)
        ..close();
      canvas.drawPath(path, paint);
    }
    canvas.drawCircle(
      c,
      120,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60),
    );
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.turn != turn;
}
