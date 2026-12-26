import 'package:flutter/material.dart';

/// The logo: the film strip on the brand's gradient circle, drawn like the
/// launcher icon (`assets/brand/launcher/`). Shown on the first run and in
/// About.
class AppBadge extends StatelessWidget {
  const AppBadge({super.key, this.size = 72});

  final double size;

  /// The badge's gradient, top left to bottom right. The launcher icon and
  /// the Play icon use the same two colours (`assets/brand/README.md`).
  static const edge = Color(0xFF1EA3A8);
  static const base = Color(0xFF0E5A66);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [edge, base],
        ),
      ),
      child: Center(
        child: FilmstripGlyph(
          size: size * 0.5,
          color: const Color(0xFFFFFFFF),
        ),
      ),
    ),
  );
}

/// The film strip with one frame lit: `assets/brand/filmstrip.svg`, a 24×24
/// outline with a 1.8 stroke, round caps and joins, scaled to [size].
class FilmstripGlyph extends StatelessWidget {
  const FilmstripGlyph({super.key, this.size = 24, this.color});

  final double size;

  /// Defaults to the theme's `onSurface`.
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _FilmstripPainter(
      color ?? Theme.of(context).colorScheme.onSurface,
    ),
  );
}

class _FilmstripPainter extends CustomPainter {
  const _FilmstripPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    // The strip.
    canvas.drawRRect(
      RRect.fromLTRBR(2.6 * k, 3.6 * k, 21.4 * k, 20.4 * k, Radius.circular(k)),
      line,
    );
    // The rails above and below the frames.
    for (final y in const [8.2, 15.8]) {
      canvas.drawLine(Offset(2.6 * k, y * k), Offset(21.4 * k, y * k), line);
    }
    // The lit frame, filled and stroked as in the SVG.
    final frame = Rect.fromLTRB(8.65 * k, 8.2 * k, 15.35 * k, 15.8 * k);
    canvas
      ..drawRect(frame, fill)
      ..drawRect(frame, line);
    // The sprocket holes.
    for (final y in const [5.9, 18.1]) {
      for (final x in const [5.4, 9.8, 14.2, 18.6]) {
        canvas.drawCircle(Offset(x * k, y * k), 0.8 * k, fill);
      }
    }
  }

  @override
  bool shouldRepaint(_FilmstripPainter old) => old.color != color;
}
