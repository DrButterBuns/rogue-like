import 'package:material_ui/material_ui.dart';

/// The chunky casual look (0.18.0): thick navy outlines, glossy 3D
/// buttons, bold outlined type on a bright blue field.
///
/// Everything visual that more than one screen shares lives here, so the
/// look can be tuned in one place.
abstract final class Palette {
  /// The outline colour on buttons, bars, panels and outlined text.
  static const ink = Color(0xFF1B2560);

  /// The blue field behind every screen, top to bottom.
  static const fieldTop = Color(0xFF3F78F0);
  static const fieldBottom = Color(0xFF2140B4);

  /// Dark inset panels (pills, stat boxes, tiles) on the field.
  static const panel = Color(0xFF14205A);
  static const panelBorder = Color(0xFF0E1640);

  /// Raised panels (cards and list tiles) on the field.
  static const card = Color(0xFF2A4BC4);
  static const cardBorder = ink;

  /// Light text on the field.
  static const text = Color(0xFFFFFFFF);
  static const textSoft = Color(0xFFD6E2FF);
  static const textMuted = Color(0xFF9DB4F5);

  static const gold = Color(0xFFFFC93C);
  static const sky = Color(0xFF2A86F0);
  static const leaf = Color(0xFF45B02C);
  static const ruby = Color(0xFFE8384F);
  static const shard = Color(0xFFC77DFF);
  static const ember = Color(0xFFFF7A2F);
  static const badge = Color(0xFFFF3B5C);
}

/// Font families bundled in assets/fonts.
abstract final class Fonts {
  /// Chunky display face for titles, buttons and numbers.
  static const display = 'LilitaOne';

  /// Rounded body face.
  static const body = 'Fredoka';
}

/// A solid outline drawn with shadows, so outlined text stays one Text
/// widget (tests and screen readers see it once).
List<Shadow> outlineShadows({
  double width = 2,
  double drop = 3,
  Color color = Palette.ink,
}) => [
  for (final o in const [
    Offset(1, 0),
    Offset(-1, 0),
    Offset(0, 1),
    Offset(0, -1),
    Offset(0.7, 0.7),
    Offset(-0.7, 0.7),
    Offset(0.7, -0.7),
    Offset(-0.7, -0.7),
  ])
    Shadow(color: color, offset: o * width),
  if (drop > 0) Shadow(color: color, offset: Offset(0, drop)),
];

/// The display face, white with a navy outline.
TextStyle displayStyle(
  double size, {
  Color color = Palette.text,
  double? outline,
  double? drop,
}) => TextStyle(
  fontFamily: Fonts.display,
  fontSize: size,
  height: 1.1,
  letterSpacing: 0.4,
  color: color,
  fontWeight: FontWeight.w400,
  shadows: outlineShadows(
    width: outline ?? (size >= 26 ? 2.4 : 1.6),
    drop: drop ?? (size >= 26 ? 3.5 : 2),
  ),
);

/// White outlined display text.
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    this.size = 20,
    this.color = Palette.text,
    this.textAlign,
    this.maxLines,
  });

  final String text;
  final double size;
  final Color color;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: displayStyle(size, color: color),
  );
}

/// The blue field with its faint dot pattern, behind every screen.
class GameBackground extends StatelessWidget {
  const GameBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Palette.fieldTop, Palette.fieldBottom],
        ),
      ),
      child: CustomPaint(painter: const DotsPainter(), child: child),
    );
  }
}

/// Faint round dots in a grid, like a printed game board.
class DotsPainter extends CustomPainter {
  const DotsPainter();

  static const spacing = 44.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x12FFFFFF);
    for (var y = 20.0; y < size.height; y += spacing) {
      for (var x = 20.0; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 7, paint);
      }
    }
  }

  @override
  bool shouldRepaint(DotsPainter oldDelegate) => false;
}

/// The colour sets for [ChunkyButton].
enum ChunkyColor {
  yellow(
    Color(0xFFFFE766),
    Color(0xFFFFB300),
    Color(0xFFE58A00),
    Color(0xFF3B1F00),
  ),
  blue(Color(0xFF6FC8FF), Color(0xFF2A86F0), Color(0xFF1C5EC4), Colors.white),
  green(Color(0xFF9BEA6B), Color(0xFF45B02C), Color(0xFF2E8A1C), Colors.white),
  red(Color(0xFFFF8A8A), Color(0xFFE8384F), Color(0xFFB8233A), Colors.white),
  grey(
    Color(0xFFB9C1D6),
    Color(0xFF8C96B0),
    Color(0xFF6F7892),
    Color(0xFF4A5372),
  );

  const ChunkyColor(this.top, this.bottom, this.lip, this.label);

  final Color top;
  final Color bottom;

  /// The darker band along the bottom edge that makes it look 3D.
  final Color lip;
  final Color label;

  /// Dark labels read better without an outline; white ones need one.
  bool get outlined => label == Colors.white;
}

/// A glossy 3D button with a navy outline that sinks when pressed.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = ChunkyColor.yellow,
    this.icon,
    this.height = 56,
    this.fontSize = 22,
    this.radius = 18,
    this.expand = true,
    this.badge,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onPressed;
  final ChunkyColor color;
  final IconData? icon;
  final double height;
  final double fontSize;
  final double radius;

  /// Stretch to the available width.
  final bool expand;

  /// A red count bubble on the top right corner.
  final String? badge;
  final String? tooltip;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  static const _depth = 5.0;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final c = enabled ? widget.color : ChunkyColor.grey;
    final sink = _down ? _depth - 1 : 0.0;
    final labelStyle = c.outlined
        ? displayStyle(widget.fontSize, color: c.label, outline: 1.6, drop: 2)
        : TextStyle(
            fontFamily: Fonts.display,
            fontSize: widget.fontSize,
            height: 1.1,
            letterSpacing: 0.4,
            color: c.label,
          );
    Widget face = Container(
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: Palette.ink, width: 3),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.top, c.bottom],
        ),
      ),
      child: Stack(
        children: [
          // The lip along the bottom and the shine along the top.
          Positioned(
            left: -16,
            right: -16,
            bottom: 0,
            height: 7,
            child: ColoredBox(color: c.lip),
          ),
          Positioned(
            left: 4,
            right: 4,
            top: 3,
            height: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x80FFFFFF),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      color: c.label,
                      size: widget.fontSize + 4,
                      shadows: c.outlined ? outlineShadows(drop: 2) : null,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    face = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: face,
    );
    Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onPressed,
      child: SizedBox(
        height: widget.height + _depth,
        width: widget.expand ? double.infinity : null,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The dark base the face sits on.
            Positioned(
              left: 0,
              right: 0,
              top: _depth,
              height: widget.height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.ink,
                  borderRadius: BorderRadius.circular(widget.radius),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 60),
              left: 0,
              right: 0,
              top: sink,
              height: widget.height,
              child: face,
            ),
            if (widget.badge != null)
              Positioned(
                top: -10 + sink,
                right: -8,
                child: CountBadge(widget.badge!),
              ),
          ],
        ),
      ),
    );
    if (!widget.expand) {
      button = IntrinsicWidth(child: button);
    }
    button = Semantics(
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: button,
      ),
    );
    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// A round 3D icon button, like pause and settings.
class ChunkyIconButton extends StatelessWidget {
  const ChunkyIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.color = ChunkyColor.blue,
    this.size = 46,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final ChunkyColor color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onPressed,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Palette.ink, width: 3),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.top, color.bottom],
              ),
              boxShadow: const [
                BoxShadow(color: Palette.ink, offset: Offset(0, 4)),
              ],
            ),
            child: Icon(icon, color: color.label, size: size * 0.52),
          ),
        ),
      ),
    );
  }
}

/// The red count bubble on buttons and nav tabs. An empty text draws a dot.
class CountBadge extends StatelessWidget {
  const CountBadge(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final dot = text.isEmpty;
    return Container(
      constraints: BoxConstraints(minWidth: dot ? 16 : 24),
      height: dot ? 16 : 24,
      padding: EdgeInsets.symmetric(horizontal: dot ? 0 : 6),
      decoration: BoxDecoration(
        color: Palette.badge,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 2.5),
      ),
      alignment: Alignment.center,
      child: dot
          ? null
          : Text(
              text,
              style: const TextStyle(
                fontFamily: Fonts.display,
                fontSize: 13,
                height: 1,
                color: Colors.white,
              ),
            ),
    );
  }
}

/// A dark rounded pill: currencies in the top bar, small chips.
BoxDecoration pillDecoration() => BoxDecoration(
  color: Palette.panel,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: Palette.panelBorder, width: 2.5),
);

/// A raised blue card with a navy outline and a hard drop shadow.
BoxDecoration cardDecoration({
  Color color = Palette.card,
  Color border = Palette.ink,
  double radius = 18,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: border, width: 3),
  boxShadow: const [BoxShadow(color: Palette.ink, offset: Offset(0, 4))],
);

/// A dark sunken box on the field.
BoxDecoration insetDecoration({double radius = 16}) => BoxDecoration(
  color: Palette.panel,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: Palette.panelBorder, width: 3),
);

/// The app theme: the body font, dark text colours that read on blue,
/// and Material widgets (buttons, chips, tiles) dressed in the chunky look.
ThemeData gameTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.sky,
      brightness: Brightness.dark,
      primary: Palette.gold,
      onPrimary: const Color(0xFF3B1F00),
      secondary: Palette.sky,
      surface: Palette.card,
      onSurface: Colors.white,
    ),
    fontFamily: Fonts.body,
  );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
    side: BorderSide(color: Palette.ink, width: 3),
  );
  final buttonText = const TextStyle(
    fontFamily: Fonts.display,
    fontSize: 18,
    letterSpacing: 0.4,
  );
  return base.copyWith(
    scaffoldBackgroundColor: Palette.fieldBottom,
    textTheme: base.textTheme.apply(
      fontFamily: Fonts.body,
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.gold,
        foregroundColor: const Color(0xFF3B1F00),
        disabledBackgroundColor: const Color(0xFF8C96B0),
        disabledForegroundColor: const Color(0xFF4A5372),
        shape: shape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Palette.sky,
        foregroundColor: Colors.white,
        side: const BorderSide(color: Palette.ink, width: 3),
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        textStyle: buttonText,
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Palette.panel,
      selectedColor: Palette.gold,
      side: const BorderSide(color: Palette.ink, width: 2),
      labelStyle: const TextStyle(fontFamily: Fonts.body, fontSize: 14),
      secondaryLabelStyle: const TextStyle(
        fontFamily: Fonts.body,
        fontSize: 14,
        color: Color(0xFF3B1F00),
      ),
      checkmarkColor: const Color(0xFF3B1F00),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerColor: const Color(0x406E95F2),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(seconds: 1)),
  );
}

/// Outline shadows as constants, for const TextStyles across the menus:
/// a 2 px navy outline with a 3 px drop.
const kOutline = <Shadow>[
  Shadow(color: Palette.ink, offset: Offset(2, 0)),
  Shadow(color: Palette.ink, offset: Offset(-2, 0)),
  Shadow(color: Palette.ink, offset: Offset(0, 2)),
  Shadow(color: Palette.ink, offset: Offset(0, -2)),
  Shadow(color: Palette.ink, offset: Offset(1.4, 1.4)),
  Shadow(color: Palette.ink, offset: Offset(-1.4, 1.4)),
  Shadow(color: Palette.ink, offset: Offset(1.4, -1.4)),
  Shadow(color: Palette.ink, offset: Offset(-1.4, -1.4)),
  Shadow(color: Palette.ink, offset: Offset(0, 3)),
];
