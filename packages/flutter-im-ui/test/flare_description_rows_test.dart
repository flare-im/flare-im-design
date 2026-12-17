import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('aligned descriptions keep the edges and divide only rows', (
    tester,
  ) async {
    const fields = [
      FlarePluginField(label: '类型', value: '文档'),
      FlarePluginField(
        label: 'Created by',
        value: 'An author with a long name',
      ),
    ];
    await tester.pumpWidget(
      host(
        const SizedBox(
          width: 288,
          child: FlareDescriptionRows(
            fields: fields,
            variant: FlareDescriptionRowsVariant.aligned,
          ),
        ),
      ),
    );
    final divider = find.byType(Divider);
    expect(divider, findsOneWidget);
    final line = tester.getRect(divider);
    expect(line.top, greaterThan(tester.getBottomLeft(find.text('文档')).dy));
    expect(
      line.bottom,
      lessThan(tester.getTopLeft(find.text('Created by')).dy),
    );
    for (final field in fields) {
      final label = tester.getRect(find.text(field.label));
      final value = tester.getRect(find.text(field.value));
      final text = tester.widget<Text>(find.text(field.value));
      expect(label.left, line.left);
      expect(value.right, line.right);
      expect(value.left, greaterThan(label.right));
      expect(text.textAlign, TextAlign.end);
      expect(text.style!.fontWeight, FontWeight.w600);
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(host(const FlareDescriptionRows(fields: fields)));
    expect(find.byType(Divider), findsNothing);
    expect(tester.widget<Text>(find.text('文档')).style!.fontWeight, isNull);
  });
}
