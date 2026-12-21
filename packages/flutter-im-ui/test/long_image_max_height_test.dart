import 'dart:convert';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _redPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==';
const _redDataUrl = 'data:image/png;base64,$_redPng';

FlareMessageData _imageMsg(
  String id, {
  required double? width,
  required double? height,
  String url = _redDataUrl,
  bool animated = false,
  String? mimeType,
  String? alt,
  String? placeholderDataUrl,
}) => FlareMessageData(
  id: id,
  senderId: 'ivy',
  senderName: 'Ivy',
  content: FlareImageContent(
    url: url,
    width: width,
    height: height,
    animated: animated,
    mimeType: mimeType,
    alt: alt,
    placeholderDataUrl: placeholderDataUrl,
  ),
);

void main() {
  group('timeline long-image max-height formula (spec §4.2, §4.3, §4.5)', () {
    test('defaults to 240 and matches every viewport tier', () {
      expect(flareImageFrameMaxHeight, 240.0);
      // Desktop tiers
      expect(flareTimelineImageMaxHeight(600, 720, desktop: true), 228.0);
      expect(flareTimelineImageMaxHeight(900, 1100, desktop: true), 260.0);
      expect(flareTimelineImageMaxHeight(440, 420, desktop: true), 180.0);
      // Mobile portrait tiers
      expect(flareTimelineImageMaxHeight(600, 368), 216.0);
      expect(flareTimelineImageMaxHeight(700, 408), 240.0);
      expect(flareTimelineImageMaxHeight(460, 338), 166.0);
      // Phone landscape tier (< 420 takes priority over width >= 600)
      expect(flareTimelineImageMaxHeight(240, 760), 125.0);
      // Missing viewportHeight fallbacks
      expect(flareTimelineImageMaxHeight(null, null), 240.0);
      expect(flareTimelineImageMaxHeight(null, 720), 240.0);
      expect(flareTimelineImageMaxHeight(null, 368), 220.0);
      expect(flareTimelineImageMaxHeight(null, 368, desktop: true), 240.0);
    });

    test('caps low-tier floor and album multiplier to leave adjacent-message space', () {
      expect(flareTimelineAlbumMaxWidth(240, 125, viewportHeight: 240), closeTo(143.75, 0.01));
      expect(flareTimelineImageMaxHeight(200, 360), 120.0);
      expect(flareTimelineAlbumMaxWidth(240, 120, viewportHeight: 200), lessThanOrEqualTo(128.0));
      final max160 = flareTimelineImageMaxHeight(160, 360);
      expect(max160, lessThanOrEqualTo(88.0));
      expect(max160, greaterThanOrEqualTo(48.0));
      expect(flareTimelineAlbumMaxWidth(240, max160, viewportHeight: 160), lessThanOrEqualTo(88.0));
      expect(flareTimelineImageMaxHeight(120, 360), 48.0);
      expect(flareTimelineAlbumMaxWidth(240, 48, viewportHeight: 120), lessThanOrEqualTo(48.0));
      expect(flareTimelineImageMaxWidth(368), closeTo(276.0, 0.01));
      expect(flareTimelineImageMaxWidth(338), closeTo(253.5, 0.01));
      expect(flareTimelineImageMaxWidth(720), 290.0);
    });

    test('viewport stability locks height across keyboard/input shrink and refreshes on resize', () {
      final stability = FlareTimelineViewportStability();
      final m1 = stability.resolve(
        timelineWidth: 368,
        viewportHeight: 600,
        windowSize: const Size(390, 844),
        bottomInset: 0,
        desktop: false,
        editableFocused: false,
      );
      expect(m1.maxHeight, 216.0);

      // Soft keyboard appears (bottomInset > 0) -> locked at 216
      final mKb = stability.resolve(
        timelineWidth: 368,
        viewportHeight: 300,
        windowSize: const Size(390, 844),
        bottomInset: 300,
        desktop: false,
        editableFocused: true,
      );
      expect(mKb.maxHeight, 216.0);

      // Orientation rotates to landscape -> updates to 125
      final mLand = stability.resolve(
        timelineWidth: 760,
        viewportHeight: 240,
        windowSize: const Size(844, 390),
        bottomInset: 0,
        desktop: false,
        editableFocused: true,
      );
      expect(mLand.maxHeight, 125.0);
    });

    test('P2-2: avoids double-counting bottomInset when layout did not shrink on initial mount or rotation', () {
      // Initial mount with keyboard open and resizeToAvoidBottomInset: false (layout height 240 already un-shrunk)
      final initialUnshrunk = FlareTimelineViewportStability().resolve(
        timelineWidth: 760,
        viewportHeight: 240,
        windowSize: const Size(844, 390),
        bottomInset: 180,
        desktop: false,
        editableFocused: true,
        resizesForBottomInset: false,
      );
      expect(initialUnshrunk.maxHeight, 125.0);

      // Rotate portrait -> landscape while keyboard open on resizeToAvoidBottomInset: false
      final stability = FlareTimelineViewportStability();
      expect(
        stability.resolve(
          timelineWidth: 368,
          viewportHeight: 600,
          windowSize: const Size(390, 844),
          bottomInset: 0,
          desktop: false,
          editableFocused: false,
          resizesForBottomInset: false,
        ).maxHeight,
        216.0,
      );
      expect(
        stability.resolve(
          timelineWidth: 760,
          viewportHeight: 240,
          windowSize: const Size(844, 390),
          bottomInset: 180,
          desktop: false,
          editableFocused: true,
          resizesForBottomInset: false,
        ).maxHeight,
        125.0,
      );

      // Even with smaller keyboard inset (100dp) where 240 + 100 <= 390, un-shrunk host keeps 125dp
      expect(
        stability.resolve(
          timelineWidth: 760,
          viewportHeight: 240,
          windowSize: const Size(844, 390),
          bottomInset: 100,
          desktop: false,
          editableFocused: true,
          resizesForBottomInset: false,
        ).maxHeight,
        125.0,
      );

      // Contrast: resizeToAvoidBottomInset: true where list ACTUALLY shrank to 60dp above 180dp keyboard
      final shrunk = FlareTimelineViewportStability().resolve(
        timelineWidth: 760,
        viewportHeight: 60,
        windowSize: const Size(844, 390),
        bottomInset: 180,
        desktop: false,
        editableFocused: true,
        resizesForBottomInset: true,
      );
      expect(shrunk.maxHeight, 125.0);
    });
  });

  group('FlareMessageList long-image max-height widgets (A-01 to A-10)', () {
    testWidgets('A-01/A-02/A-03: phone portrait 390x844 uncrops 9:19.5 and marks 1:5 with Long badge after load', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final controller = FlareMessageListController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 600,
              child: FlareMessageList(
                currentUserId: 'me',
                controller: controller,
                messages: [
                  _imageMsg('m1', width: 4000, height: 3000),
                  _imageMsg('m2', width: 1170, height: 2532),
                  _imageMsg('m3', width: 800, height: 4000),
                  _imageMsg('m4', width: 800, height: 4000, animated: true, mimeType: 'image/gif'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      // m2 (9:19.5), m3 (1:5), m4 (1:5 GIF) are in the bottom viewport
      final bottomImages = tester.widgetList<FlareImageMessage>(find.byType(FlareImageMessage)).toList();
      final phone = bottomImages.firstWhere((i) => (i.width - 99.81).abs() < 1.0);
      expect(phone.height, closeTo(216.0, 0.5));
      expect(phone.tallCropped, isFalse);
      expect(phone.alignment, Alignment.center);

      final tall = bottomImages.firstWhere((i) => i.tallCropped && !i.animated);
      expect(tall.width, closeTo(96.0, 0.5));
      expect(tall.height, closeTo(216.0, 0.5));
      expect(tall.alignment, Alignment.topCenter);
      expect(find.byKey(FlareImageMessage.longImageFadeKey), findsWidgets);
      expect(find.byKey(FlareImageMessage.longImageBadgeKey), findsOneWidget);
      expect(find.text('长图'), findsOneWidget);
      // m4 (animated GIF + tallCropped) shows GIF badge only, not 长图
      expect(find.text('GIF'), findsOneWidget);

      // Scroll up to reveal m1 (landscape 4:3, maxWidth = 276) -> 276 x 207, uncropped
      controller.scroll.jumpTo(controller.scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final topImages = tester.widgetList<FlareImageMessage>(find.byType(FlareImageMessage)).toList();
      final land = topImages.firstWhere((i) => (i.width - 276.0).abs() < 1.0);
      expect(land.height, closeTo(207.0, 0.5));
      expect(land.tallCropped, isFalse);
    });

    testWidgets('A-04 single-image album & A-06 desktop narrow/large windows', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(452, 600);
      addTearDown(tester.view.reset);

      Widget buildDesktop(double w, double h) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: w,
            height: h,
            child: FlareMessageList(
              currentUserId: 'me',
              messages: [
                FlareMessageData(
                  id: 'single-album',
                  senderId: 'ivy',
                  senderName: 'Ivy',
                  content: const FlareImageGroupContent(
                    images: [FlareImageContent(url: _redDataUrl, width: 1170, height: 2532)],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // Desktop narrow/short (452 - 32 gutter = 420, height 440) -> 180dp, 9:19.5 crops top + 长图
      await tester.pumpWidget(buildDesktop(452, 440));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      final narrowAlbum = tester.getSize(find.byType(FlareImageGroupMessage));
      expect(narrowAlbum.width, closeTo(96.0, 0.5));
      expect(narrowAlbum.height, closeTo(180.0, 0.5));
      expect(find.text('长图'), findsOneWidget);

      // Desktop large (1100 x 900) -> cap 260dp, 9:19.5 uncropped (~120.14 x 260)
      tester.view.physicalSize = const Size(1200, 960);
      await tester.pumpWidget(buildDesktop(1132, 900));
      await tester.pumpAndSettle();
      final largeAlbum = tester.getSize(find.byType(FlareImageGroupMessage));
      expect(largeAlbum.width, closeTo(120.14, 0.5));
      expect(largeAlbum.height, closeTo(260.0, 0.5));
      expect(find.text('长图'), findsNothing);
    });

    testWidgets('A-07: small phone portrait 360x640 crops 9:19.5 to 96x166 top-aligned and locks height when keyboard opens', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);

      Widget buildApp({required double listHeight, required double keyboardInset}) => MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 640),
          viewInsets: EdgeInsets.only(bottom: keyboardInset),
        ),
        child: MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 360,
                height: listHeight,
                child: FlareMessageList(
                  currentUserId: 'me',
                  messages: [_imageMsg('m-phone', width: 1170, height: 2532)],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildApp(listHeight: 460, keyboardInset: 0));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      var img = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage));
      expect(img.width, closeTo(96.0, 0.5));
      expect(img.height, closeTo(166.0, 0.5));
      expect(img.tallCropped, isTrue);
      expect(img.alignment, Alignment.topCenter);

      // Soft keyboard opens (viewInsets.bottom = 240, list shrinks to 220) -> height stays 166!
      await tester.pumpWidget(buildApp(listHeight: 220, keyboardInset: 240));
      await tester.pump();
      img = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage));
      expect(img.height, closeTo(166.0, 0.5));
    });

    testWidgets('P1: focused multiline TextField expansion with viewInsets.bottom == 0 locks thumbnail height and Long badge', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final textController = TextEditingController();
      addTearDown(textController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Center(
              child: SizedBox(
                width: 390,
                height: 656,
                child: Column(
                  children: [
                    Expanded(
                      child: FlareMessageList(
                        currentUserId: 'me',
                        messages: [_imageMsg('m-phone', width: 1170, height: 2532)],
                      ),
                    ),
                    TextField(
                      controller: textController,
                      minLines: 1,
                      maxLines: 8,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      // Baseline: list height ~600dp -> effectiveMaxHeight = 216dp, 9:19.5 is uncropped (no 长图 badge)
      final beforeImg = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage));
      expect(beforeImg.height, greaterThanOrEqualTo(212.0));
      expect(beforeImg.tallCropped, isFalse);
      expect(find.byKey(FlareImageMessage.longImageBadgeKey), findsNothing);

      // Focus the real TextField (viewInsets.bottom == 0) and expand to 7 lines so list shrinks below 500dp
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(
        find.byType(TextField),
        'line 1\nline 2\nline 3\nline 4\nline 5\nline 6\nline 7',
      );
      await tester.pumpAndSettle();

      final listBox = tester.getSize(find.byType(FlareMessageList));
      expect(listBox.height, lessThan(500.0));
      final afterImg = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage));
      expect(afterImg.height, closeTo(beforeImg.height, 0.5));
      expect(afterImg.tallCropped, isFalse);
      expect(find.byKey(FlareImageMessage.longImageBadgeKey), findsNothing);
    });

    testWidgets('P2-2 widget: landscape mount with keyboard open and resizeToAvoidBottomInset: false does not double-count inset', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(844, 390);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(844, 390),
            viewInsets: EdgeInsets.only(bottom: 180),
          ),
          child: MaterialApp(
            home: Scaffold(
              resizeToAvoidBottomInset: false,
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 782,
                  height: 240,
                  child: FlareMessageList(
                    currentUserId: 'me',
                    messages: [_imageMsg('m-land', width: 1170, height: 2532)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      final img = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage));
      expect(img.height, closeTo(125.0, 0.5));
      expect(img.tallCropped, isTrue);
    });

    testWidgets('A-04/A-08: phone landscape 844x390 bounds single image to 125dp and shrinks multi-image album', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(844, 390);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 782,
              height: 240,
              child: FlareMessageList(
                currentUserId: 'me',
                messages: [
                  _imageMsg('single', width: 1170, height: 2532),
                  FlareMessageData(
                    id: 'album4',
                    senderId: 'ivy',
                    senderName: 'Ivy',
                    content: FlareImageGroupContent(
                      images: List.generate(
                        4,
                        (_) => const FlareImageContent(url: _redDataUrl, width: 1000, height: 1000),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      final single = tester.widget<FlareImageMessage>(find.byType(FlareImageMessage));
      expect(single.height, closeTo(125.0, 0.5));
      expect(single.width, closeTo(96.0, 0.5));
      expect(single.tallCropped, isTrue);

      final albumSize = tester.getSize(find.byType(FlareImageGroupMessage));
      expect(albumSize.width, closeTo(143.75, 1.0));
      expect(albumSize.height, lessThan(200.0));
    });

    testWidgets('A-09/A-10: Semantics announces Long image and closing full-screen preview preserves scroll offset', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final controller = FlareMessageListController();
      final messages = [
        for (var i = 0; i < 12; i++)
          if (i == 5)
            _imageMsg('tall-$i', width: 800, height: 4000)
          else
            FlareMessageData(
              id: 't-$i',
              senderId: 'ivy',
              senderName: 'Ivy',
              content: FlareTextContent('Message $i'),
            ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: FlareStringsScope(
            strings: flareStringsEnglish,
            child: Scaffold(
              body: SizedBox(
                width: 390,
                height: 600,
                child: FlareMessageList(
                  currentUserId: 'me',
                  controller: controller,
                  messages: messages,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      controller.scroll.jumpTo(120);
      await tester.pump();
      final beforeOffset = controller.scroll.offset;

      final handle = tester.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp('Long')), findsOneWidget);
      handle.dispose();

      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsOneWidget);
      expect(tester.widget<FlareImagePreview>(find.byType(FlareImagePreview)).zoomMax, 8.0);

      // Close preview via Navigator pop
      Navigator.of(tester.element(find.byType(FlareImagePreview))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsNothing);
      expect(controller.scroll.offset, closeTo(beforeOffset, 0.01));
    });

    testWidgets('A-05: loading and error states do not show Long badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FlareImageMessage(
              src: null,
              width: 96,
              height: 216,
              alignment: Alignment.topCenter,
              tallCropped: true,
              placeholderDataUrl: _redDataUrl,
            ),
          ),
        ),
      );
      expect(find.byKey(FlareImageMessage.longImageFadeKey), findsNothing);
      expect(find.byKey(FlareImageMessage.longImageBadgeKey), findsNothing);
      expect(base64Decode(_redPng), isNotEmpty);
    });

    testWidgets('R3 LI-02 audit: multi-image album RenderBox height preserves >= 72dp headroom across short/fractional viewports and DPRs', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      addTearDown(tester.view.reset);

      List<FlareImageContent> makeAlbumImages(int count) => [
        for (var i = 0; i < count; i++)
          const FlareImageContent(url: _redDataUrl, width: 800, height: 800),
      ];

      for (final dpr in [1.0, 2.75, 3.0]) {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(844 * dpr, 390 * dpr);
        for (final listHeight in [167.0, 166.0, 167.3, 168.0, 240.0]) {
          final maxAllowed = (listHeight - 72.0).floorToDouble().clamp(48.0, double.infinity);
          for (final count in [2, 3, 4, 6, 9]) {
            for (final senderId in ['ivy', 'me']) {
              await tester.pumpWidget(
                MaterialApp(
                  home: Scaffold(
                    body: SizedBox(
                      width: 844,
                      height: listHeight,
                      child: FlareMessageList(
                        currentUserId: 'me',
                        messages: [
                          FlareMessageData(
                            id: 'album-$count-$senderId',
                            senderId: senderId,
                            senderName: senderId == 'me' ? 'Me' : 'Ivy',
                            content: FlareImageGroupContent(images: makeAlbumImages(count)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              final albumSize = tester.getSize(find.byType(FlareImageGroupMessage));
              final headroom = listHeight - albumSize.height;
              if (dpr == 1.0 && (listHeight == 167.0 || listHeight == 167.3 || listHeight == 240.0)) {
                debugPrint(
                  '[FLUTTER_LI02] dpr=$dpr listH=$listHeight count=$count self=${senderId == 'me'} '
                  'renderBox=${albumSize.width.toStringAsFixed(2)}x${albumSize.height.toStringAsFixed(2)} '
                  'maxAllowed=${maxAllowed.toStringAsFixed(2)} headroom=${headroom.toStringAsFixed(2)}',
                );
              }
              expect(
                albumSize.height,
                lessThanOrEqualTo(maxAllowed + 0.01),
                reason:
                    'dpr=$dpr listH=$listHeight count=$count self=${senderId == 'me'} '
                    'albumH=${albumSize.height} > maxAllowed=$maxAllowed (headroom=$headroom)',
              );
              expect(
                headroom,
                greaterThanOrEqualTo(72.0 - 0.01),
                reason:
                    'dpr=$dpr listH=$listHeight count=$count self=${senderId == 'me'} '
                    'headroom=$headroom < 72dp',
              );
            }
          }
        }
      }
    });
  });
}
