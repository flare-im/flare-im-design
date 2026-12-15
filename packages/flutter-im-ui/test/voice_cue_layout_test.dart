import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';
import 'voice_test_support.dart';

void main() {
  final mic = find.byTooltip(const FlareStrings().composerVoice);
  final orb = find
      .ancestor(of: find.text('0:00'), matching: find.byType(DecoratedBox))
      .first;
  final floor = find.byKey(const ValueKey('voice-floor'));
  final grip = find.byKey(const ValueKey('voice-grip'));
  final cue = find.byKey(const ValueKey('voice-cue'));
  final result = find.text('松开发送');

  late FakeCapture capture;
  setUp(() async {
    capture = FakeCapture();
    await installCapture(capture);
  });

  Future<TestGesture> hold(
    WidgetTester tester,
    Size size, {
    bool mouse = false,
    bool reduced = false,
    double inset = 0,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(size.width + inset, size.height);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Padding(
          padding: EdgeInsets.only(left: inset),
          child: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(
                size: size,
                highContrast: reduced,
                disableAnimations: reduced,
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FlareComposer(
                  enableVoice: true,
                  onVoiceSend: (_, _) async => true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final press = await tester.startGesture(
      tester.getCenter(mic),
      kind: mouse ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump();
    expect(result, findsOneWidget);
    if (!reduced) await tester.pump(FlareMotion.normal);
    return press;
  }

  void expectLine(WidgetTester tester, Finder label, Finder action, double x) {
    final a = tester.getRect(label);
    final b = tester.getRect(action);
    expect(a.center.dy, closeTo(b.center.dy, 1));
    expect(a.expandToInclude(b).center.dx, closeTo(x, 1));
    expect(a.right, lessThan(b.left));
  }

  Color? fill(WidgetTester tester, Finder target) =>
      (tester.widget<DecoratedBox>(target).decoration as BoxDecoration).color;

  for (final width in [390.0, 1280.0]) {
    testWidgets('touch covers the pane and centres both rows at $width', (
      tester,
    ) async {
      final press = await hold(tester, Size(width, 800));
      final rect = tester.getRect(orb);
      expect(rect.center.dx, closeTo(width / 2, 1));
      expect(rect.size, const Size(246, 68));
      expect(tester.getRect(cue), Rect.fromLTWH(0, 0, width, 800));
      expect(
        find.ancestor(of: cue, matching: find.byType(BackdropFilter)),
        findsOneWidget,
      );
      final base = tester.getRect(floor);
      expect(base.width, width);
      expect(base.bottom, 800);
      expect(
        base.top,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(FlareComposer)).dy),
      );
      expect(base.top - rect.bottom, 28);
      expectLine(tester, result, find.textContaining('上滑取消'), width / 2);
      expect(tester.widget<Text>(result).style!.fontSize, 17);
      expect(
        tester.widget<Text>(find.textContaining('上滑取消')).style!.fontSize,
        15,
      );
      expect(tester.getSize(grip), const Size.square(52));
      expect(tester.getCenter(grip).dx, width / 2);
      expect(
        find.descendant(of: grip, matching: strokeGlyph('mic')),
        findsOneWidget,
      );
      expect(fill(tester, orb), FlareColors.light.primary);
      final tint = fill(tester, grip);
      await press.moveBy(const Offset(0, -81));
      await tester.pump();
      expect(tester.getRect(orb), rect);
      expect(fill(tester, orb), FlareColors.light.error);
      expect(fill(tester, grip), isNot(tint));
      expect(
        find.descendant(of: grip, matching: strokeGlyph('close')),
        findsOneWidget,
      );
      expectLine(
        tester,
        find.text('松开取消'),
        find.textContaining('↓ 滑回继续录音'),
        width / 2,
      );
      await press.up();
      await tester.pump();
      await waitFor(tester, () => capture.disposes == 1);
      expect(cue, findsNothing);
    });
  }

  testWidgets('an open keyboard shortens the visible pane to 320', (
    tester,
  ) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 480);
    final press = await hold(tester, const Size(390, 800));
    expect(tester.getBottomLeft(find.byType(FlareComposer)).dy, 320);
    expect(tester.getRect(cue), const Rect.fromLTWH(0, 0, 390, 320));
    expect(tester.getBottomLeft(floor).dy, 320);
    expect(grip, findsNothing);
    await press.up();
    await tester.pump();
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('320 high split chat fits a compact row without the grip', (
    tester,
  ) async {
    final press = await hold(tester, const Size(340, 320), inset: 100);
    expect(tester.getRect(cue), const Rect.fromLTWH(100, 0, 340, 320));
    expect(tester.getSize(orb).width, closeTo(246, .01));
    expect(tester.getSize(orb).height, 54);
    expect(tester.getTopLeft(floor).dy - tester.getBottomLeft(orb).dy, 16);
    expect(grip, findsNothing);
    expectLine(tester, result, find.textContaining('上滑取消'), 270);
    await press.up();
    await tester.pump();
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets(
    'opaque, reduced motion cue starts at final geometry without blur',
    (tester) async {
      final press = await hold(tester, const Size(390, 321), reduced: true);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(fill(tester, cue), FlareColors.light.bgSecondary);
      final initial = tester.getRect(orb);
      final base = tester.getRect(floor);
      expect(grip, findsOneWidget);
      expect(initial.width, 246);
      await tester.pump(FlareMotion.normal);
      expect(tester.getRect(orb), initial);
      expect(tester.getRect(floor), base);
      await press.up();
      await tester.pump();
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  testWidgets(
    'mouse holds both lines above the mic without a floor',
    (tester) async {
      final press = await hold(tester, const Size(1280, 800), mouse: true);
      final rect = tester.getRect(orb);
      expect(rect.width, 226);
      expect(tester.getTopLeft(mic).dy - rect.bottom, closeTo(10, 1));
      expect(rect.center.dx, closeTo(tester.getCenter(mic).dx, 1));
      expect(rect.contains(tester.getCenter(result)), isTrue);
      expectLine(tester, result, find.textContaining('上移取消'), rect.center.dx);
      expect(tester.widget<Text>(result).style!.fontSize, 13);
      expect(tester.widget<Text>(find.text('0:00')).style!.fontSize, 15);
      expect(floor, findsNothing);
      expect(grip, findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      await press.moveBy(const Offset(0, -49));
      await tester.pump();
      expect(fill(tester, orb), FlareColors.light.error);
      expect(find.textContaining('↓ 移回继续录音'), findsOneWidget);
      expect(strokeGlyph("mic"), findsOneWidget);
      expect(strokeGlyph("close"), findsNothing);
      await press.up();
      await tester.pump();
      await waitFor(tester, () => capture.disposes == 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
