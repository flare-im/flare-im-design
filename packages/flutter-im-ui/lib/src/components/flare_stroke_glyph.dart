import 'package:flutter/widgets.dart';

import '../generated/icon_glyphs.dart';

/// A semantic glyph on the shared 24-unit grid.
class FlareStrokeGlyph extends CustomPainter {
  const FlareStrokeGlyph(this.name, this.color, {this.filled = false});

  final String name;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / flareGlyphGrid;
    final path = flareGlyphPaths[name]!(scale);
    final paint = Paint()..color = color;
    if (filled) canvas.drawPath(path, paint);
    if (flareGlyphDots[name] case (final x, final y, final radius)) {
      canvas.drawCircle(Offset(x * scale, y * scale), radius * scale, paint);
    }
    canvas.drawPath(
      path,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = flareGlyphStroke * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(FlareStrokeGlyph oldDelegate) =>
      oldDelegate.name != name ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled;
}
