import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// P6-3: the emoji grid, the recent row and the sticker hint.
void main() {
  setUpAll(() => FlareEmojiStickerCatalog.instance.ensureLoaded());

  Finder recent(String key) => find.byKey(ValueKey('flare-emoji-recent:$key'));
  Finder cell(String key) => find.byKey(ValueKey('flare-emoji-all:$key'));

  Future<void> cacheFirstSticker(
    WidgetTester tester,
    FlareStickerManifestPack pack,
  ) async {
    final image = FlareEmojiStickerCatalog.instance.stickerImageProvider(
      stickerId: pack.stickerIds.first,
      packageId: pack.id,
      staticPreview: true,
    );
    final preview = ResizeImage.resizeIfNeeded(256, 256, image);
    final key = await tester.runAsync(
      () => preview.obtainKey(ImageConfiguration.empty),
    );
    final frame = await tester.runAsync(() => createTestImage());
    imageCache.putIfAbsent(
      key!,
      () =>
          OneFrameImageStreamCompleter(Future.value(ImageInfo(image: frame!))),
    );
    addTearDown(() => imageCache.evict(key));
  }

  Future<void> pumpPicker(
    WidgetTester tester, {
    double width = 400,
    double height = FlareSizes.componentEmojiPanelHeight,
    List<String> recentEmoji = const [],
    ValueChanged<String>? onInsertEmoji,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareEmojiStickerPicker(
              height: height,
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

  for (final width in [320.0, 400.0, 800.0]) {
    testWidgets('emoji previews open centred in whole rows at width $width', (
      tester,
    ) async {
      final keys = FlareEmojiStickerCatalog.instance.emojiKeys;
      for (final recent in [
        <String>[],
        ['alien'],
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await pumpPicker(tester, width: width, recentEmoji: recent);
        final viewport = tester.getRect(find.byType(CustomScrollView));
        expect(
          viewport.contains(tester.getCenter(cell('saluting_face'))),
          isTrue,
        );
        for (final key in keys) {
          final tile = cell(key);
          if (tile.evaluate().isEmpty) continue;
          final bounds = tester.getRect(tile);
          final preview = tester.getRect(
            find.descendant(of: tile, matching: find.byType(SizedBox)).first,
          );
          expect(preview.center, bounds.center, reason: key);
          expect(preview.intersect(bounds), preview, reason: key);
          if (viewport.overlaps(preview)) {
            expect(preview.intersect(viewport), preview, reason: key);
          }
        }
      }
    });
  }

  testWidgets('a short panel can scroll to and insert the last emoji', (
    tester,
  ) async {
    final last = FlareEmojiStickerCatalog.instance.emojiKeys.last;
    String? inserted;
    await pumpPicker(
      tester,
      height: 190,
      recentEmoji: const ['alien'],
      onInsertEmoji: (key) => inserted = key,
    );
    final viewport = tester.getRect(find.byType(CustomScrollView));
    expect(cell('smiling_face').hitTestable(), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1600));
    await tester.pumpAndSettle();
    final bounds = tester.getRect(cell(last));
    expect(bounds.intersect(viewport), bounds);
    await tester.tap(cell(last));
    expect(inserted, last);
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

  testWidgets('the emoji tab has no search until the set is complete', (
    tester,
  ) async {
    await pumpPicker(tester, recentEmoji: const ['alien']);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(const FlareStrings().searchEmoji), findsNothing);
    expect(recent('alien'), findsOneWidget);
    expect(find.text(const FlareStrings().emojiAll), findsOneWidget);
  });

  testWidgets(
    'an open picker blocks only sticker sends until reconnect',
    (tester) async {
      await cacheFirstSticker(
        tester,
        FlareEmojiStickerCatalog.instance.stickerPacks.first,
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = defaultTargetPlatform == TargetPlatform.macOS
          ? const Size(1024, 800)
          : const Size(390, 800);
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      var sends = 0;
      Widget host(bool blocked) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareComposer(
              sendBlocked: blocked,
              controller: controller,
              onSendSticker: (_, _) => sends++,
            ),
          ),
        ),
      );
      await tester.pumpWidget(host(true));
      await tester.tap(find.byIcon(flareIconMap['emoji']!));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(cell('red_heart'));
      await tester.pump();
      expect(controller.text, '[red_heart]');
      await tester.tap(find.text(const FlareStrings().sticker));
      await tester.pump();
      final tile = find
          .descendant(of: find.byType(GridView), matching: find.byType(InkWell))
          .first;
      const reason = '网络已断开，恢复连接后可发送';
      expect(find.text(reason), findsOneWidget);
      expect(
        tester.getSemantics(tile),
        isSemantics(isEnabled: false, hasTapAction: false, hint: reason),
      );
      await tester.tap(tile);
      expect(sends, 0);
      expect(find.text(const FlareStrings().stickerTapToSend), findsNothing);
      await tester.pumpWidget(host(false));
      await tester.pump();
      expect(find.text(reason), findsNothing);
      await tester.tap(tile);
      expect(sends, 1);
      final beforeDisconnect = tester
          .widget<FlareEmojiStickerPicker>(find.byType(FlareEmojiStickerPicker))
          .onSendSticker!;
      await tester.pumpWidget(host(true));
      beforeDisconnect('pack', 'sticker');
      await tester.pump();
      await tester.tap(tile);
      expect(sends, 1);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'X032 only a decoded sticker can send, including after replacement',
    (tester) async {
      final catalog = FlareEmojiStickerCatalog.instance;
      addTearDown(catalog.clearRegisteredStickerPacks);
      final sent = <String>[];
      Future<Completer<ImageInfo>> register(String url) async {
        final image = NetworkImage(url);
        final key = await ResizeImage.resizeIfNeeded(
          256,
          256,
          image,
        ).obtainKey(ImageConfiguration.empty);
        final frame = Completer<ImageInfo>();
        imageCache.putIfAbsent(
          key,
          () => OneFrameImageStreamCompleter(frame.future),
        );
        addTearDown(() => imageCache.evict(key));
        catalog.registerStickerPacks([
          FlareStickerPackRegistration(
            id: 'test',
            title: 'Test',
            stickers: [
              FlareStickerAssetRegistration(stickerId: 'example', image: image),
            ],
          ),
        ]);
        return frame;
      }

      final firstFrame = await tester.runAsync(() => createTestImage());
      final valid = await register('https://example.test/valid');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareEmojiStickerPicker(
              onSendSticker: (_, id) => sent.add(id),
            ),
          ),
        ),
      );
      await tester.tap(find.text(const FlareStrings().sticker));
      await tester.pump();
      await tester.tap(find.text('Test'));
      await tester.pump();
      final tile = find.bySemanticsLabel('Test 1');
      expect(
        tester.getSemantics(tile),
        isSemantics(isEnabled: false, hasTapAction: false),
      );
      await tester.tap(tile);
      expect(sent, isEmpty);
      valid.complete(ImageInfo(image: firstFrame!));
      await tester.pumpAndSettle();
      await tester.tap(tile);
      expect(sent, ['example']);
      final broken = await register('https://example.test/broken');
      await tester.pump();
      expect(
        tester.getSemantics(tile),
        isSemantics(isEnabled: false, hasTapAction: false),
      );
      broken.completeError(StateError('bad image'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(tile),
        isSemantics(isEnabled: false, hasTapAction: false),
      );
      await tester.tap(tile);
      expect(sent, ['example']);
    },
  );

  testWidgets('disabled sticker tiles explain why and stay browsable', (
    tester,
  ) async {
    const reason = 'Reconnect to send';
    const strings = FlareStrings();
    final pack = FlareEmojiStickerCatalog.instance.stickerPacks.last;
    await cacheFirstSticker(tester, pack);
    final sent = <String>[];
    Widget host(String? blocked) => MaterialApp(
      home: Scaffold(
        body: FlareEmojiStickerPicker(
          stickerDisabledReason: blocked,
          onSendSticker: (_, id) => sent.add(id),
        ),
      ),
    );
    await tester.pumpWidget(host(reason));
    await tester.tap(find.text(strings.sticker));
    await tester.pump();
    await tester.tap(find.text(pack.title));
    await tester.pump();
    final tile = find.bySemanticsLabel('${pack.title} 1');
    expect(
      tester.getSemantics(tile),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
        hint: reason,
      ),
    );
    expect(find.text(strings.stickerTapToSend), findsNothing);
    final gridOpacity = find
        .ancestor(of: find.byType(GridView), matching: find.byType(Opacity))
        .first;
    expect(tester.widget<Opacity>(gridOpacity).opacity, FlareOpacity.disabled);
    await tester.tap(tile);
    expect(sent, isEmpty);

    await tester.pumpWidget(host(null));
    expect(tester.widget<Opacity>(gridOpacity).opacity, 1);
    expect(
      tester.getSemantics(tile),
      isSemantics(
        isEnabled: true,
        hasTapAction: true,
        hint: strings.stickerTapToSend,
      ),
    );
    await tester.tap(tile);
    expect(sent, [pack.stickerIds.first]);
  });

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
