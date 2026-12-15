import 'package:flutter/widgets.dart';

import '../generated/icon_glyphs.dart';

/// A single, stroke-only Lucide path at the requested logical size.
class FlareStrokeGlyph extends CustomPainter {
  const FlareStrokeGlyph(this.name, this.color);

  final String name;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = flareGlyphPaths[name]!(size.width / flareGlyphGrid);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = flareGlyphStroke * size.width / flareGlyphGrid
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(FlareStrokeGlyph oldDelegate) =>
      oldDelegate.name != name || oldDelegate.color != color;
}
