import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

const _strings = FlareStrings();
const _members = [
  FlareMentionCandidate(id: 'a', name: 'Ann'),
  FlareMentionCandidate(id: 'b', name: 'Bob'),
];
final _editor = find.byType(ExtendedTextField);
final _button = strokeGlyph('mention');
final _picker = find.byType(FlareMentionPicker);
final _search = find.byType(FlareSearchBar);

Future<FlareComposerController> _phone(
  WidgetTester tester, {
  List<FlareMentionCandidate> members = _members,
  bool push = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 800);
  addTearDown(tester.view.reset);
  final controller = FlareComposerController();
  addTearDown(controller.dispose);
  final chat = Scaffold(
    appBar: AppBar(),
    body: Column(
      children: [
        const Spacer(),
        FlareComposer(controller: controller, mentionCandidates: members),
      ],
    ),
  );
  await tester.pumpWidget(
    MaterialApp(home: push ? const Scaffold(body: Text('inbox')) : chat),
  );
  if (push) {
    Navigator.of(
      tester.element(find.text('inbox')),
    ).push(MaterialPageRoute<void>(builder: (_) => chat));
  }
  await tester.pumpAndSettle();
  await tester.tap(_editor);
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(() => FlareEmojiStickerCatalog.instance.ensureLoaded());

  testWidgets(
    'a pending typed @ cannot reopen for an equal draft in another chat',
    (tester) async {
      final first = await _phone(tester);
      final next = FlareComposerController();
      addTearDown(next.dispose);
      first.value = next.value = const TextEditingValue(
        text: '@',
        selection: TextSelection.collapsed(offset: 1),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(),
            body: Column(
              children: [
                const Spacer(),
                FlareComposer(
                  controller: next,
                  conversationKey: 'next',
                  mentionCandidates: _members,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
      expect(next.text, '@');
    },
  );

  testWidgets(
    'a short landscape panel yields to the editor, even during a switch',
    (tester) async {
      await _phone(tester);
      tester.view.physicalSize = const Size(560, 320);
      await tester.pump();
      await tester.tap(strokeGlyph('add'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(_button);
      await tester.pump();
      expect(find.byType(FlareComposerActionPanel), findsNothing);
      expect(tester.getBottomLeft(_picker).dy, 320);
      await tester.pump(FlareMotion.fast);
      await tester.tap(_editor);
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
      expect(tester.getBottomLeft(find.byType(FlareComposer)).dy, 320);
    },
  );

  testWidgets(
    'X016 Everyone requires an intact picker token, including beside a namesake',
    (tester) async {
      final controller = await _phone(
        tester,
        members: const [
          FlareMentionCandidate(id: 'person', name: 'Everyone'),
          FlareMentionCandidate(
            id: '__all__',
            name: 'Everyone',
            isEveryone: true,
          ),
        ],
      );
      await tester.tap(_button);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Everyone').last);
      await tester.pumpAndSettle();
      expect(controller.mentionsEveryone, isFalse);
      await tester.tap(_button);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_strings.notifyEveryone));
      await tester.pumpAndSettle();
      expect(controller.mentionsEveryone, isTrue);
      controller.text = 'Hi ${controller.text}';
      controller.text += 'team';
      expect(controller.mentionsEveryone, isTrue);
      controller.text = 'Hi @Everyone @Everybody team';
      expect(controller.mentionsEveryone, isFalse);
      controller.text = 'Hi @Everyone @Everyone team';
      expect(controller.mentionsEveryone, isFalse);
    },
  );

  testWidgets('the @ button replaces emoji in the same phone slot', (
    tester,
  ) async {
    await _phone(tester);
    expect(
      tester.getSemantics(_button),
      isSemantics(isButton: true, hasExpandedState: true, isExpanded: false),
    );
    final emoji = strokeGlyph('emoji');
    await tester.tap(emoji);
    await tester.pumpAndSettle();
    final slot = tester.getRect(find.byType(FlareEmojiStickerPicker));
    final tint = strokeColor(tester, 'emoji');
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(find.byType(FlareEmojiStickerPicker), findsNothing);
    expect(tester.getRect(_picker), slot);
    expect(slot.width, 390);
    expect(slot.height, FlareSizes.componentEmojiPanelHeight);
    expect(slot.top, greaterThan(tester.getBottomLeft(_button).dy));
    expect(strokeColor(tester, 'mention'), tint);
    expect(tester.getSemantics(_button), isSemantics(isExpanded: true));
    expect(
      tester.getSemantics(find.text(_strings.composerMention)),
      isSemantics(isHeader: true),
    );
    expect(find.bySemanticsLabel(_strings.collapse), findsOneWidget);
    expect(find.text(_strings.searchMembers), findsOneWidget);
    expect(find.text(_strings.notifyEveryone), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(_editor);
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(
      tester.getSemantics(_button),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets(
    'typing @ hides the keyboard, search and pick restore the caret',
    (tester) async {
      final controller = await _phone(tester);
      final focus = tester.widget<ExtendedTextField>(_editor).focusNode!;
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      tester.testTextInput.enterText('hi ');
      await tester.pump();
      tester.testTextInput.enterText('hi @');
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(controller.text, 'hi @');
      expect(
        tester.getSize(_picker),
        const Size(390, FlareSizes.componentEmojiPanelHeight),
      );
      await tester.enterText(
        find.descendant(of: _search, matching: find.byType(TextField)),
        'zz',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(find.text(_strings.noMatchingMembers), findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('an');
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsNothing);
      await tester.tap(find.text('Ann'));
      await tester.pumpAndSettle();
      expect(_picker, findsNothing);
      expect(controller.text, 'hi @Ann ');
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );
      expect(focus.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  testWidgets('close and editor focus dismiss without consuming @', (
    tester,
  ) async {
    final controller = await _phone(tester);
    tester.testTextInput.enterText('@');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(_strings.collapse));
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(controller.text, '@');
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(_picker, findsOneWidget);
    tester.widget<ExtendedTextField>(_editor).focusNode!.requestFocus();
    await tester.pumpAndSettle();
    expect(_picker, findsNothing);
    expect(controller.text, '@');
  });

  testWidgets(
    'authorized everyone leads a scrolling list with 40 point avatars',
    (tester) async {
      final controller = await _phone(
        tester,
        members: [
          ..._members,
          const FlareMentionCandidate(
            id: '__all__',
            name: 'Everyone',
            isEveryone: true,
          ),
          for (var i = 1; i <= 20; i++)
            FlareMentionCandidate(id: 'm$i', name: 'Member $i'),
        ],
      );
      await tester.tap(_button);
      await tester.pumpAndSettle();
      expect(find.text(_strings.notifyEveryone), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Everyone')).dy,
        lessThan(tester.getTopLeft(find.text('Ann')).dy),
      );
      expect(
        tester.getSize(find.byType(FlareAvatar).first),
        const Size.square(40),
      );
      expect(
        tester.getTopLeft(find.text('Bob')).dy -
            tester.getTopLeft(find.text('Ann')).dy,
        greaterThanOrEqualTo(44),
      );
      final list = find.descendant(
        of: _picker,
        matching: find.byType(ListView),
      );
      await tester.dragUntilVisible(
        find.text('Member 20'),
        list,
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(find.text('Member 20').hitTestable(), findsOneWidget);
      expect(find.text(_strings.composerMention).hitTestable(), findsOneWidget);
      await tester.tap(find.text('Member 20'));
      await tester.pumpAndSettle();
      expect(controller.text, '@Member 20 ');
    },
  );

  testWidgets(
    'a multiline draft on a short phone leaves one shared panel height',
    (tester) async {
      final controller = await _phone(tester);
      tester.view.physicalSize = const Size(320, 568);
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      controller.text = 'one\ntwo\nthree\nfour\nfive\nsix';
      await tester.pumpAndSettle();
      await tester.tap(_button);
      await tester.pump();
      final dock = tester.getRect(_picker);
      expect(dock.bottom, 568);
      expect(dock.height, lessThan(FlareSizes.componentEmojiPanelHeight));
      expect(find.text('Ann').hitTestable(), findsOneWidget);
      await tester.tap(strokeGlyph('emoji'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(FlareEmojiStickerPicker)), dock);
      await tester.tap(_button);
      await tester.pumpAndSettle();
      await tester.tap(_search);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(find.text('Ann').hitTestable(), findsOneWidget);
      expect(controller.text, endsWith('six'));
    },
  );

  testWidgets(
    'at tablet width the native picker keeps its original search and focus',
    (tester) async {
      await _phone(tester);
      tester.view.physicalSize = const Size(
        FlareSizes.navigationRailMinWidth,
        800,
      );
      await tester.pumpAndSettle();
      await tester.tap(_editor);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('@');
      await tester.pumpAndSettle();
      expect(_picker, findsOneWidget);
      expect(find.text(_strings.searchMembers), findsOneWidget);
      expect(_search, findsNothing);
      expect(
        tester.getTopLeft(_picker).dy,
        greaterThan(tester.getBottomLeft(_editor).dy),
      );
      expect(tester.testTextInput.isVisible, isTrue);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'back closes the phone picker before the chat',
      (tester) async {
        final controller = await _phone(tester, push: true);
        tester.testTextInput.enterText('@');
        await tester.pumpAndSettle();
        expect(_picker, findsOneWidget);
        Future<void> back([double y = 200]) async {
          if (platform == TargetPlatform.iOS) {
            await tester.flingFrom(Offset(16, y), const Offset(320, 0), 1000);
          } else {
            await tester.binding.handlePopRoute();
          }
          await tester.pumpAndSettle();
        }

        await back();
        expect(_picker, findsNothing);
        expect(_editor, findsOneWidget);
        expect(controller.text, '@');
        if (platform == TargetPlatform.iOS) {
          await tester.tap(_button);
          await tester.pumpAndSettle();
          await back(tester.getCenter(find.text('Ann')).dy);
          expect(_picker, findsNothing);
          expect(_editor, findsOneWidget);
        }
        await back();
        expect(find.text('inbox'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}
