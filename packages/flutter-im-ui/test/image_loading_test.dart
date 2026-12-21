import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_image_placeholder.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// 1×1 PNGs: transparent, and opaque red.
const _transparent =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
const _red =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==';

Map<String, dynamic> _spec(String name) =>
    jsonDecode(File('../../spec/$name').readAsStringSync())
        as Map<String, dynamic>;

/// Image loading (P3): the reserved frame, the core's placeholder, the kept
/// frame across a source change, the gallery's thumbnail first and the
/// picture it reports, and the 原图 choice.
void main() {
  group('frame (spec/image-frame-vectors.json)', () {
    final table = _spec('image-frame-vectors.json');
    final cases = (table['cases'] as List).cast<Map<String, dynamic>>();
    for (final c in cases) {
      test(c['id'], () {
        final maxWidth = (c['maxWidth'] as num).toDouble();
        final maxHeight =
            (c['maxHeight'] as num?)?.toDouble() ?? flareImageFrameMaxHeight;
        final w = (c['width'] as num?)?.toDouble();
        final h = (c['height'] as num?)?.toDouble();
        final got = flareImageFrameSize(maxWidth, w, h, maxHeight: maxHeight);
        expect(got.width, closeTo((c['frameWidth'] as num).toDouble(), 0.01));
        expect(got.height, closeTo((c['frameHeight'] as num).toDouble(), 0.01));
        expect(got.tallCropped, c['tallCropped']);
        expect(
          flareImageFrameHeight(maxWidth, w, h, maxHeight: maxHeight),
          closeTo((c['frameHeight'] as num).toDouble(), 0.01),
        );
      });
    }

    final boundedCases = (table['boundedCases'] as List)
        .cast<Map<String, dynamic>>();
    for (final c in boundedCases) {
      test('bounded: ${c['id']}', () {
        final maxWidth = (c['maxWidth'] as num).toDouble();
        final maxHeight = (c['maxHeight'] as num).toDouble();
        final w = (c['width'] as num?)?.toDouble();
        final h = (c['height'] as num?)?.toDouble();
        final got = flareImageFrameSize(maxWidth, w, h, maxHeight: maxHeight);
        expect(got.width, closeTo((c['frameWidth'] as num).toDouble(), 0.01));
        expect(got.height, closeTo((c['frameHeight'] as num).toDouble(), 0.01));
        expect(got.tallCropped, c['tallCropped']);
      });
    }

    final timelineCases = (table['timelineCases'] as List)
        .cast<Map<String, dynamic>>();
    for (final c in timelineCases) {
      test('timeline: ${c['id']}', () {
        final vh = (c['viewportHeight'] as num?)?.toDouble();
        final vw = (c['viewportWidth'] as num?)?.toDouble();
        final desktop = c['desktop'] as bool;
        final effectiveMaxH = (c['effectiveMaxHeight'] as num).toDouble();
        expect(
          flareTimelineImageMaxHeight(vh, vw, desktop: desktop),
          closeTo(effectiveMaxH, 0.01),
        );
        expect(
          flareTimelineImageMaxWidth(vw),
          closeTo((c['maxWidth'] as num).toDouble(), 0.01),
        );
        expect(
          flareTimelineAlbumMaxWidth(240.0, effectiveMaxH, viewportHeight: vh),
          closeTo((c['albumMaxWidth'] as num).toDouble(), 0.01),
        );
      });
    }
  });

  testWidgets('a 9:19.5 screenshot is uncropped and a 1:5 stitched image aligns top', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                FlareMessageContentView(
                  content: FlareImageContent(
                    url: 'https://cdn.example/phone.png',
                    width: 1170,
                    height: 2532,
                  ),
                ),
                FlareMessageContentView(
                  content: FlareImageContent(
                    url: 'https://cdn.example/stitched.png',
                    width: 800,
                    height: 4000,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final images = tester.widgetList<FlareImageMessage>(find.byType(FlareImageMessage)).toList();
    expect(images, hasLength(2));
    expect(images[0].width, closeTo(110.90, 0.01));
    expect(images[0].height, closeTo(240, 0.01));
    expect(images[0].alignment, Alignment.center);
    expect(images[0].tallCropped, isFalse);
    expect(images[1].width, closeTo(96, 0.01));
    expect(images[1].height, closeTo(240, 0.01));
    expect(images[1].alignment, Alignment.topCenter);
    expect(images[1].tallCropped, isTrue);
  });

  test('full-screen preview allows zooming up to 8x for tall images', () {
    const preview = FlareImagePreview(show: true, imageSrc: 'https://cdn.example/tall.png');
    expect(preview.zoomMax, 8.0);
  });

  test('a narrow album tile stays within its own width', () {
    expect(flareImageFrameHeight(42, 800, 600), 42);
  });

  group('placeholder data URL', () {
    const url = 'data:image/png;base64,$_red';

    test('one provider per data URL, holding its bytes', () {
      final first = flarePlaceholderImage(url)! as MemoryImage;
      expect(identical(flarePlaceholderImage(url), first), isTrue);
      expect(first.bytes, base64Decode(_red));
      expect(flarePlaceholderImage(null), isNull);
      expect(flarePlaceholderImage(''), isNull);
      expect(flarePlaceholderImage('https://cdn.example/a.jpg'), isNull);
    });

    testWidgets('stands in for the picture until it loads', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: FlareImageMessage(
              src: 'data:image/png;base64,$_transparent',
              width: 240,
              height: 180,
              placeholderDataUrl: url,
            ),
          ),
        ),
      );
      final placeholder = find.byWidgetPredicate(
        (w) => w is Image && identical(w.image, flarePlaceholderImage(url)),
      );
      expect(placeholder, findsOneWidget);
      final drawn = tester.widget<Image>(placeholder);
      expect(drawn.fit, BoxFit.cover);
      expect(drawn.filterQuality, FilterQuality.medium);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(placeholder, findsNothing);
    });
  });

  testWidgets(
    'a new source keeps the picture drawn until its own first frame',
    (tester) async {
      Future<void> show(String png) => tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: FlareImageMessage(
              src: 'data:image/png;base64,$png',
              width: 240,
              height: 180,
            ),
          ),
        ),
      );
      ui.Image? drawn() => tester.widget<RawImage>(find.byType(RawImage)).image;

      await show(_transparent);
      expect(drawn(), isNull);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      final first = drawn();
      expect(first, isNotNull);
      expect(find.byIcon(Icons.image_outlined), findsNothing);

      // The next address has not decoded yet: the old frame stays on top.
      await show(_red);
      expect(drawn()!.isCloneOf(first!), isTrue);
      final stack = find.ancestor(
        of: find.byType(RawImage),
        matching: find.byType(Stack),
      );
      // Over the placeholder, if one is under it at all.
      if (stack.evaluate().isNotEmpty) {
        final top = tester.widget<Stack>(stack.first).children.last;
        expect(
          find.descendant(
            of: find.byWidget(top),
            matching: find.byType(RawImage),
          ),
          findsOneWidget,
        );
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(drawn()!.isCloneOf(first), isFalse);
    },
  );

  testWidgets('a bubble decodes its picture at the size it is drawn', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareMessageContentView(
            content: const FlareImageContent(
              url: 'https://cdn.example/a.jpg',
              width: 4000,
              height: 1000,
            ),
          ),
        ),
      ),
    );
    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(FlareImageMessage),
        matching: find.byType(Image),
      ),
    );
    final provider = image.image as ResizeImage;
    final ratio = tester.view.devicePixelRatio;
    expect(provider.width, (290 * ratio).ceil());
    expect(
      tester.getSize(find.byType(FlareImageMessage)).height,
      closeTo(72.5, 0.01),
    );
  });

  testWidgets(
    'album tiles reserve the picture frame and decode at tile width',
    (tester) async {
      const placeholder = 'data:image/png;base64,$_red';
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FlareImageGroupMessage(
              images: [
                FlareImageContent(
                  url: 'data:image/png;base64,$_transparent',
                  width: 4000,
                  height: 3000,
                  placeholderDataUrl: placeholder,
                ),
                FlareImageContent(url: '', width: 1000, height: 2000),
                FlareImageContent(url: ''),
              ],
            ),
          ),
        ),
      );

      const firstWidth = 240.0;
      const width = (firstWidth - FlareSizes.spacingXs) / 2;
      Size tile(int n) =>
          tester.getSize(find.bySemanticsLabel(RegExp('第 $n 张图片')));
      expect(tile(1), const Size(firstWidth, firstWidth / 2.5));
      expect(tile(2).height, closeTo(width, 0.01));
      expect(tile(3).height, closeTo(width, 0.01));
      final loading = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            identical(w.image, flarePlaceholderImage(placeholder)),
      );
      expect(tester.getSize(loading), tile(1));
      final picture = find.byWidgetPredicate(
        (w) => w is Image && w.image is ResizeImage,
      );
      final decode = tester.widget<Image>(picture).image as ResizeImage;
      expect(decode.width, (firstWidth * tester.view.devicePixelRatio).ceil());
    },
  );

  testWidgets('an album tries its thumbnail before the picture and blur', (
    tester,
  ) async {
    const blur = 'data:image/png;base64,$_red';
    Future<void> show(String? thumbnail, String picture) => tester.pumpWidget(
      MaterialApp(
        home: FlareImageGroupMessage(
          images: [
            FlareImageContent(
              url: picture,
              thumbnailUrl: thumbnail,
              placeholderDataUrl: blur,
            ),
          ],
        ),
      ),
    );

    MemoryImage provider() {
      final image = tester.widget<Image>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is ResizeImage &&
              (widget.image as ResizeImage).imageProvider is MemoryImage,
        ),
      );
      return (image.image as ResizeImage).imageProvider as MemoryImage;
    }

    await show('data:image/png;base64,$_transparent', blur);
    expect(provider().bytes, base64Decode(_transparent));

    // An unsupported source cannot even create a provider.
    await show('invalid-thumbnail', blur);
    expect(provider().bytes, base64Decode(_red));

    // A private URL that fails to load still falls back to the full picture.
    await show('https://media.example/denied.jpg', blur);
    await tester.pumpAndSettle();
    expect(provider().bytes, base64Decode(_red));

    await show(null, 'https://media.example/missing.jpg');
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            identical(widget.image, flarePlaceholderImage(blur)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a tall album picture decodes at most one tile high', (
    tester,
  ) async {
    final png = await tester.runAsync(() async {
      final source = await createTestImage(width: 60, height: 2400);
      final bytes = await source.toByteData(format: ui.ImageByteFormat.png);
      source.dispose();
      return bytes!.buffer.asUint8List();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlareImageGroupMessage(
            images: [
              FlareImageContent(
                url: 'data:image/png;base64,${base64Encode(png!)}',
                width: 60,
                height: 2400,
              ),
              const FlareImageContent(url: ''),
            ],
          ),
        ),
      ),
    );

    final image = find.byType(Image);
    final provider = tester.widget<Image>(image).image;
    final pixels = (tester.getSize(image).height * tester.view.devicePixelRatio)
        .ceil();
    await tester.runAsync(() => precacheImage(provider, tester.element(image)));
    await tester.pumpAndSettle();
    final decoded = tester.widget<RawImage>(find.byType(RawImage)).image!;
    expect(decoded.height, pixels);
    expect(decoded.width, (pixels / 40).floor());
  });

  group('gallery', () {
    setUp(() {
      imageCache.clear();
      imageCache.clearLiveImages();
    });

    testWidgets('tells the host the picture on screen, once each', (
      tester,
    ) async {
      FlareImageContent picture(String name) =>
          FlareImageContent(url: 'https://cdn.example/$name.jpg');
      final shown = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(
              currentUserId: 'me',
              onGalleryShow: (id, index) => shown.add('$id#$index'),
              messages: [
                FlareMessageData(
                  id: 'm1',
                  senderId: 'u',
                  senderName: 'U',
                  content: FlareImageGroupContent(
                    images: [picture('a'), picture('b')],
                  ),
                ),
                FlareMessageData(
                  id: 'm2',
                  senderId: 'u',
                  senderName: 'U',
                  content: picture('c'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('第 2 张图片')).first);
      await tester.pumpAndSettle();
      expect(shown, ['m1#1']);
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.arrowRight);
      // At the last picture the key has nowhere to go.
      await press(LogicalKeyboardKey.arrowRight);
      expect(shown, ['m1#1', 'm2#0']);
      // Choosing the picture already on screen is not a new one.
      final handle = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('第 3 张，共 3 张').last);
      await tester.pumpAndSettle();
      handle.dispose();
      expect(shown, ['m1#1', 'm2#0']);
      await press(LogicalKeyboardKey.arrowLeft);
      await press(LogicalKeyboardKey.arrowLeft);
      expect(shown, ['m1#1', 'm2#0', 'm1#1', 'm1#0']);
    });

    testWidgets(
      'shows the thumbnail while the full size loads',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
      final images = [
        const FlareImageContent(
          url: 'https://cdn.example/full.jpg',
          thumbnailLocalPath: '/flare-gallery-test/thumb.jpg',
          placeholderDataUrl: 'data:image/png;base64,$_red',
          width: 400,
          height: 300,
        ),
        const FlareImageContent(url: 'https://cdn.example/b.jpg'),
      ];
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
      await tester.pump();
      await tester.pump();
      final thumb = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image == FileImage(File('/flare-gallery-test/thumb.jpg')),
      );
      expect(thumb, findsOneWidget);
      // The strip draws thumbnails, decoded at the tile's size.
      final strip = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is ResizeImage &&
            (w.image as ResizeImage).imageProvider ==
                FileImage(File('/flare-gallery-test/thumb.jpg')),
      );
      expect(strip, findsOneWidget);
    });

    testWidgets(
      'builds strip tiles as they scroll into view',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
      final images = [
        for (var i = 0; i < 200; i++)
          FlareImageContent(url: 'https://cdn.example/$i.jpg'),
      ];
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
      await tester.pump();
      await tester.pump();
      final tiles = find.byWidgetPredicate(
        (w) => w is Image && w.image is ResizeImage,
      );
      expect(tiles.evaluate().length, lessThan(100));
    });
  });

  group('原图', () {
    final item = FlareMediaUploadItem(
      id: 'photo',
      name: 'photo.jpg',
      state: FlareImageUploadState.selected,
      statusText: '',
      image: MemoryImage(base64Decode(_red)),
    );

    Future<List<bool>> show(
      WidgetTester tester, {
      required List<FlareMediaUploadItem> items,
      bool offer = true,
    }) async {
      final changes = <bool>[];
      var original = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => FlareComposerMediaPreview(
                items: items,
                onRemove: (_) {},
                onCancel: () {},
                onSend: () {},
                original: original,
                onOriginalChanged: offer
                    ? (value) {
                        changes.add(value);
                        setState(() => original = value);
                      }
                    : null,
              ),
            ),
          ),
        ),
      );
      return changes;
    }

    testWidgets('is off by default and turns on for the send', (tester) async {
      final changes = await show(tester, items: [item]);
      final label = const FlareStrings().composerOriginalImage;
      expect(find.text(label), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasToggledState: true,
          isToggled: false,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('is offered only by a host that takes it, for pictures', (
      tester,
    ) async {
      final label = const FlareStrings().composerOriginalImage;
      await show(tester, items: [item], offer: false);
      expect(find.text(label), findsNothing);
      await show(
        tester,
        items: const [
          FlareMediaUploadItem(
            id: 'file',
            name: 'notes.pdf',
            state: FlareImageUploadState.selected,
            statusText: '',
          ),
        ],
      );
      expect(find.text(label), findsNothing);
    });
  });
}
