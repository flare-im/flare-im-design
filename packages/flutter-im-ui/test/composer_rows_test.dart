import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/composer/composer_field_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

/// P6-1 (measured switch to two rows) and P6-2 (the focus edge).
void main() {
  group('flareComposerNeedsTwoRows', () {
    bool decide(double text, {bool lineBreak = false}) =>
        flareComposerNeedsTwoRows(
          textWidth: text,
          containerWidth: 900,
          buttonWidth: 272,
          hasLineBreak: lineBreak,
        );

    test('text that fits exactly stays beside the keys', () {
      expect(decide(628), isFalse);
      expect(decide(0), isFalse);
    });
    test('one pixel more moves the keys below', () {
      expect(decide(628.5), isTrue);
    });
    test('a line break always takes two rows', () {
      expect(decide(10, lineBreak: true), isTrue);
    });
    test('a narrower container or more keys move the keys below', () {
      expect(
        flareComposerNeedsTwoRows(
          textWidth: 500,
          containerWidth: 700,
          buttonWidth: 272,
          hasLineBreak: false,
        ),
        isTrue,
      );
      expect(
        flareComposerNeedsTwoRows(
          textWidth: 500,
          containerWidth: 900,
          buttonWidth: 420,
          hasLineBreak: false,
        ),
        isTrue,
      );
    });
  });

  Future<void> pumpComposer(
    WidgetTester tester, {
    required TextEditingController controller,
    required FocusNode focus,
    // The test font draws every glyph one em wide: a wide window leaves room
    // for sixty of them beside the keys.
    double width = 1600,
    bool leadingButton = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              if (leadingButton)
                TextButton(onPressed: () {}, child: const Text('before')),
              const Spacer(),
              FlareComposer(
                controller: controller,
                focusNode: focus,
                onSend: (_) => true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  RenderComposerFieldRow row(WidgetTester tester) => tester
      .renderObject<RenderComposerFieldRow>(find.byType(ComposerFieldRow));

  Finder send() => strokeGlyph('send');

  testWidgets('only the resize key interpolates blank lines, never IME text', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final controller = TextEditingController(text: 'draft');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await pumpComposer(
      tester,
      controller: controller,
      focus: focus,
      width: 390,
    );
    final input = find.byType(ExtendedTextField);
    final state = tester.state(input);
    final resize = find.byKey(const ValueKey('composer-resize-action'));
    double height() => tester.getSize(input).height;
    final compact = height();
    final order = tester
        .widgetList<IconButton>(find.byType(IconButton))
        .map((key) => key.tooltip)
        .toList();
    await tester.tap(resize);
    await tester.pump();
    expect(height(), compact);
    await tester.pump(FlareMotion.normal ~/ 2);
    final halfway = height();
    expect(halfway, greaterThan(compact));
    await tester.pump(FlareMotion.normal ~/ 2);
    final expanded = height();
    expect(expanded, greaterThan(halfway));
    await tester.tap(resize);
    await tester.pump();
    await tester.pump(FlareMotion.fast ~/ 2);
    final shrinking = height();
    expect(shrinking, allOf(greaterThan(compact), lessThan(expanded)));
    await tester.tap(resize);
    await tester.pump();
    expect(height(), closeTo(shrinking, .01));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump();
    expect(height(), expanded);
    await tester.tap(resize);
    await tester.pump();
    expect(height(), compact);
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.tap(input);
    await tester.pump();
    const composing = TextEditingValue(
      text: '粘贴\n中文\npin',
      selection: TextSelection.collapsed(offset: 9),
      composing: TextRange(start: 6, end: 9),
    );
    tester.testTextInput.updateEditingValue(composing);
    await tester.pump();
    final lines = height();
    expect(lines, allOf(greaterThan(compact), lessThan(expanded)));
    await tester.pump(FlareMotion.normal);
    expect(height(), lines);
    expect(controller.value, composing);
    expect(focus.hasFocus, isTrue);
    expect(tester.state(input), same(state));
    expect(
      tester
          .widgetList<IconButton>(find.byType(IconButton))
          .map((k) => k.tooltip),
      order,
    );
  });

  testWidgets(
    'a wide composer moves its keys below by measured width and back, keeping '
    'the same field, focus, selection, composition and draft',
    (tester) async {
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await pumpComposer(tester, controller: controller, focus: focus);
      await tester.tap(find.byType(ExtendedTextField));
      await tester.pump();
      final editable = tester.state(find.byType(ExtendedTextField));

      // Sixty narrow characters: the old 56-character rule went to two rows;
      // they fit on one line, so the keys stay beside the field.
      controller.text = 'i' * 60;
      await tester.pump();
      expect(row(tester).twoRows, isFalse);
      final field = tester.getRect(find.byType(ExtendedTextField));
      expect(tester.getCenter(send()).dy, closeTo(field.center.dy, 8));

      final long = '周六早上我们在东门集合，一起沿着湖边的小路走到山脚。' * 5;
      final composing = TextRange(start: long.length - 4, end: long.length);
      controller.value = TextEditingValue(
        text: long,
        selection: TextSelection(baseOffset: 2, extentOffset: 6),
        composing: composing,
      );
      await tester.pump();
      expect(row(tester).twoRows, isTrue);
      final wrapped = tester.getRect(find.byType(ExtendedTextField));
      expect(
        tester.getTopLeft(send()).dy,
        greaterThanOrEqualTo(wrapped.bottom),
      );
      expect(tester.getTopRight(send()).dx, greaterThan(wrapped.center.dx));
      expect(
        identical(tester.state(find.byType(ExtendedTextField)), editable),
        isTrue,
      );
      expect(focus.hasFocus, isTrue);
      expect(
        controller.selection,
        const TextSelection(baseOffset: 2, extentOffset: 6),
      );
      expect(controller.value.composing, composing);
      expect(controller.text, long);

      controller.value = const TextEditingValue(
        text: 'short',
        selection: TextSelection.collapsed(offset: 5),
      );
      await tester.pump();
      expect(row(tester).twoRows, isFalse);
      expect(
        identical(tester.state(find.byType(ExtendedTextField)), editable),
        isTrue,
      );
      expect(focus.hasFocus, isTrue);
      expect(controller.selection, const TextSelection.collapsed(offset: 5));
    },
  );

  testWidgets('a line break takes two rows, deleting it goes back', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    final controller = TextEditingController(text: 'a');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await pumpComposer(tester, controller: controller, focus: focus);
    expect(row(tester).twoRows, isFalse);
    controller.text = 'a\nb';
    await tester.pump();
    expect(row(tester).twoRows, isTrue);
    controller.text = 'ab';
    await tester.pump();
    expect(row(tester).twoRows, isFalse);
  });

  testWidgets('the same draft follows the window: narrower takes two rows', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    final controller = TextEditingController(text: 'x' * 70);
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await pumpComposer(tester, controller: controller, focus: focus);
    expect(row(tester).twoRows, isFalse);
    await pumpComposer(
      tester,
      controller: controller,
      focus: focus,
      width: 700,
    );
    expect(row(tester).twoRows, isTrue);
    await pumpComposer(tester, controller: controller, focus: focus);
    expect(row(tester).twoRows, isFalse);
  });

  testWidgets('an empty field is one row whatever its placeholder', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 800);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareComposer(placeholder: '发送给 ${'很长的群名' * 20}'),
          ),
        ),
      ),
    );
    expect(row(tester).twoRows, isFalse);
  });

  group('focus edge', () {
    Container band(WidgetTester tester) => tester.widget<Container>(
      find
          .descendant(
            of: find.byType(FlareComposer),
            matching: find.byType(Container),
          )
          .first,
    );
    // The line under the timeline, and the one focus draws over it.
    BorderSide line(WidgetTester tester) =>
        ((band(tester).decoration! as BoxDecoration).border! as Border).top;
    BorderSide? edge(WidgetTester tester) =>
        ((band(tester).foregroundDecoration as BoxDecoration?)?.border
                as Border?)
            ?.top;

    testWidgets(
      'a pointer only strengthens the top line; Tab draws a 2 px brand edge; '
      'the size never changes',
      (tester) async {
        addTearDown(tester.view.reset);
        final controller = TextEditingController();
        final focus = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focus.dispose);
        await pumpComposer(
          tester,
          controller: controller,
          focus: focus,
          leadingButton: true,
        );
        final colors = FlareColors.of(
          tester.element(find.byType(FlareComposer)),
        );
        final idleSize = tester.getSize(find.byType(FlareComposer));
        expect(line(tester), BorderSide(color: colors.borderPrimary));
        expect(edge(tester), isNull);
        final editable = tester.state(find.byType(ExtendedTextField));

        await tester.tap(find.byType(ExtendedTextField));
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        // Drawing the edge never rebuilds the field under it.
        expect(
          identical(tester.state(find.byType(ExtendedTextField)), editable),
          isTrue,
        );
        expect(edge(tester), BorderSide(color: colors.borderHover));
        expect(line(tester), BorderSide(color: colors.borderPrimary));
        expect(tester.getSize(find.byType(FlareComposer)), idleSize);

        // Leave, then come back by keyboard from the button before it.
        focus.unfocus();
        await tester.pump();
        expect(edge(tester), isNull);
        Focus.of(tester.element(find.text('before'))).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        expect(
          edge(tester),
          BorderSide(
            color: colors.primary,
            width: FlareSizes.componentFocusRingWidth,
          ),
        );
        expect(tester.getSize(find.byType(FlareComposer)), idleSize);
        expect(
          identical(tester.state(find.byType(ExtendedTextField)), editable),
          isTrue,
        );

        // A click into the field it already has goes back to the pointer line.
        await tester.tap(find.byType(ExtendedTextField));
        await tester.pump();
        expect(edge(tester), BorderSide(color: colors.borderHover));
        expect(tester.getSize(find.byType(FlareComposer)), idleSize);
      },
    );
  });
}
