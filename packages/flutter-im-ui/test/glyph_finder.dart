import 'package:flare_im_design/src/components/flare_stroke_glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Finder strokeGlyph(String name) => find.byWidgetPredicate(
  (widget) =>
      widget is CustomPaint &&
      widget.painter is FlareStrokeGlyph &&
      (widget.painter! as FlareStrokeGlyph).name == name,
  description: 'FlareStrokeGlyph($name)',
);

Color strokeColor(WidgetTester tester, String name) =>
    (tester.widget<CustomPaint>(strokeGlyph(name)).painter! as FlareStrokeGlyph)
        .color;
