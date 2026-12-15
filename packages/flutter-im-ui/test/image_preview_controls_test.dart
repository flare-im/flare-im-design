import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      expect(find.text('iris.png'), findsOneWidget);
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

  testWidgets('C133 names only the current trusted file', (tester) async {
    await open(tester);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('12:34'), findsOneWidget);
    expect(find.text('orchid.png'), findsOneWidget);
    expect(find.textContaining('/private'), findsNothing);
    await tester.tap(find.bySemanticsLabel('下一张'));
    await tester.pump();
    expect(find.text('orchid.png'), findsNothing);
    expect(find.textContaining('remote'), findsNothing);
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
}
