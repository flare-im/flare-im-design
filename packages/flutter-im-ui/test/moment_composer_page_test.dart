import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _editor(
  WidgetTester tester, {
  required FlareStrings strings,
  required ValueChanged<String> submit,
  required VoidCallback back,
  bool dark = false,
  bool busy = false,
  List<String> images = const [],
}) => tester.pumpWidget(
  MaterialApp(
    theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
    home: FlareStringsScope(
      strings: strings,
      child: Scaffold(
        body: FlareMomentComposer(
          layout: FlareMomentComposerLayout.page,
          postLabel: strings.post,
          visibility: strings.momentAudienceSheetFriends,
          locationLabel: strings.pickLocation,
          maxImages: 0,
          images: images,
          imagesSlot: const SizedBox.shrink(),
          busy: busy,
          onSubmit: submit,
          onCancel: back,
        ),
      ),
    ),
  ),
);

void main() {
  for (final (width, dark, strings) in [
    (390.0, false, const FlareStrings()),
    (720.0, true, flareStringsEnglish),
  ]) {
    testWidgets('moment page follows the header and input design at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      addTearDown(tester.view.reset);
      var backs = 0;
      final submitted = <String>[];
      await _editor(
        tester,
        strings: strings,
        dark: dark,
        submit: submitted.add,
        back: () => backs++,
      );
      await tester.pumpAndSettle();
      final title = find.text(strings.momentPublishTitle);
      final back = find.byTooltip(strings.back);
      final submit = find.widgetWithText(FlareButton, strings.post);
      final editor = find.byType(TextField);
      expect(tester.getCenter(back).dx, lessThan(tester.getCenter(title).dx));
      expect(tester.getCenter(title).dx, lessThan(tester.getCenter(submit).dx));
      expect(
        tester.widget<FlareButton>(submit).appearance,
        FlareButtonAppearance.text,
      );
      expect(tester.widget<FlareButton>(submit).disabled, isTrue);
      expect(find.text(strings.momentPublishPlaceholder), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(strings.momentContentLabel)),
        findsOneWidget,
      );
      expect(find.text(strings.momentAudienceSheetFriends), findsOneWidget);
      final field = tester.getRect(editor);
      expect(field.left, 18);
      expect(width - field.right, 18);
      expect(field.height, greaterThanOrEqualTo(104));
      final painted = InputDecorator.containerOf(
        tester.element(find.byType(EditableText)),
      );
      expect(painted!.size.height, greaterThanOrEqualTo(104));
      final decoration = tester.widget<TextField>(editor).decoration!;
      final colors = FlareColors.of(tester.element(editor));
      expect(decoration.fillColor, colors.bgTertiary);
      expect(
        (decoration.border as OutlineInputBorder).borderRadius,
        BorderRadius.circular(10),
      );
      await tester.enterText(editor, '   ');
      await tester.pump();
      await tester.tap(submit);
      expect(submitted, isEmpty);
      await tester.enterText(editor, '  first line\nsecond line ');
      await tester.pump();
      await tester.tap(submit);
      expect(submitted, ['first line\nsecond line']);
      await tester.tap(back);
      expect(backs, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'the page allows image-only posts and blocks both keys while busy',
    (tester) async {
      const strings = FlareStrings();
      final submitted = <String>[];
      var backs = 0;
      for (final busy in [true, false]) {
        await _editor(
          tester,
          strings: strings,
          busy: busy,
          images: const ['image'],
          submit: submitted.add,
          back: () => backs++,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.post));
        await tester.tap(find.byTooltip(strings.back));
        expect(submitted, busy ? <String>[] : ['']);
        expect(backs, busy ? 0 : 1);
      }
    },
  );
}
