import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/voice_waveform.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';
import 'voice_test_support.dart';

void main() {
  const strings = FlareStrings();
  final mic = find.byTooltip(strings.composerVoice);
  final wave = find.byType(FlareVoiceWaveform);
  final hint = find.text('松开发送');
  final tip = find.text('按住说话，松开发送');
  final platform =
      TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher;
  late FakeCapture capture;
  late List<int> sends;

  setUp(() async {
    capture = FakeCapture();
    await installCapture(capture);
    sends = [];
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
  });

  void still(bool on) {
    platform.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: on,
    );
  }

  Future<void> mount(WidgetTester tester, {bool desktop = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(desktop ? 960 : 390, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Spacer(),
              FlareComposer(
                enableVoice: true,
                onVoiceSend: (_, ms) async {
                  sends.add(ms);
                  return true;
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  double alpha(WidgetTester tester, Finder of) =>
      tester
          .widgetList<Opacity>(
            find.ancestor(of: of, matching: find.byType(Opacity)),
          )
          .firstOrNull
          ?.opacity ??
      1;

  Future<TestGesture> hold(WidgetTester tester, {bool desktop = false}) async {
    final gesture = await tester.startGesture(
      tester.getCenter(mic),
      kind: desktop ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump();
    return gesture;
  }

  for (final desktop in [false, true]) {
    final variant = TargetPlatformVariant.only(
      desktop ? TargetPlatform.macOS : TargetPlatform.android,
    );
    testWidgets(
      'press changes the mic on down and releases on drift without recording',
      (tester) async {
        await mount(tester, desktop: desktop);
        final idle = strokeColor(tester, 'mic');
        final press = await tester.startGesture(
          tester.getCenter(mic),
          kind: desktop ? PointerDeviceKind.mouse : PointerDeviceKind.touch,
        );
        await tester.pump();
        expect(strokeColor(tester, 'mic'), FlareColors.light.primary);
        await tester.pump(const Duration(milliseconds: 279));
        expect(capture.permissionChecks, 0);
        await press.moveBy(const Offset(16, 0));
        await tester.pump();
        expect(strokeColor(tester, 'mic'), idle);
        await press.up();
        await tester.pumpAndSettle();
        expect(capture.starts, 0);
        expect(sends, isEmpty);
      },
      variant: variant,
    );

    testWidgets(
      'recording animates only after permission, with a stable anchor',
      (tester) async {
        await mount(tester, desktop: desktop);
        final press = await hold(tester, desktop: desktop);
        expect(capture.starts, 1);
        final start = tester.getCenter(wave);
        final firstHint = tester.getCenter(hint);
        expect(alpha(tester, wave), closeTo(.38, .001));
        final initialWidth = tester.getSize(wave).width;
        double width() =>
            tester.getTopRight(wave).dx - tester.getTopLeft(wave).dx;
        expect(width(), closeTo(initialWidth * .97, .01));
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(alpha(tester, wave), inExclusiveRange(.38, 1));
        expect(tester.getCenter(wave).dy, lessThan(start.dy));
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(alpha(tester, wave), 1);
        expect(width(), closeTo(initialWidth, .01));
        if (!desktop) {
          expect(start.dy - tester.getCenter(wave).dy, closeTo(10, .01));
          expect(firstHint.dy - tester.getCenter(hint).dy, lessThan(16));
        }
        await tester.pump(FlareMotion.normal - FlareMotion.fast);
        if (!desktop) {
          expect(firstHint.dy - tester.getCenter(hint).dy, closeTo(16, .01));
        }
        await press.up();
        await tester.pump();
        expect(wave, findsNothing);
        expect(sends, isEmpty);
        await waitFor(tester, () => capture.disposes == 1);
      },
      variant: variant,
    );
  }

  testWidgets(
    'tap hint rises five pixels and fades inside the original 1800 ms lifetime',
    (tester) async {
      await mount(tester);
      await tester.tap(mic);
      await tester.pump();
      final start = tester.getTopLeft(tip);
      expect(alpha(tester, tip), 0);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(alpha(tester, tip), inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 825));
      expect(alpha(tester, tip), 1);
      expect(tester.getTopLeft(tip).dy, start.dy - 5);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pump(const Duration(milliseconds: 750));
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(alpha(tester, tip), inExclusiveRange(0, 1));
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(tip, findsNothing);
      expect(capture.permissionChecks, 0);
    },
  );

  testWidgets(
    'switching to reduced motion settles a tip but preserves its deadline',
    (tester) async {
      await mount(tester);
      await tester.tap(mic);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      still(true);
      await tester.pump();
      expect(alpha(tester, tip), 1);
      final rest = tester.getCenter(tip);
      still(false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1779));
      expect(tester.getCenter(tip), rest);
      expect(alpha(tester, tip), 1);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tip, findsNothing);
      expect(capture.permissionChecks, 0);
    },
  );

  testWidgets(
    'dynamic reduce motion settles without replay and the clock still advances',
    (tester) async {
      await mount(tester);
      final press = await hold(tester);
      await tester.pump(const Duration(milliseconds: 35));
      expect(alpha(tester, wave), lessThan(1));
      still(true);
      await tester.pump();
      final rest = tester.getCenter(wave);
      expect(alpha(tester, wave), 1);
      capture.data.add(Uint8List(32000)..[1] = 100);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('0:01'), findsOneWidget);
      expect(tester.widget<FlareVoiceWaveform>(wave).levels, everyElement(0));
      still(false);
      await tester.pump();
      expect(tester.getCenter(wave), rest);
      expect(alpha(tester, wave), 1);
      await press.up();
      await waitFor(tester, () => capture.disposes == 1);
      expect(sends, [1000]);
    },
  );

  testWidgets(
    'real peaks do not rebuild the clock or the live hint within a second',
    (tester) async {
      await mount(tester);
      final press = await hold(tester);
      await tester.pump(FlareMotion.normal);
      final clock = tester.widget<Text>(find.text('0:00'));
      final result = tester.widget<Text>(hint);
      capture.data.add(Uint8List(3200)..[1] = 100);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<FlareVoiceWaveform>(wave).levels.last,
        greaterThan(.7),
      );
      expect(tester.widget<Text>(find.text('0:00')), same(clock));
      expect(tester.widget<Text>(hint), same(result));
      await press.up();
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  testWidgets(
    'cancellation freezes levels immediately and sliding back restores live PCM',
    (tester) async {
      await mount(tester);
      final press = await hold(tester);
      capture.data.add(Uint8List(9600)..[1] = 100);
      await tester.pump(const Duration(milliseconds: 100));
      await press.moveBy(const Offset(0, -81));
      await tester.pump();
      expect(find.text('松开取消'), findsOneWidget);
      expect(strokeGlyph('close'), findsNWidgets(2));
      expect(alpha(tester, wave), 1);
      final backgrounds = tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .map((box) => box.color);
      expect(backgrounds, contains(FlareColors.light.error));
      final frozen = tester.widget<FlareVoiceWaveform>(wave).levels;
      expect(frozen, contains(greaterThan(.7)));
      capture.data.add(Uint8List(3200)..[1] = 121);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<FlareVoiceWaveform>(wave).levels, frozen);
      await press.moveBy(const Offset(0, 1));
      await tester.pump();
      expect(backgrounds, contains(FlareColors.light.primary));
      expect(strokeGlyph('close'), findsNothing);
      expect(
        tester.widget<FlareVoiceWaveform>(wave).levels.last,
        greaterThan(.9),
      );
      expect(hint, findsOneWidget);
      await press.moveBy(const Offset(0, -1));
      await press.up();
      await tester.pump();
      expect(wave, findsNothing);
      await waitFor(tester, () => capture.disposes == 1);
      expect(sends, isEmpty);
    },
  );

  testWidgets(
    'interruption removes overlay now and fades in only the retained draft',
    (tester) async {
      await mount(tester);
      final press = await hold(tester);
      capture.data.add(Uint8List(32 * 500));
      await tester.pump(const Duration(milliseconds: 100));
      await press.cancel();
      await tester.pump();
      expect(hint, findsNothing);
      final draft = find.byType(FlareInlineVoice);
      expect(draft, findsOneWidget);
      expect(alpha(tester, draft), 0);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(alpha(tester, draft), inExclusiveRange(0, 1));
      still(true);
      await tester.pump();
      expect(alpha(tester, draft), 1);
      await waitFor(
        tester,
        () => find.byTooltip(strings.inlineVoiceResume).evaluate().isNotEmpty,
      );
      expect(capture.pauses, 1);
      expect(sends, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  testWidgets(
    'permission prompt has no bubble, and a late grant cannot animate a released hold',
    (tester) async {
      await mount(tester);
      capture.granted = false;
      capture.permission = Completer<bool>();
      final press = await hold(tester);
      await tester.pump(FlareMotion.normal);
      expect(wave, findsNothing);
      await press.up();
      capture.permission!.complete(true);
      await waitFor(tester, () => capture.disposes == 1);
      expect(wave, findsNothing);
      expect(capture.starts, 0);
      expect(sends, isEmpty);
    },
  );
}
