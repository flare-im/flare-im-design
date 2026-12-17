import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const steps = FlarePluginStepsBlock(
  items: [
    (label: '填写资料', state: FlarePluginStepState.done),
    (label: '核对材料', state: FlarePluginStepState.current),
    (label: '审核', state: FlarePluginStepState.pending),
    (label: '结果', state: FlarePluginStepState.pending),
  ],
);

Widget host(double width, Widget child) => MaterialApp(
  home: Scaffold(
    body: SizedBox(width: width, child: child),
  ),
);

void main() {
  testWidgets('bar steps share the row and keep each label below its segment', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final width in [288.0, 358.0, 740.0]) {
      await tester.pumpWidget(
        host(
          width,
          const FlarePluginStepsView(
            block: steps,
            variant: FlarePluginStepsVariant.bar,
          ),
        ),
      );
      final bars = find.descendant(
        of: find.byType(FlarePluginStepsView),
        matching: find.byType(ColoredBox),
      );
      expect(bars, findsNWidgets(4));
      final colors = FlareColors.of(tester.element(bars.first));
      final expected = [
        colors.primary,
        colors.primary,
        colors.borderPrimary,
        colors.borderPrimary,
      ];
      for (final (i, step) in steps.items.indexed) {
        final bar = tester.getRect(bars.at(i));
        final title = tester.getRect(find.text(step.label));
        final style = tester.widget<Text>(find.text(step.label)).style!;
        final current = step.state == FlarePluginStepState.current;
        expect(
          style.color,
          current ? colors.primaryText : colors.textSecondary,
        );
        expect(style.fontWeight, current ? FontWeight.w600 : FontWeight.w500);
        expect(bar.width, closeTo((width - 18) / 4, 0.01));
        expect(bar.height, 3);
        expect(tester.widget<ColoredBox>(bars.at(i)).color, expected[i]);
        expect(title.center.dx, closeTo(bar.center.dx, 0.01));
        expect(title.top - bar.bottom, 8);
        expect(title.height, lessThan(24));
      }
      expect(
        find.bySemanticsLabel(RegExp(r'^第 2 步，共 4 步: 核对材料')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
    semantics.dispose();
  });

  testWidgets(
    'a failed step keeps its error colour and long labels wrap on a narrow phone',
    (tester) async {
      const block = FlarePluginStepsBlock(
        items: [
          (label: 'Details', state: FlarePluginStepState.done),
          (label: 'Documents', state: FlarePluginStepState.failed),
          (label: 'Review', state: FlarePluginStepState.pending),
          (label: 'Result', state: FlarePluginStepState.pending),
        ],
      );
      await tester.pumpWidget(
        host(
          288,
          const FlarePluginStepsView(
            block: block,
            variant: FlarePluginStepsVariant.bar,
          ),
        ),
      );
      final failed = find.byKey(const ValueKey('flare-plugin-step-failed'));
      final bar = find.descendant(
        of: failed,
        matching: find.byType(ColoredBox),
      );
      expect(
        tester.widget<ColoredBox>(bar).color,
        FlareColors.of(tester.element(failed)).error,
      );
      expect(
        tester.getSize(find.text('Documents')).height,
        inInclusiveRange(25, 44),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('numbered markers remain the default', (tester) async {
    await tester.pumpWidget(
      host(358, const FlarePluginStepsView(block: steps)),
    );
    expect(find.text('2'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.byType(FlareIcon), findsOneWidget);
  });
}
