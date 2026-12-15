import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flare_im_design/flare_im_ui.dart';

import 'glyph_finder.dart';

// DoD 20 —— 发送路径上的输入法证明：组字中按 Enter 绝不能把半个词发出去。
// 这条是真渲染 + 真按键，不是只验纯函数。
void main() {
  testWidgets('phone Escape closes only the active tool and returns focus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [Spacer(), FlareComposer()])),
      ),
    );
    final input = find.byKey(const ValueKey('composer-input'));
    final emoji = strokeGlyph('emoji');
    await tester.tap(input);
    await tester.pump();
    await tester.tap(emoji);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(FlareEmojiStickerPicker), findsNothing);
    expect(Focus.of(tester.element(emoji)).hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets(
    'first IME handoff has no measured keyboard yet and can reverse mid-frame',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Column(children: [Spacer(), FlareComposer()])),
        ),
      );
      final emoji = strokeGlyph('emoji');
      final band = find.byType(FlareComposer);
      final input = find.byKey(const ValueKey('composer-input'));
      final rest = tester.getTopLeft(band).dy;
      const h = FlareSizes.componentEmojiPanelHeight;
      await tester.tap(emoji);
      await tester.pumpAndSettle();
      await tester.tap(input);
      await tester.pump();
      for (final i in [90.0, 180.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: i);
        await tester.pump();
        expect(tester.getTopLeft(band).dy, rest - h);
      }
      await tester.tap(emoji);
      await tester.pump();
      expect(tester.getTopLeft(band).dy, rest - h);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.tap(input);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(band).dy,
        rest,
        reason: 'hardware keyboard leaves no gap',
      );
    },
  );

  testWidgets('a late keyboard inset never stacks with the plus tray', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [Spacer(), FlareComposer()])),
      ),
    );
    final field = find.byKey(const ValueKey('composer-input'));
    await tester.tap(field);
    await tester.pump();
    await tester.tap(strokeGlyph('add'));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(field).dy;
    for (final inset in [90.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump();
      expect(tester.getTopLeft(field).dy, closeTo(top, .01));
    }
  });

  testWidgets('an equal-height IME and picker leave the editor stationary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 419);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(),
          body: const Column(children: [Spacer(), FlareComposer()]),
        ),
      ),
    );
    final field = find.byKey(const ValueKey('composer-input'));
    await tester.tap(field);
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pump();
    final top = tester.getTopLeft(field).dy;
    await tester.tap(strokeGlyph('emoji'));
    await tester.pump();
    Future<void> frame(double i) async {
      tester.view.viewInsets = FakeViewPadding(bottom: i);
      await tester.pump();
      expect(tester.getTopLeft(field).dy, closeTo(top, .01));
      expect(
        tester.getSize(find.byType(FlareComposer)).height,
        closeTo(93 + 270 - i, .01),
      );
    }

    for (final i in [180.0, 90.0, 0.0]) {
      await frame(i);
    }
    await tester.tap(field);
    await tester.pump();
    // The display can draw twice between two system metrics updates.
    for (final i in [0.0, 90.0, 90.0, 180.0, 180.0, 270.0]) {
      await frame(i);
    }
  });

  testWidgets(
    'wide landscape phone constrains emoji and plus and revokes immediately',
    (tester) async {
      tester.view.physicalSize = const Size(780, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget host({bool allow = true}) => MaterialApp(
        home: Scaffold(
          appBar: AppBar(),
          body: Column(
            children: [
              const Spacer(),
              FlareComposer(
                capabilities: FlareComposerCapabilities(
                  availableToolIds: allow ? null : {'image'},
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(host());
      final rest = tester.getTopLeft(find.byType(FlareComposer)).dy;
      await tester.tap(strokeGlyph('emoji'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(strokeGlyph('add'));
      await tester.pump();
      expect(find.byType(FlareEmojiStickerPicker), findsNothing);
      expect(tester.getBottomLeft(find.byType(FlareComposer)).dy, 320);
      await tester.pumpWidget(host(allow: false));
      expect(find.byType(FlareComposerActionPanel), findsNothing);
      expect(tester.getTopLeft(find.byType(FlareComposer)).dy, rest);
    },
  );

  for (final reduced in [false, true]) {
    testWidgets('IME and picker share one slot in both directions ($reduced)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final platform = tester.binding.platformDispatcher;
      platform.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: reduced,
      );
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Spacer(),
                FlareComposer(focusNode: focus),
              ],
            ),
          ),
        ),
      );
      final input = find.byKey(const ValueKey('composer-input'));
      final picker = find.byType(FlareEmojiStickerPicker);
      final band = find.byType(FlareComposer);
      final rest = tester.getTopLeft(band).dy;
      Future<void> inset(double i) async {
        tester.view.viewInsets = FakeViewPadding(bottom: i);
        await tester.pump(const Duration(milliseconds: 16));
      }

      await tester.tap(input);
      await tester.pump();
      for (final i in [90.0, 180.0, 270.0]) {
        await inset(i);
        expect(tester.getTopLeft(band).dy, rest - i);
      }
      await tester.tap(strokeGlyph('emoji'));
      await tester.pump();
      const h = FlareSizes.componentEmojiPanelHeight;
      for (final i in [270.0, 180.0, 90.0, 0.0]) {
        await inset(i);
        final occupied = i + h * (1 - i / 270);
        expect(tester.getTopLeft(band).dy, closeTo(rest - occupied, .01));
        expect(tester.getTopLeft(picker).dy, closeTo(800 - occupied, .01));
        expect(focus.hasFocus, isFalse);
      }
      await tester.tap(input);
      await tester.pump();
      expect(picker, findsNothing);
      expect(tester.getTopLeft(band).dy, rest - h);
      for (final i in [90.0, 180.0, 270.0]) {
        await inset(i);
        expect(
          tester.getTopLeft(band).dy,
          closeTo(rest - i - h * (1 - i / 270), .01),
        );
        expect(focus.hasFocus, isTrue);
      }
      await tester.tap(strokeGlyph('add'));
      await tester.pump();
      expect(tester.getTopLeft(band).dy, rest - 270);
      await inset(180);
      await tester.tap(strokeGlyph('emoji'));
      await tester.pump();
      expect(tester.getTopLeft(band).dy, closeTo(rest - 180 - h / 3, .01));
      await inset(0);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(picker, findsNothing);
      expect(tester.getTopLeft(band).dy, rest);
    });
  }

  testWidgets(
    'tray enters once, hands over, stops for reduce and never replays',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: Column(children: [Spacer(), FlareComposer()])),
        ),
      );
      final emoji = strokeGlyph('emoji');
      final picker = find.byType(FlareEmojiStickerPicker);
      final rest = tester.getCenter(emoji).dy;
      const h = FlareSizes.componentEmojiPanelHeight;
      await tester.tap(emoji);
      await tester.pump();
      expect(tester.getCenter(emoji).dy, rest - h + 22);
      expect(tester.getTopLeft(picker).dy, 800 - h + 22);
      await tester.pump(FlareMotion.normal ~/ 2);
      expect(
        tester.getCenter(emoji).dy,
        inExclusiveRange(rest - h, rest - h + 22),
      );
      await tester.pump(FlareMotion.normal ~/ 2);
      expect(tester.getCenter(emoji).dy, rest - h);
      await tester.tap(strokeGlyph('add'));
      await tester.pump();
      expect(picker, findsNothing);
      final actions = find.byType(FlareComposerActionPanel);
      final top = tester.getTopLeft(actions).dy;
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(tester.getTopLeft(actions).dy, top);
      await tester.tap(strokeGlyph('close'));
      await tester.pump();
      expect(actions, findsNothing);
      expect(tester.getCenter(emoji).dy, rest - 22);
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      await tester.pump();
      expect(tester.getCenter(emoji).dy, rest);
      platform.clearAccessibilityFeaturesTestValue();
      await tester.pumpAndSettle();
      expect(tester.getCenter(emoji).dy, rest);
    },
  );

  testWidgets('touch switches between the keyboard and composer panels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    final draft = TextEditingController();
    final focus = FocusNode();
    addTearDown(tester.view.reset);
    addTearDown(draft.dispose);
    addTearDown(focus.dispose);
    var outsideTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => outsideTaps++,
                  child: const Center(child: Text('Timeline')),
                ),
              ),
              FlareComposer(
                controller: draft,
                focusNode: focus,
                actions: const [
                  FlareComposerAction(id: 'file', label: 'File', icon: 'file'),
                ],
                onSend: (_) => true,
              ),
            ],
          ),
        ),
      ),
    );
    final input = find.byKey(const ValueKey('composer-input'));
    final picker = find.byType(FlareEmojiStickerPicker);
    await tester.tap(input);
    await tester.pump();
    tester.testTextInput.enterText('draft');
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(tester.getBottomLeft(find.byType(FlareComposer)).dy, 530);

    await tester.tap(strokeGlyph('emoji'));
    await tester.pump();
    tester.view.resetViewInsets();
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(picker, findsOneWidget);
    tester.widget<FlareEmojiStickerPicker>(picker).onInsertEmoji!('alien');
    await tester.pump();
    expect(draft.text, 'draft[alien]');
    expect(focus.hasFocus, isFalse);
    expect(picker, findsOneWidget);

    await tester.tap(input);
    await tester.pump();
    expect(picker, findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(strokeGlyph('add'));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(find.byType(FlareComposerActionPanel), findsOneWidget);
    await tester.tap(input);
    await tester.pump();
    expect(find.byType(FlareComposerActionPanel), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('Timeline'));
    await tester.pump();
    expect(outsideTaps, 1);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(draft.text, 'draft[alien]');
  });

  Future<void> pumpComposer(
    WidgetTester tester, {
    required TextEditingController controller,
    required FocusNode focusNode,
    required List<String> sent,
    FlareComposerSubmitMode mode = FlareComposerSubmitMode.enter,
  }) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareComposer(
            controller: controller,
            focusNode: focusNode,
            desktopSubmitMode: mode,
            onSend: (text) {
              sent.add(text);
              return true;
            },
          ),
        ),
      ),
    );
    focusNode.requestFocus();
    await tester.pump();
  }

  testWidgets('Enter 在没有组字时发送', (tester) async {
    final controller = TextEditingController(text: '晚点同步');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    final sent = <String>[];
    await pumpComposer(
      tester,
      controller: controller,
      focusNode: focusNode,
      sent: sent,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, ['晚点同步']);
  });

  testWidgets('组字中按 Enter 不发送，提交后同一个键才发送', (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    final sent = <String>[];
    await pumpComposer(
      tester,
      controller: controller,
      focusNode: focusNode,
      sent: sent,
    );

    // 输入法把「晚点同步」挂在 composing 区间上，还没上屏。
    controller.value = const TextEditingValue(
      text: '晚点同步',
      selection: TextSelection.collapsed(offset: 4),
      composing: TextRange(start: 0, end: 4),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, isEmpty, reason: '这一下 Enter 属于输入法，不是发送');
    expect(controller.text, '晚点同步', reason: '草稿不能被清掉');

    // 输入法提交后 composing 区间清空，同一个 Enter 才是发送。
    controller.value = controller.value.copyWith(composing: TextRange.empty);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, ['晚点同步']);
  });

  testWidgets('组字中的 Ctrl+Enter 同样不发送', (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    final sent = <String>[];
    await pumpComposer(
      tester,
      controller: controller,
      focusNode: focusNode,
      sent: sent,
      mode: FlareComposerSubmitMode.modifierEnter,
    );

    controller.value = const TextEditingValue(
      text: '晚点同步',
      selection: TextSelection.collapsed(offset: 4),
      composing: TextRange(start: 0, end: 4),
    );
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(sent, isEmpty);
  });
}
