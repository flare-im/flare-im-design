import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ManualImageStreamCompleter extends ImageStreamCompleter {
  final List<ImageStreamListener> seenListeners = <ImageStreamListener>[];

  @override
  void addListener(ImageStreamListener listener) {
    seenListeners.add(listener);
    super.addListener(listener);
  }

  void emit(ImageInfo info) => setImage(info);

  void fail(Object error) => reportError(exception: error);

  /// Simulates a late stale-frame callback firing against listeners captured
  /// from an older load generation even after stream detachment.
  void replayStaleToSeenListeners(ImageInfo info) {
    for (final listener in List<ImageStreamListener>.of(seenListeners)) {
      final copy = info.clone();
      try {
        listener.onImage(copy, false);
      } catch (_) {
        copy.dispose();
      }
    }
  }
}

void main() {
  final viewer = find.byType(InteractiveViewer);
  final platform =
      TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher;
  void reduce(bool value) {
    platform.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: value,
    );
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
  }

  testWidgets(
    'one media dialog enters normal, leaves fast and drops outgoing actions',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('thread'))),
      );
      final origin = tester.element(find.text('thread'));
      void show() => FlareImagePreview.present(
        origin,
        imageSrc: 'sample',
        imageBuilder: (_, _) => const ColoredBox(color: Colors.green),
      );
      show();
      show();
      await tester.pump();
      final route = ModalRoute.of(tester.element(viewer))!;
      expect(route.transitionDuration, FlareMotion.normal);
      expect(route.reverseTransitionDuration, FlareMotion.fast);
      expect(route.animation!.value, 0);
      await tester.pump(FlareMotion.normal ~/ 2);
      expect(route.animation!.value, inExclusiveRange(0, 1));
      await tester.pump(FlareMotion.normal ~/ 2);
      expect(route.animation!.value, 1);
      Navigator.of(origin).pop();
      await tester.pump();
      expect(viewer.hitTestable(), findsNothing);
      await tester.pump(FlareMotion.fast);
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(find.text('thread'), findsOneWidget);
    },
  );

  testWidgets('revocation before the first frame removes the barrier', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('thread'))),
    );
    final origin = tester.element(find.text('thread'));
    final scope = FlareRouteScope();
    FlareImagePreview.presentGallery(
      origin,
      images: const [FlareImageContent(url: 'local')],
      scope: scope,
    );
    scope.revoke();
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(ModalRoute.of(origin)!.isCurrent, isTrue);
    expect(find.text('thread').hitTestable(), findsOneWidget);
  });

  testWidgets('revoking during exit blanks the outgoing picture', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('thread'))),
    );
    final origin = tester.element(find.text('thread'));
    final scope = FlareRouteScope();
    FlareImagePreview.presentGallery(
      origin,
      images: const [FlareImageContent(url: 'local')],
      scope: scope,
    );
    await tester.pumpAndSettle();
    Navigator.of(origin).pop();
    await tester.pump();
    await tester.pump(FlareMotion.fast ~/ 4);
    expect(viewer, findsOneWidget);
    scope.revoke();
    await tester.pump(FlareMotion.fast ~/ 4);
    expect(viewer, findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('thread'), findsOneWidget);
  });

  testWidgets(
    'disable in-flight gallery motion and revoke even under a covering route',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('thread'))),
      );
      final origin = tester.element(find.text('thread'));
      final scope = FlareRouteScope();
      FlareImagePreview.presentGallery(
        origin,
        images: const [FlareImageContent(url: 'local')],
        scope: scope,
      );
      await tester.pump();
      final route = ModalRoute.of(tester.element(viewer))!;
      await tester.pump(FlareMotion.normal ~/ 2);
      reduce(true);
      await tester.pump();
      expect(route.animation!.value, 1);
      reduce(false);
      await tester.pump();
      expect(route.animation!.value, 1);
      Navigator.of(
        origin,
      ).push(MaterialPageRoute<void>(builder: (_) => const Text('cover')));
      await tester.pump();
      scope.revoke();
      await tester.pump();
      await tester.pump();
      expect(find.byType(InteractiveViewer, skipOffstage: false), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('cover'), findsOneWidget);
      Navigator.of(origin).pop();
      await tester.pumpAndSettle();
      expect(find.text('thread'), findsOneWidget);
    },
  );

  for (final disabled in [false, true]) {
    testWidgets('double tap keeps its local focal point, reduced=$disabled', (
      tester,
    ) async {
      reduce(disabled);
      Widget image(String src) => MaterialApp(
        home: FlareImagePreview(
          show: true,
          imageSrc: src,
          imageBuilder: (_, _) => const SizedBox.expand(),
        ),
      );
      await tester.pumpWidget(image('first'));
      final controller = tester
          .widget<InteractiveViewer>(viewer)
          .transformationController!;
      const focal = Offset(112, 123);
      final tap = tester.getTopLeft(viewer) + focal;
      await tester.tapAt(tap);
      await tester.pump(const Duration(milliseconds: 70));
      await tester.tapAt(tap);
      await tester.pump();
      if (!disabled) {
        expect(controller.value.getMaxScaleOnAxis(), 1);
        await tester.pump(FlareMotion.normal ~/ 2);
        expect(controller.value.getMaxScaleOnAxis(), inExclusiveRange(1, 2));
        expect((controller.toScene(focal) - focal).distance, lessThan(.01));
        reduce(true);
        await tester.pump();
      }
      expect(controller.value.getMaxScaleOnAxis(), 2);
      expect((controller.toScene(focal) - focal).distance, lessThan(.01));
      await tester.pumpWidget(image('replacement'));
      expect(
        tester
            .widget<InteractiveViewer>(viewer)
            .transformationController!
            .value,
        Matrix4.identity(),
      );
      await tester.pump(kDoubleTapTimeout);
    });
  }

  testWidgets(
    'C133 C158 the live download changes from cancel to the verified file',
    (tester) async {
      var cancelled = 0;
      final state = ValueNotifier<FlareMediaDownloadState?>(
        FlareMediaDownloadState(
          status: FlareMediaDownloadStatus.downloading,
          progressPct: 42,
          onCancel: () => cancelled++,
        ),
      );
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => FlareImagePreview.presentGallery(
                context,
                images: const [
                  FlareImageContent(url: 'https://example.invalid/photo'),
                ],
                downloadStateAt: (_) => state,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final cancel = find.bySemanticsLabel(
        const FlareStrings().mediaCancelSave,
      );
      await tester.tap(cancel);
      expect(cancelled, 1);
      state.value = FlareMediaDownloadState(
        status: FlareMediaDownloadStatus.done,
        fileName: flareLocalFileName(r'C:\saved\iris.png'),
      );
      await tester.pumpAndSettle();
      expect(cancel, findsNothing);
      // Viewer hides fileName while preserving download state fileName and helper.
      expect(find.text('iris.png'), findsNothing);
      expect(
        tester
            .widget<FlareImagePreview>(find.byType(FlareImagePreview))
            .fileName,
        'iris.png',
      );
      expect(flareLocalFileName('https://example.invalid/file?token'), isNull);
    },
  );

  const thumb = 'https://example.invalid/thumb';
  const first = FlareImageContent(
    url: 'https://example.invalid/remote?secret',
    thumbnailUrl: thumb,
    localPath: '/private/album/orchid.png',
  );
  const second = FlareImageContent(url: 'https://example.invalid/remote.png');

  Future<void> open(
    WidgetTester tester, {
    Future<FlareImageContent?> Function(int)? retry,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => FlareImagePreview.presentGallery(
              context,
              images: [
                retry == null
                    ? first
                    : const FlareImageContent(url: '', thumbnailUrl: thumb),
                second,
              ],
              retryImageAt: retry,
              authorAt: (_) => 'Ada',
              timeLabelAt: (_) => '12:34',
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
    'C133 desktop hides viewer fileName while keeping author and time',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      await open(tester);
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('12:34'), findsOneWidget);
      expect(find.text('orchid.png'), findsNothing);
      expect(find.textContaining('/private'), findsNothing);
      expect(
        tester
            .widget<FlareImagePreview>(find.byType(FlareImagePreview))
            .fileName,
        'orchid.png',
      );
      await tester.tap(find.bySemanticsLabel('下一张'));
      await tester.pump();
      expect(find.text('orchid.png'), findsNothing);
      expect(find.textContaining('remote'), findsNothing);
    },
  );

  testWidgets('C133 phone hides fileName, time, and thumbnail strip', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('12:34'), findsNothing);
    expect(find.text('orchid.png'), findsNothing);
    expect(find.textContaining('/private'), findsNothing);
    expect(find.byType(ListView), findsNothing);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('C136 rotating refits and paging resets the angle', (
    tester,
  ) async {
    await open(tester);
    final viewer = find.byType(InteractiveViewer);
    final transform = tester
        .widget<InteractiveViewer>(viewer)
        .transformationController!;
    await tester.tap(find.bySemanticsLabel('放大图片'));
    await tester.pump();
    expect(transform.value.getMaxScaleOnAxis(), greaterThan(1));
    await tester.tap(find.bySemanticsLabel('旋转 90°'));
    await tester.pump();
    expect(transform.value.isIdentity(), isTrue);
    int turns() => tester
        .widget<RotatedBox>(
          find.descendant(of: viewer, matching: find.byType(RotatedBox)).first,
        )
        .quarterTurns;
    expect(turns(), 1);
    await tester.drag(viewer, const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(turns(), 0);
  });

  testWidgets('C139 failed original retains a thumbnail and retry', (
    tester,
  ) async {
    final calls = <int>[];
    await open(
      tester,
      retry: (index) async {
        calls.add(index);
        return calls.length == 1 ? null : second;
      },
    );
    final retry = find.bySemanticsLabel('重试');
    expect(retry, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.image(const NetworkImage(thumb)),
      ),
      findsOneWidget,
    );
    await tester.tap(retry);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(find.text('图片加载失败'), findsOneWidget);
    await tester.tap(retry);
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();
    expect(calls, [0, 0]);
    expect(
      find.descendant(
        of: find.byType(InteractiveViewer),
        matching: find.image(NetworkImage(second.url)),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'phone failed original retry stays hit-testable for portrait and long aspect ratios',
    (tester) async {
      final viewports = <({
        String label,
        Size size,
        EdgeInsets padding,
        double width,
        double height,
      })>[
        (
          label: 'android-800x600-portrait-93x155',
          size: const Size(800, 600),
          padding: EdgeInsets.zero,
          width: 93,
          height: 155,
        ),
        (
          label: 'phone-390x844-long-900x2800',
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          width: 900,
          height: 2800,
        ),
        (
          label: 'phone-844x390-landscape-long-900x2800',
          size: const Size(844, 390),
          padding: const EdgeInsets.only(left: 47, right: 47, bottom: 21),
          width: 900,
          height: 2800,
        ),
      ];

      for (final vp in viewports) {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = vp.size;
        tester.view.padding = FakeViewPadding(
          left: vp.padding.left,
          top: vp.padding.top,
          right: vp.padding.right,
          bottom: vp.padding.bottom,
        );
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetPadding();
        });

        final calls = <int>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => FlareImagePreview.presentGallery(
                  context,
                  images: [
                    FlareImageContent(
                      url: '',
                      thumbnailUrl: thumb,
                      width: vp.width,
                      height: vp.height,
                    ),
                    second,
                  ],
                  retryImageAt: (index) async {
                    calls.add(index);
                    return second;
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final retry = find.bySemanticsLabel('重试');
        expect(retry.hitTestable(), findsOneWidget, reason: vp.label);
        expect(
          find.descendant(
            of: find.byType(InteractiveViewer),
            matching: find.image(const NetworkImage(thumb)),
          ),
          findsOneWidget,
          reason: vp.label,
        );
        final retryRect = tester.getRect(retry.hitTestable());
        final close = find.bySemanticsLabel('关闭预览');
        expect(close.hitTestable(), findsOneWidget, reason: vp.label);
        final closeRect = tester.getRect(close.hitTestable());
        expect(retryRect.top, greaterThanOrEqualTo(0), reason: vp.label);
        expect(retryRect.left, greaterThanOrEqualTo(0), reason: vp.label);
        expect(
          retryRect.bottom,
          lessThanOrEqualTo(vp.size.height),
          reason: vp.label,
        );
        expect(
          retryRect.right,
          lessThanOrEqualTo(vp.size.width),
          reason: vp.label,
        );
        expect(retryRect.overlaps(closeRect), isFalse, reason: vp.label);

        await tester.tap(retry.hitTestable());
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(calls, [0], reason: vp.label);
        expect(
          find.descendant(
            of: find.byType(InteractiveViewer),
            matching: find.image(NetworkImage(second.url)),
          ),
          findsOneWidget,
          reason: vp.label,
        );

        await tester.tap(close.hitTestable());
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'phone retry generation guard ignores stale long-image frames and accepts newer attempt',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetPadding();
      });

      const gen1Url = 'https://example.invalid/gen1-long.png';
      const gen2Url = 'https://example.invalid/gen2-long.png';
      const gen3Url = 'https://example.invalid/gen3-long.png';
      const thumbOkUrl = 'https://example.invalid/gen-thumb.png';

      final gen1 = _ManualImageStreamCompleter();
      final gen2 = _ManualImageStreamCompleter();
      final gen3 = _ManualImageStreamCompleter();
      final thumbCompleter = _ManualImageStreamCompleter();
      final handles = <ImageStreamCompleterHandle>[
        gen1.keepAlive(),
        gen2.keepAlive(),
        gen3.keepAlive(),
        thumbCompleter.keepAlive(),
      ];
      final cache = PaintingBinding.instance.imageCache;
      cache.clear();
      cache.putIfAbsent(const NetworkImage(gen1Url), () => gen1);
      cache.putIfAbsent(const NetworkImage(gen2Url), () => gen2);
      cache.putIfAbsent(const NetworkImage(gen3Url), () => gen3);
      cache.putIfAbsent(const NetworkImage(thumbOkUrl), () => thumbCompleter);

      final thumbImg = (await tester.runAsync(
        () => createTestImage(width: 24, height: 24),
      ))!;
      final longImg = (await tester.runAsync(
        () => createTestImage(width: 900, height: 2800),
      ))!;
      addTearDown(() {
        for (final h in handles) {
          h.dispose();
        }
        cache.clear();
        thumbImg.dispose();
        longImg.dispose();
      });
      thumbCompleter.emit(ImageInfo(image: thumbImg.clone()));

      final retryGate = Completer<FlareImageContent?>();
      var retryCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => FlareImagePreview.presentGallery(
                context,
                images: const [
                  FlareImageContent(
                    url: gen1Url,
                    thumbnailUrl: thumbOkUrl,
                    width: 900,
                    height: 2800,
                  ),
                ],
                retryImageAt: (_) {
                  retryCount++;
                  if (retryCount == 1) return retryGate.future;
                  return Future.value(
                    const FlareImageContent(
                      url: gen3Url,
                      thumbnailUrl: thumbOkUrl,
                      width: 900,
                      height: 2800,
                    ),
                  );
                },
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(FlareMotion.normal);

      // Gen 1 fails -> 299 thumbnail stays visible and retry is hit-testable.
      gen1.fail(StateError('gen1 503'));
      await tester.pump();
      await tester.pump();
      final retry = find.bySemanticsLabel('重试');
      expect(retry.hitTestable(), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );

      // Start retry (Gen 2 in-flight): stale Gen 1 long frame arrives late.
      await tester.tap(retry.hitTestable());
      await tester.pump(kDoubleTapTimeout);
      await tester.pump();
      expect(retryCount, 1);

      gen1.emit(ImageInfo(image: longImg.clone()));
      final staleFrame1 = ImageInfo(image: longImg.clone());
      gen1.replayStaleToSeenListeners(staleFrame1);
      staleFrame1.dispose();
      await tester.pump();
      await tester.pump();

      // Stale Gen 1 size must NOT wrap Gen 2 loading state in a long scroll box.
      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.image(const NetworkImage(thumbOkUrl)),
        ),
        findsOneWidget,
      );

      // Gen 2 resolves to gen2Url and fails; another stale Gen 1 callback fires.
      retryGate.complete(
        const FlareImageContent(
          url: gen2Url,
          thumbnailUrl: thumbOkUrl,
          width: 900,
          height: 2800,
        ),
      );
      await tester.pump();
      await tester.pump();
      gen2.fail(StateError('gen2 503'));
      await tester.pump();
      await tester.pump();

      final staleFrame2 = ImageInfo(image: longImg.clone());
      gen1.replayStaleToSeenListeners(staleFrame2);
      staleFrame2.dispose();
      await tester.pump();
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
      expect(retry.hitTestable(), findsOneWidget);
      final retryRect = tester.getRect(retry.hitTestable());
      final closeRect = tester.getRect(
        find.bySemanticsLabel('关闭预览').hitTestable(),
      );
      expect(retryRect.top, greaterThanOrEqualTo(0));
      expect(retryRect.bottom, lessThanOrEqualTo(844));
      expect(retryRect.overlaps(closeRect), isFalse);

      // Tap retry again (Gen 3) -> fresh Gen 3 long frame is accepted normally.
      await tester.tap(retry.hitTestable());
      await tester.pump(kDoubleTapTimeout);
      await tester.pump();
      expect(retryCount, 2);

      gen3.emit(ImageInfo(image: longImg.clone()));
      await tester.pump();
      await tester.pump();
      expect(find.text('图片加载失败'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byWidgetPredicate(
            (w) =>
                w is RawImage &&
                w.image?.width == 900 &&
                w.image?.height == 2800,
          ),
        ),
        findsOneWidget,
      );
    },
  );
}
