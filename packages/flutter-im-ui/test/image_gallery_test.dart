import 'dart:convert';
import 'dart:io';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The shared gallery table (`spec/image-gallery-vectors.json`) and the paging
/// preview a timeline opens.
void main() {
  final table =
      jsonDecode(
            File('../../spec/image-gallery-vectors.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  final cases = (table['cases'] as List).cast<Map<String, dynamic>>();

  FlareMessageData message(Map<String, dynamic> raw) {
    final refs = (raw['images'] as List? ?? const []).cast<String>();
    final content = switch (raw['kind']) {
      'image' => FlareImageContent(url: refs.first),
      'imageGroup' => FlareImageGroupContent(
        images: [for (final ref in refs) FlareImageContent(url: ref)],
      ),
      'sticker' => const FlareStickerContent(url: 'https://cdn.example/s.webp'),
      'video' => const FlareVideoContent(url: 'https://cdn.example/v.mp4'),
      _ => const FlareTextContent('明天见'),
    };
    return FlareMessageData(
      id: raw['id'] as String,
      senderId: 'u',
      senderName: 'U',
      content: content,
      lifecycle: raw['recalled'] == true
          ? const FlareMessageLifecycle(
              mutation: FlareMessageMutationState.recalled,
            )
          : null,
    );
  }

  group('a conversation\'s image gallery', () {
    test('the shared table is whole', () {
      expect(cases.length, greaterThanOrEqualTo(4));
    });
    for (final c in cases) {
      test(c['id'], () {
        final messages = [
          for (final raw
              in (c['messages'] as List).cast<Map<String, dynamic>>())
            message(raw),
        ];
        final items = flareImageGalleryItems(messages);
        expect([
          for (final item in items) '${item.messageId}#${item.index}',
        ], c['items']);
        for (final open in (c['opens'] as List).cast<Map<String, dynamic>>()) {
          expect(
            flareImageGalleryStart(
              items,
              open['message'] as String,
              open['index'] as int,
            ),
            open['start'],
            reason: '${open['message']}#${open['index']}',
          );
        }
      });
    }
  });

  group('gallery preview', () {
    final viewer = find.byType(InteractiveViewer);
    int pages = 0;
    int closed = 0;
    Future<void> gestureHost(WidgetTester tester) async {
      pages = closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: FlareImagePreview(
            show: true,
            imageSrc: 'one',
            galleryCount: 3,
            galleryIndex: 1,
            onNext: () => pages++,
            onPrevious: () => pages--,
            onClose: () => closed++,
            imageBuilder: (_, _) => const SizedBox.expand(),
          ),
        ),
      );
    }

    testWidgets(
      'horizontal lock follows the finger, cancellation never pages or closes',
      (tester) async {
        await gestureHost(tester);
        final start = tester.getCenter(viewer);
        final pointer = await tester.startGesture(start);
        await pointer.moveBy(const Offset(-40, 0));
        await pointer.moveBy(const Offset(-90, 8));
        await tester.pump();
        expect(tester.getCenter(viewer).dx, lessThan(start.dx - 60));
        expect(tester.getCenter(viewer).dy, start.dy);
        await pointer.moveBy(const Offset(-5, 140));
        await tester.pump();
        expect(tester.getCenter(viewer).dy, start.dy);
        await pointer.cancel();
        await tester.pumpAndSettle();
        expect([pages, closed], [0, 0]);
        expect(tester.getCenter(viewer), start);
      },
    );

    testWidgets(
      'a second finger owns the pinch, even after crossing the close threshold',
      (tester) async {
        await gestureHost(tester);
        final start = tester.getCenter(viewer);
        final one = await tester.startGesture(start);
        await one.moveBy(const Offset(0, 40));
        await one.moveBy(const Offset(0, 100));
        await tester.pump();
        expect(tester.getCenter(viewer).dy, greaterThan(start.dy));
        final two = await tester.startGesture(start + const Offset(60, 140));
        await two.moveBy(const Offset(80, 0));
        await tester.pump();
        await two.up();
        await one.up();
        await tester.pumpAndSettle();
        expect([pages, closed], [0, 0]);
        expect(tester.getCenter(viewer), start);
      },
    );

    testWidgets(
      'a new pointer takes over a returning pull at its displayed offset',
      (tester) async {
        await gestureHost(tester);
        final start = tester.getCenter(viewer);
        final pointer = await tester.startGesture(start);
        await pointer.moveBy(const Offset(0, 30));
        await pointer.moveBy(const Offset(0, 45));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        await pointer.up();
        await tester.pump();
        await tester.pump(FlareMotion.fast ~/ 4);
        final partial = tester.getCenter(viewer);
        expect(partial.dy, inExclusiveRange(start.dy, start.dy + 72));
        final grab = await tester.startGesture(partial);
        await tester.pump(FlareMotion.fast);
        expect(tester.getCenter(viewer), partial);
        await grab.cancel();
        await tester.pumpAndSettle();
        expect(tester.getCenter(viewer), start);
        expect([pages, closed], [0, 0]);
      },
    );

    final images = [
      for (var i = 0; i < 3; i++)
        FlareImageContent(url: 'https://cdn.example/$i.jpg'),
    ];

    testWidgets(
      'pages with its side keys and says where it is on desktop',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => FlareImagePreview.presentGallery(
                  context,
                  images: images,
                  initialIndex: 1,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(find.text('2 / 3'), findsOneWidget);
        // The position at the top, and the marked thumbnail in the strip.
        expect(find.bySemanticsLabel('第 2 张，共 3 张'), findsNWidgets(2));
        await tester.tap(find.bySemanticsLabel('下一张'));
        await tester.pump();
        expect(find.text('3 / 3'), findsOneWidget);
        // At the last image the next key does nothing.
        await tester.tap(find.bySemanticsLabel('下一张'));
        await tester.pump();
        expect(find.text('3 / 3'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('上一张'));
        await tester.tap(find.bySemanticsLabel('上一张'));
        await tester.pump();
        expect(find.text('1 / 3'), findsOneWidget);
      },
    );

    Future<void> open(WidgetTester tester, {int initialIndex = 0}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => FlareImagePreview.presentGallery(
                context,
                images: images,
                initialIndex: initialIndex,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'only the unavailable gallery arrow is dimmed on desktop',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        double opacity(String label) {
          final button = find.ancestor(
            of: find.bySemanticsLabel(label),
            matching: find.byType(FlareIconButton),
          );
          final fade = find.descendant(
            of: button,
            matching: find.byType(Opacity),
          );
          return tester.widget<Opacity>(fade).opacity;
        }

        await open(tester);
        expect(opacity('上一张'), lessThan(1));
        expect(opacity('下一张'), 1);
        await tester.tap(find.bySemanticsLabel('下一张'));
        await tester.pumpAndSettle();
        expect(opacity('上一张'), 1);
        expect(opacity('下一张'), 1);
        await tester.tap(find.bySemanticsLabel('下一张'));
        await tester.pumpAndSettle();
        expect(opacity('上一张'), 1);
        expect(opacity('下一张'), lessThan(1));
      },
    );

    testWidgets('← and → page like the side keys, stopping at the ends; Esc '
        'closes', (tester) async {
      await open(tester, initialIndex: 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
      }
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsNothing);
    });

    testWidgets(
      'the strip marks the image on screen on desktop; a thumbnail opens its '
      'image',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        await open(tester);
        final handle = tester.ensureSemantics();
        final third = find.bySemanticsLabel('第 3 张，共 3 张');
        expect(
          tester.getSemantics(third),
          matchesSemantics(
            label: '第 3 张，共 3 张',
            isButton: true,
            hasSelectedState: true,
            isSelected: false,
            hasTapAction: true,
          ),
        );
        await tester.tap(third.last);
        await tester.pumpAndSettle();
        expect(find.text('3 / 3'), findsOneWidget);
        // The page and the strip agree, and keys still reach the new page.
        expect(
          tester.getSemantics(third.last),
          matchesSemantics(
            label: '第 3 张，共 3 张',
            isButton: true,
            hasSelectedState: true,
            isSelected: true,
            hasTapAction: true,
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.text('2 / 3'), findsOneWidget);
        handle.dispose();
      },
    );

    testWidgets(
      'a timeline gallery names who sent the picture and when on desktop',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        final messages = [
          FlareMessageData(
            id: 'm1',
            senderId: 'u',
            senderName: '安娜',
            timeLabel: '09:41',
            content: FlareImageGroupContent(images: [images[0], images[1]]),
          ),
          FlareMessageData(
            id: 'm2',
            senderId: 'v',
            senderName: '本',
            timeLabel: '10:05',
            content: FlareImageGroupContent(images: [images[2], images[0]]),
          ),
        ];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlareMessageList(messages: messages, currentUserId: 'me'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel(RegExp('第 2 张图片')).first);
        await tester.pumpAndSettle();
        Finder top(String text) => find.descendant(
          of: find.byType(FlareImagePreview),
          matching: find.text(text),
        );
        Future<void> press(LogicalKeyboardKey key) async {
          for (var i = 0; i < 3; i++) {
            await tester.sendKeyEvent(key);
            await tester.pumpAndSettle();
          }
        }

        await press(LogicalKeyboardKey.arrowRight);
        expect(find.text('4 / 4'), findsOneWidget);
        expect(top('本'), findsOneWidget);
        expect(top('10:05'), findsOneWidget);
        await press(LogicalKeyboardKey.arrowLeft);
        expect(find.text('1 / 4'), findsOneWidget);
        expect(top('安娜'), findsOneWidget);
        expect(top('09:41'), findsOneWidget);
      },
    );

    testWidgets('a sideways swipe pages', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  FlareImagePreview.presentGallery(context, images: images),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.fling(
        find.byType(InteractiveViewer),
        const Offset(-300, 0),
        1500,
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('a single image shows no paging chrome', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: FlareImagePreview(
            show: true,
            imageSrc: 'https://cdn.example/a.jpg',
          ),
        ),
      );
      expect(find.bySemanticsLabel('下一张'), findsNothing);
      expect(find.textContaining(' / '), findsNothing);
    });

    testWidgets('a picture outside a timeline offers the download its body '
        'was given, and none without one', (tester) async {
      final downloads = <String>[];
      final picture = FlareImageContent(
        url: 'https://cdn.example/solo.jpg',
        alt: '海边',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FlareMessageContentView(
                  content: picture,
                  onMediaDownload: (content) =>
                      downloads.add((content as FlareImageContent).url),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('海边'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('下载'));
      await tester.pump();
      expect(downloads, ['https://cdn.example/solo.jpg']);

      // A new app, not the same one rebuilt: the first preview's route must not survive.
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Scaffold(
            body: Column(children: [FlareMessageContentView(content: picture)]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('海边'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('下载'), findsNothing);
    });

    testWidgets('the timeline gallery saves the picture on screen with the '
        'message it belongs to', (tester) async {
      final downloads = <String>[];
      final messages = [
        FlareMessageData(
          id: 'm1',
          senderId: 'u',
          senderName: 'U',
          content: images[0],
        ),
        FlareMessageData(
          id: 'm2',
          senderId: 'u',
          senderName: 'U',
          content: FlareImageGroupContent(images: [images[1], images[2]]),
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(
              messages: messages,
              currentUserId: 'me',
              availableIntents: {FlareMessageIntentAction.mediaDownload},
              onIntent: (intent) {
                switch (intent) {
                  case FlareMessageMediaIntent(
                    action: FlareMessageIntentAction.mediaDownload,
                  ):
                    {
                      final message = intent.message;
                      final content = intent.content;
                      downloads.add(
                        '${message.id}:${(content as FlareImageContent).url}',
                      );
                    }
                  default:
                    break;
                }
                return null;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('第 2 张图片')));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('下载'));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('下载'));
      await tester.pump();
      expect(downloads, [
        'm2:https://cdn.example/2.jpg',
        'm1:https://cdn.example/0.jpg',
      ]);
    });

    testWidgets('an image in a timeline opens the timeline\'s gallery at it', (
      tester,
    ) async {
      final messages = [
        FlareMessageData(
          id: 'm1',
          senderId: 'u',
          senderName: 'U',
          content: images[0],
        ),
        FlareMessageData(
          id: 'm2',
          senderId: 'u',
          senderName: 'U',
          content: FlareImageGroupContent(images: [images[1], images[2]]),
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(messages: messages, currentUserId: 'me'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('第 2 张图片')));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
    });
  });

  testWidgets(
    'the close key closes a gallery, the paging keys do not cover it on desktop',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      var closed = 0;
      var previous = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: FlareImagePreview(
            show: true,
            imageSrc: 'https://cdn.example/a.png',
            galleryIndex: 1,
            galleryCount: 3,
            onClose: () => closed++,
            onPrevious: () => previous++,
            onNext: () {},
            imageBuilder: (_, __) => const SizedBox(width: 100, height: 100),
          ),
        ),
      );
      await tester.tapAt(
        tester.getCenter(find.bySemanticsLabel(RegExp('关闭|Close')).first),
      );
      await tester.pump();
      expect(closed, 1);
      expect(previous, 0);
      // The paging key stays a key-sized target, centred on its side.
      final key = tester.getSize(
        find.ancestor(
          of: find.bySemanticsLabel(RegExp('上一张|Previous')).first,
          matching: find.byType(FlareIconButton),
        ),
      );
      expect(key.height, lessThan(100));
    },
  );

  testWidgets(
    'phone preview uses fullscreen canvas, bottom-right close, scrollable long image, '
    '1:1 small image, wide image centering, landscape safe areas and protected mode',
    (tester) async {
      final handle = tester.ensureSemantics();
      for (final scenario in [
        (
          name: 'portrait-screenfit',
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          imageSize: const Size(1170, 2532),
          expectedWidth: 390.0,
          expectedHeight: 844.0,
          isLong: false,
          protected: false,
        ),
        (
          name: 'portrait-long',
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          imageSize: const Size(900, 2800),
          expectedWidth: 390.0,
          expectedHeight: 390.0 * 2800 / 900,
          isLong: true,
          protected: false,
        ),
        (
          name: 'portrait-small',
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          imageSize: const Size(240, 180),
          expectedWidth: 240.0,
          expectedHeight: 180.0,
          isLong: false,
          protected: false,
        ),
        (
          name: 'portrait-wide',
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          imageSize: const Size(1600, 600),
          expectedWidth: 390.0,
          expectedHeight: 390.0 * 600 / 1600,
          isLong: false,
          protected: false,
        ),
        (
          name: 'landscape-safe',
          size: const Size(844, 390),
          padding: const EdgeInsets.only(left: 47, right: 47, bottom: 21),
          imageSize: const Size(1200, 800),
          expectedWidth: 585.0,
          expectedHeight: 390.0,
          isLong: false,
          protected: false,
        ),
        (
          name: 'portrait-protected',
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          imageSize: const Size(900, 1200),
          expectedWidth: 390.0,
          expectedHeight: 520.0,
          isLong: false,
          protected: true,
        ),
      ]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = scenario.size;
        tester.view.padding = FakeViewPadding(
          left: scenario.padding.left,
          top: scenario.padding.top,
          right: scenario.padding.right,
          bottom: scenario.padding.bottom,
        );
        var moved = 0;
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: FlareImagePreview(
              show: true,
              imageSrc: 'https://cdn.example/a.png',
              showZoomButton: !scenario.protected,
              author: scenario.protected ? null : '安娜',
              timeLabel: scenario.protected ? null : '09:41',
              fileName: scenario.protected ? null : 'IMG_secret.png',
              aspectRatio: scenario.imageSize.width / scenario.imageSize.height,
              galleryIndex: scenario.protected ? null : 0,
              galleryCount: scenario.protected ? null : 3,
              onClose: () {},
              onDownload: scenario.protected ? null : () {},
              onPrevious: null,
              onNext: scenario.protected ? null : () => moved++,
              imageBuilder: (_, _) => FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  key: const ValueKey('phone-stage-image'),
                  width: scenario.imageSize.width,
                  height: scenario.imageSize.height,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('IMG_secret.png'), findsNothing, reason: scenario.name);
        expect(find.text('09:41'), findsNothing, reason: scenario.name);
        expect(find.byType(ListView), findsNothing, reason: scenario.name);

        final closeRect = tester.getRect(find.bySemanticsLabel('关闭预览'));
        final imageRect = tester.getRect(
          find.byKey(const ValueKey('phone-stage-image')),
        );
        // Close button lives in bottom-right inside safe areas with >= 48dp hit target.
        expect(closeRect.width, greaterThanOrEqualTo(48), reason: scenario.name);
        expect(closeRect.height, greaterThanOrEqualTo(48), reason: scenario.name);
        expect(
          closeRect.right,
          lessThanOrEqualTo(scenario.size.width - scenario.padding.right + 0.5),
          reason: scenario.name,
        );
        expect(
          closeRect.left,
          greaterThan(scenario.size.width * 0.7),
          reason: scenario.name,
        );
        expect(
          closeRect.bottom,
          lessThanOrEqualTo(scenario.size.height - scenario.padding.bottom + 0.5),
          reason: scenario.name,
        );
        expect(
          closeRect.top,
          greaterThan(scenario.size.height * 0.6),
          reason: scenario.name,
        );

        // Four-class image sizing matches expected proportional dimensions without upscaling.
        expect(imageRect.width, closeTo(scenario.expectedWidth, 0.5), reason: scenario.name);
        expect(imageRect.height, closeTo(scenario.expectedHeight, 0.5), reason: scenario.name);
        expect(
          imageRect.width / scenario.imageSize.width,
          lessThanOrEqualTo(1.001),
          reason: scenario.name,
        );

        if (scenario.isLong) {
          // Long image starts fit-width top-aligned and scrolls to bottom above bottom controls.
          expect(imageRect.top, closeTo(0, 0.5), reason: scenario.name);
          final scrollView = tester.widget<SingleChildScrollView>(
            find.byType(SingleChildScrollView).first,
          );
          final controller = scrollView.controller!;
          expect(controller.position.maxScrollExtent, greaterThan(400), reason: scenario.name);
          controller.jumpTo(controller.position.maxScrollExtent);
          await tester.pumpAndSettle();
          final scrolledImageRect = tester.getRect(
            find.byKey(const ValueKey('phone-stage-image')),
          );
          expect(
            scrolledImageRect.bottom,
            lessThanOrEqualTo(closeRect.top - 1),
            reason: '${scenario.name} bottom clearance',
          );
        }

        if (scenario.protected) {
          expect(find.bySemanticsLabel('旋转 90°'), findsNothing);
          expect(find.bySemanticsLabel('放大图片'), findsNothing);
          expect(find.bySemanticsLabel('下载'), findsNothing);
          expect(find.text('安娜'), findsNothing);
          expect(find.byType(Image), findsNothing);
        } else {
          expect(find.text('安娜'), findsOneWidget, reason: scenario.name);
          expect(find.text('1 / 3'), findsOneWidget, reason: scenario.name);
          final rotateRect = tester.getRect(find.bySemanticsLabel('旋转 90°'));
          final zoomRect = tester.getRect(find.bySemanticsLabel('放大图片'));
          final downloadRect = tester.getRect(find.bySemanticsLabel('下载'));
          // Floating bottom actions share the bottom safe-area row with bottom-right close.
          expect(rotateRect.top, closeTo(closeRect.top, 0.5), reason: scenario.name);
          expect(zoomRect.top, closeTo(closeRect.top, 0.5), reason: scenario.name);
          expect(downloadRect.top, closeTo(closeRect.top, 0.5), reason: scenario.name);
          expect(downloadRect.right, lessThan(closeRect.left), reason: scenario.name);
          // Screen-reader / keyboard reachable paging keeps boundary enabled state.
          final prevNode = tester.getSemantics(find.bySemanticsLabel('上一张'));
          final nextNode = tester.getSemantics(find.bySemanticsLabel('下一张'));
          expect(
            prevNode,
            matchesSemantics(
              label: '上一张',
              isButton: true,
              hasEnabledState: true,
              isEnabled: false,
            ),
            reason: scenario.name,
          );
          expect(
            nextNode,
            matchesSemantics(
              label: '下一张',
              isButton: true,
              hasEnabledState: true,
              isEnabled: true,
              hasTapAction: true,
            ),
            reason: scenario.name,
          );
          tester.semantics.tap(find.semantics.byLabel('下一张'));
          await tester.pump();
          expect(moved, 1, reason: scenario.name);
        }
        tester.view.reset();
      }
      handle.dispose();
    },
  );

  testWidgets(
    'narrow desktop keeps PC layout (author, time, strip, top controls) and only hides fileName',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 720);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => FlareImagePreview.presentGallery(
                context,
                images: const [
                  FlareImageContent(
                    url: 'https://cdn.example/1.jpg',
                    localPath: '/tmp/narrow_secret.png',
                  ),
                  FlareImageContent(url: 'https://cdn.example/2.jpg'),
                ],
                authorAt: (_) => '安娜',
                timeLabelAt: (_) => '09:41',
                onDownload: (_) {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('安娜'), findsOneWidget);
      expect(find.text('09:41'), findsOneWidget);
      expect(find.text('narrow_secret.png'), findsNothing);
      expect(find.byType(ListView), findsOneWidget);
      final rotateRect = tester.getRect(find.bySemanticsLabel('旋转 90°'));
      final viewerRect = tester.getRect(find.byType(InteractiveViewer));
      // Desktop controls stay above the viewer, not below it.
      expect(rotateRect.bottom, lessThanOrEqualTo(viewerRect.top + 1));
    },
  );

  testWidgets('preview double tap and zoom control respect the limit, '
      'allow panning and reset without closing', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: FlareImagePreview(
          show: true,
          imageSrc: 'photo',
          zoomMax: 1.5,
          imageBuilder: (_, _) => const SizedBox.square(dimension: 300),
          onClose: () => closed++,
        ),
      ),
    );
    final viewer = find.byType(InteractiveViewer);
    final transform = tester
        .widget<InteractiveViewer>(viewer)
        .transformationController!;
    await tester.tap(viewer);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(viewer);
    await tester.pumpAndSettle();
    expect(transform.value.getMaxScaleOnAxis(), 1.5);
    final before = transform.value.getTranslation().y;
    await tester.drag(viewer, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(transform.value.getTranslation().y, greaterThan(before));
    await tester.tap(find.bySemanticsLabel('恢复原始大小'));
    await tester.pump();
    expect(transform.value, Matrix4.identity());
    final center = tester.getCenter(viewer);
    final left = await tester.startGesture(center - const Offset(30, 0));
    final right = await tester.startGesture(center + const Offset(30, 0));
    for (var i = 0; i < 3; i++) {
      await left.moveBy(const Offset(-20, 0));
      await right.moveBy(const Offset(20, 0));
      await tester.pump();
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(
      transform.value.getMaxScaleOnAxis(),
      allOf(greaterThan(1), lessThanOrEqualTo(1.5)),
    );
    await tester.tap(find.bySemanticsLabel('恢复原始大小'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('放大图片'));
    await tester.pump();
    expect(transform.value.getMaxScaleOnAxis(), 1.5);
    expect(closed, 0);
  });

  test('a picture with only its local copy is still in the gallery', () {
    final items = flareImageGalleryItems([
      const FlareMessageData(
        id: 'm1',
        senderId: 'ivy',
        senderName: 'ivy',
        content: FlareImageContent(url: '', localPath: '/cache/a.png'),
      ),
      const FlareMessageData(
        id: 'm2',
        senderId: 'ivy',
        senderName: 'ivy',
        content: FlareImageContent(url: ''),
      ),
    ]);
    expect(items.map((i) => i.messageId), ['m1']);
    expect(items.single.source, '/cache/a.png');
  });
}
