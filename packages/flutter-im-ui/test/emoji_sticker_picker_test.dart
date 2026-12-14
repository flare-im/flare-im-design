import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// P6-3: search, the recent row and the sticker hint.
void main() {
  setUpAll(() => FlareEmojiStickerCatalog.instance.ensureLoaded());

  Finder recent(String key) => find.byKey(ValueKey('flare-emoji-recent:$key'));
  Finder cell(String key) => find.byKey(ValueKey('flare-emoji-all:$key'));

  Future<void> pumpPicker(
    WidgetTester tester, {
    List<String> recentEmoji = const [],
    ValueChanged<String>? onInsertEmoji,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareEmojiStickerPicker(
              recentEmoji: recentEmoji,
              onInsertEmoji: onInsertEmoji,
              onSendSticker: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the recent row shows the keys the resources still have', (
    tester,
  ) async {
    await pumpPicker(
      tester,
      recentEmoji: const ['blue_heart', 'retired_key', 'alien'],
    );
    expect(find.text(const FlareStrings().emojiRecent), findsOneWidget);
    expect(recent('blue_heart'), findsOneWidget);
    expect(recent('alien'), findsOneWidget);
    expect(recent('retired_key'), findsNothing);
    expect(
      tester.getTopLeft(recent('blue_heart')).dx,
      lessThan(tester.getTopLeft(recent('alien')).dx),
    );
    expect(
      tester.getSize(find.byType(FlareEmojiStickerPicker)).height,
      FlareSizes.componentEmojiPanelHeight,
    );
  });

  testWidgets('the grid opens on the catalog order from 微笑, 8 across (E5, '
      'E6)', (tester) async {
    await pumpPicker(tester);
    expect(find.text(const FlareStrings().emojiAll), findsOneWidget);
    final first = tester.getRect(cell('smiling_face'));
    expect(first.size, const Size(372 / 8, 44));
    expect(
      tester.getTopLeft(cell('face_with_tears_of_joy')).dx,
      greaterThan(first.left),
    );
    // The ninth key starts the second row.
    expect(tester.getTopLeft(cell('partying_face')).dy, greaterThan(first.top));
  });

  testWidgets('the close key collapses the panel', (tester) async {
    var closed = 0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FlareEmojiStickerPicker(onClose: () => closed++)),
      ),
    );
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(const FlareStrings().collapse));
    expect(closed, 1);
  });

  testWidgets('no recent emoji, no recent row', (tester) async {
    await pumpPicker(tester);
    expect(find.text(const FlareStrings().emojiRecent), findsNothing);
    expect(cell('alien'), findsOneWidget);
  });

  testWidgets(
    'search by English key or Chinese name hides the recent row; no match '
    'says so and clearing brings everything back',
    (tester) async {
      await pumpPicker(tester, recentEmoji: const ['alien']);
      final search = find.byType(TextField);
      expect(
        find.text(const FlareStrings().searchEmoji),
        findsOneWidget,
        reason: 'the search field leads the emoji tab',
      );

      await tester.enterText(search, 'BROKEN');
      await tester.pump();
      expect(cell('broken_heart'), findsOneWidget);
      expect(cell('alien'), findsNothing);
      expect(recent('alien'), findsNothing);

      await tester.enterText(search, '外星');
      await tester.pump();
      expect(cell('alien'), findsOneWidget);
      expect(cell('broken_heart'), findsNothing);

      await tester.enterText(search, 'zzzz');
      await tester.pump();
      expect(find.text(const FlareStrings().noMatchingEmoji), findsOneWidget);

      await tester.enterText(search, '');
      await tester.pump();
      expect(recent('alien'), findsOneWidget);
      expect(cell('alien'), findsOneWidget);
    },
  );

  testWidgets('every sticker tab says a tap sends', (tester) async {
    await pumpPicker(tester);
    await tester.tap(find.text(const FlareStrings().sticker));
    await tester.pump();
    for (final pack in FlareEmojiStickerCatalog.instance.stickerPacks) {
      await tester.tap(find.text(pack.title));
      await tester.pump();
      expect(find.text(const FlareStrings().stickerTapToSend), findsOneWidget);
    }
  });

  testWidgets(
    'the composer records each insert for the host but the open row stays; '
    'the next opening reads the new list',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 800);
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      var stored = const ['alien'];
      final reports = <List<String>>[];
      Widget host() => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareComposer(
              controller: controller,
              recentEmoji: stored,
              onRecentEmojiChange: (next) {
                reports.add(next);
                stored = next;
              },
            ),
          ),
        ),
      );
      await tester.pumpWidget(host());
      await tester.tap(find.byIcon(flareIconMap['emoji']!));
      await tester.pump();
      expect(
        tester.getSize(find.byType(FlareEmojiStickerPicker)).height,
        FlareSizes.componentEmojiPanelHeight,
      );
      // Two of the familiar faces the grid opens on (E6).
      await tester.tap(cell('red_heart'));
      await tester.pumpWidget(host());
      await tester.tap(cell('winking_face'));
      await tester.pumpWidget(host());
      expect(controller.text, '[red_heart][winking_face]');
      expect(reports, [
        ['red_heart', 'alien'],
        ['winking_face', 'red_heart', 'alien'],
      ]);
      // Still the row the panel opened with.
      expect(recent('red_heart'), findsNothing);
      expect(recent('alien'), findsOneWidget);

      await tester.tap(find.byIcon(flareIconMap['emoji']!));
      await tester.pump();
      expect(find.byType(FlareEmojiStickerPicker), findsNothing);
      await tester.tap(find.byIcon(flareIconMap['emoji']!));
      await tester.pump();
      expect(
        tester.getTopLeft(recent('winking_face')).dx,
        lessThan(tester.getTopLeft(recent('red_heart')).dx),
      );
      expect(
        tester.getTopLeft(recent('red_heart')).dx,
        lessThan(tester.getTopLeft(recent('alien')).dx),
      );
    },
  );
}
