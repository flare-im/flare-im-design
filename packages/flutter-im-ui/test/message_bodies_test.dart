import 'dart:ui' as ui;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('standalone unicode emoji', () {
    test('recognises one glyph sequence but not adjacent emoji or text', () {
      for (final value in ['😖', '👽', '👍🏽', '👨‍👩‍👧‍👦', '🇨🇳', '1️⃣']) {
        expect(flareIsStandaloneUnicodeEmoji(value), isTrue, reason: value);
      }
      for (final value in ['hello', '😖 hello', '😖👽', '1', '[alien]']) {
        expect(flareIsStandaloneUnicodeEmoji(value), isFalse, reason: value);
      }
    });

    test('recognises a lone protocol emoji token as a complete emoji', () {
      expect(flareIsStandaloneEmojiMessage('[alien]'), isTrue);
      expect(flareIsStandaloneEmojiMessage(' [confounded_face] '), isTrue);
      expect(flareIsStandaloneEmojiMessage('[alien] hello'), isFalse);
      expect(flareIsStandaloneEmojiMessage('[not-an-emoji]'), isFalse);
    });

    testWidgets('text content with one emoji uses the large emoji body', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const FlareMessageContentView(content: FlareTextContent(' 👽 '))),
      );
      expect(find.byType(FlareEmojiMessage), findsOneWidget);
      final emoji = tester.widget<Text>(find.text('👽'));
      expect(emoji.style?.fontSize, 48);

      await tester.pumpWidget(
        _host(const FlareMessageContentView(content: FlareTextContent('👽👽'))),
      );
      expect(find.byType(FlareEmojiMessage), findsNothing);
      expect(find.byType(FlareTextMessage), findsOneWidget);
    });

    testWidgets('a lone pack token uses the large emoji body', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(content: FlareTextContent('[alien]')),
        ),
      );

      expect(find.byType(FlareEmojiMessage), findsOneWidget);
      final box = tester.getSize(find.byType(FlareEmojiPackMessage));
      expect(box, const Size.square(120));
    });

    testWidgets('rich text containing only an emoji uses the same large body', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(
            content: FlareRichTextContent(
              docJson: '{}',
              plainText: '[confounded_face]',
            ),
          ),
        ),
      );

      expect(find.byType(FlareEmojiMessage), findsOneWidget);
      expect(
        tester.getSize(find.byType(FlareEmojiPackMessage)),
        const Size.square(120),
      );
    });
  });

  group('standalone message bodies', () {
    testWidgets('missing pack and remote sticker show one readable fallback', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const FlareStickerMessage(
            packageId: 'missing_pack',
            stickerId: 'missing',
            src: 'https://example.test/missing.webp',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('贴纸加载失败'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('贴纸加载失败')),
        isSemantics(isImage: true),
      );
    });

    testWidgets('stickers use half the pixels up to the message limit', (
      tester,
    ) async {
      const side = FlareSizes.componentMessageStickerSize;
      Future<Size> measure({double? width, double? height}) async {
        await tester.pumpWidget(
          _host(
            FlareStickerMessage(stickerId: '008', width: width, height: height),
          ),
        );
        return tester.getSize(find.byType(FlareStickerPackMessage));
      }

      expect(await measure(), const Size.square(120));
      expect(await measure(width: 80, height: 0), const Size.square(120));
      expect(await measure(width: 240, height: 240), const Size.square(120));
      expect(
        await measure(width: 400, height: 200),
        const Size(side, side / 2),
      );
      expect(await measure(width: 60, height: 90), const Size(30, 45));
    });

    testWidgets('decoded pixels size pack emoji, ID-only and URL stickers', (
      tester,
    ) async {
      const source = NetworkImage('https://example.test/party.webp');
      final frame = await tester.runAsync(
        () => createTestImage(width: 198, height: 105),
      );
      imageCache.putIfAbsent(
        source,
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: frame!)),
        ),
      );
      addTearDown(() => imageCache.evict(source));
      final catalog = FlareEmojiStickerCatalog.instance;
      catalog.registerEmojiAssets(const [
        FlareEmojiAssetRegistration(key: 'party', image: source),
      ]);
      catalog.registerStickerPacks(const [
        FlareStickerPackRegistration(
          id: 'party_pack',
          title: 'Party',
          stickers: [
            FlareStickerAssetRegistration(stickerId: 'party', image: source),
          ],
        ),
      ]);
      addTearDown(catalog.clearRegisteredEmojiAssets);
      addTearDown(catalog.clearRegisteredStickerPacks);
      for (final body in [
        const FlareEmojiPackMessage(emoji: '[party]'),
        const FlareStickerPackMessage(
          stickerId: 'party',
          packageId: 'party_pack',
        ),
        SizedBox.square(
          dimension: 300,
          child: FlareStickerMessage(src: source.url, width: 480, height: 480),
        ),
      ]) {
        await tester.pumpWidget(_host(body));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(RawImage)), const Size(99, 52.5));
      }
    });

    testWidgets('a sticker keeps its shown frame when a later frame fails', (
      tester,
    ) async {
      const playing = NetworkImage('https://example.test/playing.webp');
      const broken = NetworkImage('https://example.test/broken.webp');
      final frame = await tester.runAsync(
        () => createTestImage(width: 198, height: 105),
      );
      final playingFrames = _FramesThenError();
      final brokenFrames = _FramesThenError();
      imageCache.putIfAbsent(playing, () => playingFrames);
      imageCache.putIfAbsent(broken, () => brokenFrames);
      addTearDown(() => imageCache.evict(playing));
      addTearDown(() => imageCache.evict(broken));
      final catalog = FlareEmojiStickerCatalog.instance;
      catalog.registerStickerPacks(const [
        FlareStickerPackRegistration(
          id: 'frames_pack',
          title: 'Frames',
          stickers: [
            FlareStickerAssetRegistration(stickerId: 'playing', image: playing),
            FlareStickerAssetRegistration(stickerId: 'broken', image: broken),
          ],
        ),
      ]);
      addTearDown(catalog.clearRegisteredStickerPacks);
      await tester.pumpWidget(
        _host(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FlareStickerPackMessage(
                stickerId: 'playing',
                packageId: 'frames_pack',
              ),
              FlareStickerPackMessage(
                stickerId: 'broken',
                packageId: 'frames_pack',
              ),
            ],
          ),
        ),
      );
      playingFrames.frame(frame!);
      await tester.pump();
      playingFrames.fail();
      brokenFrames.fail();
      await tester.pump();

      final shown = tester.widget<RawImage>(find.byType(RawImage));
      expect(shown.image!.isCloneOf(frame), isTrue);
      expect(tester.getSize(find.byType(RawImage)), const Size(99, 52.5));
      // Only the sticker that never drew a frame falls back.
      expect(find.text('贴纸加载失败'), findsOneWidget);
    });

    testWidgets('text renders its body', (tester) async {
      await tester.pumpWidget(
        _host(const FlareTextMessage(text: 'hello there')),
      );
      expect(find.text('hello there'), findsOneWidget);
    });

    testWidgets('file shows name / size / ext', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareFileMessage(name: 'spec.pdf', size: '2.4 MB', ext: 'PDF'),
        ),
      );
      expect(find.text('spec.pdf'), findsOneWidget);
      expect(find.text('2.4 MB · PDF'), findsOneWidget);
    });

    testWidgets('location shows title and address', (tester) async {
      await tester.pumpWidget(
        _host(const FlareLocationMessage(title: 'HQ', address: 'Beijing')),
      );
      expect(find.text('HQ'), findsOneWidget);
      expect(find.text('Beijing'), findsOneWidget);
    });

    testWidgets('contact draws the kit avatar for the name', (tester) async {
      await tester.pumpWidget(
        _host(const FlareContactMessage(name: 'Ivy Chen', subtitle: '@ivy')),
      );
      // The kit avatar's initial (P6-10: the card's avatar is FlareAvatar).
      expect(
        find.descendant(of: find.byType(FlareAvatar), matching: find.text('I')),
        findsOneWidget,
      );
      expect(find.text('Ivy Chen'), findsOneWidget);
    });

    testWidgets('vote renders each option with percentage', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareVoteMessage(
            title: 'When?',
            options: [FlareVoteOption('Thu', 62), FlareVoteOption('Fri', 38)],
          ),
        ),
      );
      expect(find.text('Thu'), findsOneWidget);
      expect(find.text('62%'), findsOneWidget);
      expect(find.text('Fri'), findsOneWidget);
    });

    testWidgets('task renders title and meta', (tester) async {
      await tester.pumpWidget(
        _host(
          const FlareTaskMessage(title: 'Sync notes', meta: 'done', done: true),
        ),
      );
      expect(find.text('Sync notes'), findsOneWidget);
      expect(find.text('done'), findsOneWidget);
    });

    testWidgets('sticker / emoji / system render', (tester) async {
      await tester.pumpWidget(_host(const FlareStickerMessage(emoji: '🐱')));
      expect(find.text('🐱'), findsOneWidget);
      await tester.pumpWidget(_host(const FlareEmojiMessage(emoji: '🎉')));
      expect(find.text('🎉'), findsOneWidget);
      await tester.pumpWidget(
        _host(const FlareSystemMessage(text: 'recalled')),
      );
      expect(find.text('recalled'), findsOneWidget);
    });

    testWidgets('media bodies mount (no SDK)', (tester) async {
      await tester.pumpWidget(_host(const FlareImageMessage()));
      await tester.pumpWidget(
        _host(const FlareVideoMessage(duration: '00:42')),
      );
      expect(find.text('00:42'), findsOneWidget);
      await tester.pumpWidget(_host(const FlareVoiceMessage(seconds: 7)));
      expect(find.text('7"'), findsOneWidget);
    });
  });
}

class _FramesThenError extends ImageStreamCompleter {
  void frame(ui.Image image) => setImage(ImageInfo(image: image));

  void fail() =>
      reportError(exception: Exception('Could not getPixels for frame 1'));
}
