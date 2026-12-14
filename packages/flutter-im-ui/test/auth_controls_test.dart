import 'dart:ui' show Tristate;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _mount(
  WidgetTester tester,
  Widget form, {
  Size size = const Size(390, 844),
  bool dark = false,
  bool registering = false,
  bool reduceMotion = false,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? ThemeData.dark() : ThemeData.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: FlareAuthShell(
          product: 'Flare IM',
          title: 'Welcome',
          headline: 'First\nSecond',
          subtitle: 'Sign in',
          registering: registering,
          child: form,
        ),
      ),
    ),
  );
}

Border _outline(WidgetTester tester, Finder input) {
  final box = tester.widget<Container>(
    find
        .descendant(
          of: input,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container && widget.foregroundDecoration != null,
          ),
        )
        .first,
  );
  return (box.foregroundDecoration! as BoxDecoration).border! as Border;
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'auth outline, semantic requirement and disabled action (dark=$dark)',
      (tester) async {
        final colors = dark ? FlareColors.dark : FlareColors.light;
        await _mount(
          tester,
          const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FlareFormField(
                label: 'Account',
                required: true,
                child: FlareInput(),
              ),
              FlareFormField(label: 'Name', child: FlareInput()),
              FlareButton(block: true, disabled: true, label: 'Continue'),
            ],
          ),
          dark: dark,
        );
        expect(find.textContaining('*'), findsNothing);
        expect(find.text('选填'), findsOneWidget);
        final account = tester.getSemantics(find.bySemanticsLabel('Account'));
        expect(
          account.getSemanticsData().flagsCollection.isRequired,
          Tristate.isTrue,
        );
        final input = find.byType(FlareInput).first;
        final box = tester.getRect(input);
        expect(box.left, closeTo(24.18, .25));
        expect(box.height, 50);
        expect(tester.getRect(find.byType(FlareButton)).height, 50);
        expect(
          tester.widget<Text>(find.text('Continue')).style?.color,
          colors.authOnDisabled,
        );
        expect(
          tester.getTopLeft(find.text('Welcome')).dy -
              tester.getBottomLeft(find.byType(FlareBrandLogo)).dy,
          58,
        );
        expect(
          _outline(tester, input).top,
          BorderSide(color: colors.authOutline),
        );
        await tester.showKeyboard(find.byType(TextField).first);
        await tester.pump();
        expect(
          _outline(tester, input).top,
          BorderSide(color: colors.borderSelected, width: 2),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'auth is local to the shell, a regular field keeps its default treatment',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FlareFormField(
              label: 'Account',
              required: true,
              child: FlareInput(),
            ),
          ),
        ),
      );
      expect(find.textContaining('*'), findsOneWidget);
      expect(
        _outline(tester, find.byType(FlareInput)).top.color,
        FlareColors.light.borderPrimary,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).style?.fontSize,
        FlareSizes.fontSizeLg,
      );
    },
  );

  testWidgets(
    'desktop split preserves focus and text as story and illustration collapse',
    (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await _mount(
        tester,
        FlareInput(focusNode: node),
        size: const Size(1440, 900),
      );
      final editor = find.byType(TextField);
      final input = find.byType(FlareInput);
      expect(tester.getRect(input).width, 420);
      expect(tester.getRect(input).center.dx, closeTo(1440 * .72, .1));
      expect(
        tester.getSize(find.byType(FlareBrandLogo)),
        const Size.square(44),
      );
      final art = find.descendant(
        of: find.byType(AspectRatio),
        matching: find.byType(CustomPaint),
      );
      expect(tester.getSize(art), const Size(320, 200));
      await tester.enterText(editor, 'example');
      await tester.pump();
      for (final size in const [
        Size(900, 520),
        Size(900, 320),
        Size(390, 844),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(art, findsNothing);
        expect(
          find.text('First\nSecond'),
          size.height == 520 ? findsOneWidget : findsNothing,
        );
        expect(find.text('example'), findsOneWidget);
        expect(node.hasFocus, isTrue);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'IME confirmation does not advance before the composition commits',
    (tester) async {
      final submitted = <String>[];
      await _mount(
        tester,
        FlareInput(
          textInputAction: TextInputAction.next,
          onSubmitted: submitted.add,
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'ni',
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.testTextInput.receiveAction(TextInputAction.next);
      expect(submitted, isEmpty);
      tester.testTextInput.enterText('你');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      expect(submitted, ['你']);
    },
  );

  testWidgets(
    'code action stays reachable at 320 and 200%, spinner respects reduced motion',
    (tester) async {
      var requested = 0;
      await _mount(
        tester,
        Column(
          children: [
            FlareInput(
              suffix: FlareButton(
                label: 'Send verification code',
                variant: FlareButtonVariant.text,
                appearance: FlareButtonAppearance.text,
                onPressed: () => requested++,
              ),
            ),
            const FlareButton(block: true, loading: true, label: 'Continue'),
          ],
        ),
        size: const Size(320, 420),
        textScale: 2,
        registering: true,
        reduceMotion: true,
      );
      final request = find.widgetWithText(
        FlareButton,
        'Send verification code',
      );
      expect(
        tester.getTopLeft(request).dy,
        greaterThan(tester.getBottomLeft(find.byType(TextField)).dy),
      );
      await tester.ensureVisible(request);
      await tester.tap(request);
      await tester.pumpAndSettle();
      expect(requested, 1);
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .value,
        isNotNull,
      );
      expect(find.text('Continue'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'prefilled invite is checked once, scan remains inside the outlined field',
    (tester) async {
      final controller = TextEditingController(text: 'AB34');
      addTearDown(controller.dispose);
      final checks = <String>[];
      var scanned = 0;
      await _mount(
        tester,
        FlareInviteCodeField(
          controller: controller,
          onCheck: checks.add,
          onScan: () => scanned++,
        ),
        registering: true,
      );
      final rect = tester.getRect(find.byType(FlareInput));
      final action = find.byType(FlareIconButton);
      expect(tester.getRect(action).right, lessThanOrEqualTo(rect.right));
      expect(tester.getRect(action).left, greaterThan(rect.center.dx));
      expect(tester.getSize(action).shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(action);
      expect(scanned, 1);
      await tester.showKeyboard(find.byType(TextField));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(scanned, 2);
      await tester.pump(const Duration(milliseconds: 399));
      expect(checks, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(checks, ['AB34']);
      controller.selection = const TextSelection.collapsed(offset: 1);
      await tester.pump(flareInviteCheckDebounce);
      expect(checks, ['AB34']);
      controller.text = 'AB35';
      await tester.pump(const Duration(milliseconds: 100));
      controller.text = 'AB34';
      await tester.pump(flareInviteCheckDebounce);
      expect(checks, ['AB34', 'AB34']);
    },
  );
}
