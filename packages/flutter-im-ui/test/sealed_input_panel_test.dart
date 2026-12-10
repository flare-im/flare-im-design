import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sealed PIN uses a number keyboard and clears on submit', (
    tester,
  ) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareSealedInputPanel(
            prompt: 'Enter PIN',
            pluginName: 'Example source',
            pluginIcon: 'lock',
            kind: FlareSealedKind.pin,
            onSubmit: (value) => submitted = value,
            onCancel: () => fail('Unexpected cancellation'),
          ),
        ),
      ),
    );
    final field = find.byType(TextField);
    final input = tester.widget<TextField>(field);
    expect(input.keyboardType, TextInputType.number);
    expect(input.obscureText, isTrue);
    expect(input.enableInteractiveSelection, isFalse);
    expect(input.enableIMEPersonalizedLearning, isFalse);
    expect(find.text('Example source'), findsOneWidget);
    expect(tester.widget<FlareIcon>(find.byType(FlareIcon)).name, 'lock');
    await tester.enterText(field, '0a123456');
    await tester.pump();
    await tester.tap(
      find.widgetWithText(FlareButton, const FlareStrings().confirm),
    );
    await tester.pump();
    expect(submitted, '0123456');
    expect(input.controller!.text, isEmpty);
  });

  testWidgets(
    'sealed password masks input and cancel clears without submitting',
    (tester) async {
      var cancelled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareSealedInputPanel(
              prompt: 'Enter password',
              pluginName: 'Example source',
              kind: FlareSealedKind.password,
              onSubmit: (_) => fail('Unexpected answer'),
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      );
      final field = find.byType(TextField);
      final input = tester.widget<TextField>(field);
      expect(input.keyboardType, TextInputType.visiblePassword);
      expect(input.obscureText, isTrue);
      await tester.enterText(field, 'test password');
      await tester.pump();
      await tester.tap(
        find.widgetWithText(FlareButton, const FlareStrings().cancel),
      );
      await tester.pump();
      expect(cancelled, isTrue);
      expect(input.controller!.text, isEmpty);
    },
  );
}
