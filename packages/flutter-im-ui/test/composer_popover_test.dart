import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

/// P6-4 (desktop popovers at their keys) and P6-5 (the "+" grid by keyboard).
void main() {
  setUpAll(() => FlareEmojiStickerCatalog.instance.ensureLoaded());

  final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);
  const kTransition = Duration(milliseconds: 300);

  Future<void> settle(WidgetTester tester) async {
    // A popover closed after a frame starts its exit on the next one.
    for (final step in [Duration.zero, kTransition, kTransition]) {
      await tester.pump(step);
    }
  }

  FocusNode focusOf(WidgetTester tester, String icon) =>
      Focus.of(tester.element(strokeGlyph(icon)));

  Widget chat({
    required TextEditingController controller,
    required ScrollController scroll,
    GlobalKey<FlareComposerState>? composer,
    List<FlareComposerAction> actions = FlareComposerActionPanel.defaultActions,
    bool loading = false,
    void Function(FlareComposerAction action)? onAction,
  }) => MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: 100,
              itemBuilder: (_, i) => SizedBox(height: 40, child: Text('m$i')),
            ),
          ),
          FlareComposer(
            key: composer,
            controller: controller,
            actions: actions,
            actionPanelLoading: loading,
            onAction: onAction,
            onSend: (_) => true,
          ),
        ],
      ),
    ),
  );

  testWidgets(
    'a retained emoji callback cannot write into the next controller',
    (tester) async {
      final first = TextEditingController();
      final second = TextEditingController(text: 'other');
      final scroll = ScrollController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(chat(controller: first, scroll: scroll));
      await tester.tap(strokeGlyph('emoji'));
      await tester.pumpAndSettle();
      final insert = tester
          .widget<FlareEmojiStickerPicker>(find.byType(FlareEmojiStickerPicker))
          .onInsertEmoji!;
      await tester.pumpWidget(chat(controller: second, scroll: scroll));
      insert('alien');
      await tester.pumpAndSettle();
      expect(second.text, 'other');
      expect(find.byType(FlareEmojiStickerPicker), findsNothing);
    },
    variant: desktop,
  );

  testWidgets(
    'the emoji popover opens upwards above the composer at its key, 400 '
    'wide, over the timeline; a tap outside closes it and focus goes back to '
    'the key',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 800);
      addTearDown(tester.view.reset);
      final controller = TextEditingController(text: 'draft');
      final scroll = ScrollController(initialScrollOffset: 600);
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(chat(controller: controller, scroll: scroll));
      final composerRect = tester.getRect(find.byType(FlareComposer));
      final key = strokeGlyph('emoji');
      final keyRect = tester.getRect(
        find.ancestor(of: key, matching: find.byType(IconButton)),
      );

      await tester.tap(key);
      await settle(tester);
      final panel = find.byType(FlareEmojiStickerPicker);
      expect(panel, findsOneWidget);
      final popover = tester.getRect(
        find.ancestor(of: panel, matching: find.byType(SizedBox)).last,
      );
      expect(popover.width, FlareSizes.componentEmojiPanelWidth);
      expect(
        tester.getSize(panel).height,
        FlareSizes.componentEmojiPanelHeight,
      );
      // 6 above the bar, not over it (P1).
      expect(composerRect.top - popover.bottom, closeTo(6, 0.01));
      expect(popover.right, closeTo(keyRect.right, 0.01));
      // Nothing is inserted above the composer: it and the list stay put.
      expect(tester.getRect(find.byType(FlareComposer)), composerRect);
      expect(scroll.offset, 600);

      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      expect(panel, findsNothing);
      expect(focusOf(tester, 'emoji').hasFocus, isTrue);
      expect(scroll.offset, 600);
      expect(controller.text, 'draft');
    },
    variant: desktop,
  );

  testWidgets('a narrow window shrinks both popovers to the room it has', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final controller = TextEditingController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(chat(controller: controller, scroll: scroll));
    for (final (icon, type) in [
      ('emoji', FlareEmojiStickerPicker),
      ('add', FlareComposerActionPanel),
    ]) {
      await tester.tap(strokeGlyph(icon));
      await settle(tester);
      final rect = tester.getRect(find.byType(type));
      expect(rect.width, lessThan(FlareSizes.componentEmojiPanelWidth));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byType(type), findsNothing);
      expect(focusOf(tester, icon).hasFocus, isTrue);
    }
  }, variant: desktop);

  testWidgets(
    'the "+" popover is 400 wide; arrows move between tiles, Enter runs one, '
    'Escape goes back to the key',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 800);
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      final scroll = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      final ran = <String>[];
      await tester.pumpWidget(
        chat(
          controller: controller,
          scroll: scroll,
          onAction: (a) => ran.add(a.id),
        ),
      );
      final plus = strokeGlyph('add');
      final plusTop = tester.getTopLeft(plus).dy;
      await tester.tap(plus);
      await settle(tester);
      final panel = find.byType(FlareComposerActionPanel);
      expect(
        tester.getSize(panel).width,
        FlareSizes.componentComposerPanelWidth,
      );
      expect(tester.getBottomLeft(panel).dy, lessThanOrEqualTo(plusTop));
      // It ends 10 in from the composer's end, 6 above it (P1).
      final composerRect = tester.getRect(find.byType(FlareComposer));
      final surface = find
          .ancestor(of: panel, matching: find.byType(SizedBox))
          .last;
      expect(
        tester.getRect(surface).right,
        closeTo(composerRect.right - 10, 0.01),
      );
      expect(
        composerRect.top - tester.getRect(surface).bottom,
        closeTo(6, 0.01),
      );

      // image camera video file / voice location card: right, down, left.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      // The focused tile is ringed once a key was pressed.
      final rings = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: panel, matching: find.byType(DecoratedBox)),
          )
          .where(
            (d) =>
                d.position == DecorationPosition.foreground &&
                (d.decoration as BoxDecoration).border != null,
          );
      expect(rings, hasLength(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(ran, ['voice']);
      expect(panel, findsNothing);

      await tester.tap(strokeGlyph('add'));
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(panel, findsNothing);
      expect(ran, ['voice']);
      expect(focusOf(tester, 'add').hasFocus, isTrue);
      // Enter on the focused key opens it again with the first tile ready.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(panel, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      expect(ran, ['voice', 'image']);
    },
    variant: desktop,
  );

  testWidgets(
    'an open "+" popover follows the host (plugin items arriving) and closes '
    'with dismissPanel',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 800);
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      final scroll = ScrollController();
      final composer = GlobalKey<FlareComposerState>();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      const base = [FlareComposerAction(id: 'file', icon: 'file')];
      await tester.pumpWidget(
        chat(
          controller: controller,
          scroll: scroll,
          composer: composer,
          actions: base,
          loading: true,
        ),
      );
      await tester.tap(strokeGlyph('add'));
      await settle(tester);
      expect(find.byKey(FlareComposerActionPanel.skeletonKey), findsWidgets);
      await tester.pumpWidget(
        chat(
          controller: controller,
          scroll: scroll,
          composer: composer,
          actions: const [
            ...base,
            FlareComposerAction(id: 'poll', label: 'Poll', icon: 'vote'),
          ],
        ),
      );
      await settle(tester);
      expect(find.byKey(FlareComposerActionPanel.skeletonKey), findsNothing);
      expect(find.text('Poll'), findsOneWidget);

      composer.currentState!.dismissPanel();
      await settle(tester);
      expect(find.byType(FlareComposerActionPanel), findsNothing);
      expect(find.byType(ExtendedTextField), findsOneWidget);
    },
    variant: desktop,
  );

  testWidgets('a popover left open closes with its composer', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 800);
    addTearDown(tester.view.reset);
    final controller = TextEditingController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(chat(controller: controller, scroll: scroll));
    await tester.tap(strokeGlyph('emoji'));
    await settle(tester);
    expect(find.byType(FlareEmojiStickerPicker), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await settle(tester);
    expect(find.byType(FlareEmojiStickerPicker), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets(
    "the open panel's key fills soft behind a mute glyph, r6 (D3)",
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1024, 800);
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      final scroll = ScrollController();
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(chat(controller: controller, scroll: scroll));
      final colors = FlareColors.light;
      ButtonStyle styleOf(String icon) => tester
          .widget<IconButton>(
            find.ancestor(
              of: strokeGlyph(icon),
              matching: find.byType(IconButton),
            ),
          )
          .style!;
      Color? fill(String icon) =>
          styleOf(icon).backgroundColor!.resolve(const {});
      Color? glyph(String icon) => strokeColor(tester, icon);

      expect(fill('emoji'), Colors.transparent);
      await tester.tap(strokeGlyph('emoji'));
      await settle(tester);
      expect(fill('emoji'), colors.bgHover);
      expect(glyph('emoji'), colors.textSecondary);
      expect(
        styleOf('emoji').shape!.resolve(const {}),
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FlareSizes.radiusSm),
        ),
      );
      expect(fill('add'), Colors.transparent);

      // A tap outside the open popover only closes it.
      await tester.tap(strokeGlyph('emoji'), warnIfMissed: false);
      await settle(tester);
      expect(fill('emoji'), Colors.transparent);
      await tester.tap(strokeGlyph('add'));
      await settle(tester);
      expect(fill('close'), colors.bgHover, reason: '× of the open + panel');
      expect(fill('emoji'), Colors.transparent);
    },
    variant: desktop,
  );
}
