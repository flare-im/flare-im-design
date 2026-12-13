import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _options = [
  FlareSelectOption(value: 'a', label: 'A'),
  FlareSelectOption(value: 'b', label: 'B', disabled: true),
  FlareSelectOption(value: 'c', label: 'C'),
];

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets(
    'picker fields enforce the three minima and one disabled opacity',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const Row(
            children: [
              FlareSelect(value: 'a', options: _options, disabled: true),
              FlareTimePicker(disabled: true),
              FlareDatePicker(disabled: true),
            ],
          ),
        ),
      );
      for (final (type, width) in [
        (FlareSelect, FlareSizes.componentSelectFieldMinWidth),
        (FlareTimePicker, FlareSizes.componentTimeFieldMinWidth),
        (FlareDatePicker, FlareSizes.componentDateFieldMinWidth),
      ]) {
        final field = find.byType(type);
        expect(tester.getSize(field).width, width);
        final opacity = find.descendant(
          of: field,
          matching: find.byType(Opacity),
        );
        expect(tester.widget<Opacity>(opacity).opacity, FlareOpacity.disabled);
        await tester.tap(field);
        await tester.pumpAndSettle();
        expect(find.byType(FlareBottomSheet), findsNothing);
      }
    },
  );

  testWidgets('the checked row is marked and disabled choices never submit', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      _host(
        FlareSelect(
          value: 'a',
          options: _options,
          onChanged: (value) => picked = value,
        ),
      ),
    );
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    final check = find.byWidgetPredicate(
      (widget) => widget is FlareIcon && widget.name == 'check',
    );
    expect(tester.widget<FlareIcon>(check).size, FlareSizes.iconSizeMd);
    expect(
      tester
          .widget<Opacity>(
            find
                .ancestor(of: find.text('B'), matching: find.byType(Opacity))
                .first,
          )
          .opacity,
      FlareOpacity.disabled,
    );
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    await tester.tap(find.text('C'));
    await tester.pumpAndSettle();
    expect(picked, 'c');
  });

  testWidgets(
    'time uses five touch rows, token digits and an explicit confirmation',
    (tester) async {
      String? picked;
      await tester.pumpWidget(
        _host(
          FlareTimePicker(value: '01:05', onChanged: (value) => picked = value),
        ),
      );
      await tester.tap(find.text('01:05'));
      await tester.pumpAndSettle();
      final columns = find.byType(ListView);
      expect(columns, findsNWidgets(2));
      for (final column in [columns.first, columns.last]) {
        expect(
          tester.getSize(column),
          const Size(2 * FlareSizes.touchTarget, 5 * FlareSizes.touchTarget),
        );
        final values = tester.widgetList<Text>(
          find.descendant(of: column, matching: find.byType(Text)),
        );
        expect(values, isNotEmpty);
        expect(
          values.map((value) => value.style?.fontSize),
          everyElement(FlareSizes.fontSize2xl),
        );
      }
      await tester.tap(find.text('02'));
      expect(picked, isNull);
      await tester.tap(find.text(const FlareStrings().confirm));
      await tester.pumpAndSettle();
      expect(picked, '02:05');
    },
  );

  testWidgets('unavailable dates are dimmed and cannot be picked', (
    tester,
  ) async {
    String? picked;
    await tester.pumpWidget(
      _host(
        FlareDatePicker(
          value: '2026-09-15',
          min: '2026-09-10',
          onChanged: (value) => picked = value,
        ),
      ),
    );
    await tester.tap(find.text('2026-09-15'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Opacity>(
            find
                .ancestor(of: find.text('9'), matching: find.byType(Opacity))
                .first,
          )
          .opacity,
      FlareOpacity.disabled,
    );
    await tester.tap(find.text('9'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    expect(picked, '2026-09-10');
  });
}
