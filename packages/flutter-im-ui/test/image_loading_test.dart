import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_blurhash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// 1×1 PNGs: transparent, and opaque red.
const _transparent =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
const _red =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==';

Map<String, dynamic> _spec(String name) =>
    jsonDecode(File('../../spec/$name').readAsStringSync())
        as Map<String, dynamic>;

/// Image loading (P3): the reserved frame, the blurhash placeholder, the kept
/// frame across a source change, the gallery's prefetch and the 原图 choice.
void main() {
  group('frame (spec/image-frame-vectors.json)', () {
    final cases = (_spec('image-frame-vectors.json')['cases'] as List)
        .cast<Map<String, dynamic>>();
    for (final c in cases) {
      test(c['id'], () {
        expect(
          flareImageFrameHeight(
            (c['frameWidth'] as num).toDouble(),
            (c['width'] as num?)?.toDouble(),
            (c['height'] as num?)?.toDouble(),
          ),
          closeTo((c['frameHeight'] as num).toDouble(), 0.01),
        );
      });
    }
  });

  group('blurhash (spec/blurhash-vectors.json)', () {
    final table = _spec('blurhash-vectors.json');
    for (final c in (table['cases'] as List).cast<Map<String, dynamic>>()) {
      test(c['id'], () {
        final pixels = flareDecodeBlurhash(
          c['hash'] as String,
          c['width'] as int,
          c['height'] as int,
        )!;
        final expected = (c['pixels'] as List).cast<int>();
        expect(pixels.length, expected.length);
        for (var i = 0; i < expected.length; i++) {
          expect((pixels[i] - expected[i]).abs(), lessThanOrEqualTo(1));
        }
      });
    }
    for (final c in (table['invalid'] as List).cast<Map<String, dynamic>>()) {
      test(c['id'], () {
        expect(flareDecodeBlurhash(c['hash'] as String, 4, 3), isNull);
        expect(flareBlurhashImage(c['hash'] as String), isNull);
      });
    }

    test('decodes a hash once and hands back the same picture', () async {
      const hash = 'LEHV6nWB2yk8pyo0adR*.7kCMdnj';
      final before = flareBlurhashDecodes;
      final first = flareBlurhashImage(hash)! as MemoryImage;
      expect(identical(flareBlurhashImage(hash), first), isTrue);
      expect(flareBlurhashDecodes, before + 1);
      // The engine reads the placeholder like any picture.
      final codec = await ui.instantiateImageCodec(first.bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, flareBlurhashDecodeSize);
      expect(frame.image.height, flareBlurhashDecodeSize);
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

  testWidgets('a blurhash stands in for the picture until it loads', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: FlareImageMessage(
            width: 240,
            height: 180,
            blurhash: 'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
          ),
        ),
      ),
    );
    final placeholder = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image == flareBlurhashImage('LEHV6nWB2yk8pyo0adR*.7kCMdnj'),
    );
    expect(placeholder, findsOneWidget);
    expect(tester.widget<Image>(placeholder).fit, BoxFit.fill);
  });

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

  group('gallery', () {
    setUp(() {
      imageCache.clear();
      imageCache.clearLiveImages();
    });

    testWidgets('loads the full size of the pictures beside it, no further', (
      tester,
    ) async {
      final images = [
        for (var i = 0; i < 5; i++)
          FlareImageContent(url: '', localPath: '/flare-gallery-test/$i.jpg'),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => FlareImagePreview.presentGallery(
                context,
                images: images,
                initialIndex: 2,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump();
      bool tracked(int i) => imageCache
          .statusForKey(FileImage(File('/flare-gallery-test/$i.jpg')))
          .tracked;
      expect(
        [for (var i = 0; i < 5; i++) tracked(i)],
        [false, true, true, true, false],
      );
    });

    testWidgets('shows the thumbnail while the full size loads', (
      tester,
    ) async {
      final images = [
        const FlareImageContent(
          url: 'https://cdn.example/full.jpg',
          thumbnailLocalPath: '/flare-gallery-test/thumb.jpg',
          blurhash: 'LEHV6nWB2yk8pyo0adR*.7kCMdnj',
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

    testWidgets('builds strip tiles as they scroll into view', (tester) async {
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
        tester.widget<FlareSwitch>(find.byType(FlareSwitch)).value,
        isFalse,
      );
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(
        tester.widget<FlareSwitch>(find.byType(FlareSwitch)).value,
        isTrue,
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
