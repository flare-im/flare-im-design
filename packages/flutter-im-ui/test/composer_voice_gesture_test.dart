import 'package:extended_text_field/extended_text_field.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'voice_test_support.dart';

void main() {
  const strings = FlareStrings();
  final mic = find.byTooltip(strings.composerVoice);
  final editor = find.byType(ExtendedTextField);
  late FakeCapture capture;
  late FocusNode focus;
  late TextEditingController draft;
  late int submissions;

  setUp(() async {
    capture = FakeCapture();
    await installCapture(capture);
    submissions = 0;
    focus = FocusNode();
    draft = TextEditingController(text: 'draft');
    addTearDown(focus.dispose);
    addTearDown(draft.dispose);
  });

  Future<void> mount(
    WidgetTester tester, {
    bool editing = false,
    bool replying = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(
      defaultTargetPlatform == TargetPlatform.macOS ? 1024 : 390,
      800,
    );
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareComposer(
              controller: draft,
              focusNode: focus,
              enableVoice: true,
              onVoiceSend: (_, _) async {
                submissions++;
                return true;
              },
              editing: editing,
              replyTo: replying
                  ? const FlareReplyTarget(senderName: 'Ann', summary: 'Hi')
                  : null,
              capabilities: const FlareComposerCapabilities(
                availableActionIds: {'voice'},
              ),
              onAction: (_) => fail('Voice belongs to the composer'),
            ),
          ),
        ),
      ),
    );
  }

  void expectNoRecording() {
    expect(submissions, 0);
    expect(capture.permissionChecks, 0);
    expect(capture.starts, 0);
    expect(editor, findsOneWidget);
  }

  for (final phone in [true, false]) {
    final platform = phone ? TargetPlatform.android : TargetPlatform.macOS;
    final variant = TargetPlatformVariant.only(platform);
    final kind = phone ? PointerDeviceKind.touch : PointerDeviceKind.mouse;
    final tip = find.text(phone ? '按住说话，松开发送' : '按住鼠标左键说话');
    final threshold = phone ? 80.0 : 48.0;

    testWidgets('tap preserves focus and draft until typing', (tester) async {
      await mount(tester);
      await tester.tap(editor);
      await tester.pump();
      final original = draft.value;
      await tester.tap(mic, kind: kind);
      await tester.pump();
      expect(tip, findsOneWidget);
      expect(
        tester.getBottomLeft(tip).dy,
        lessThan(tester.getTopLeft(find.byType(FlareComposer)).dy),
      );
      expect(focus.hasFocus, isTrue);
      expect(draft.value, original);
      expectNoRecording();
      await tester.pump(const Duration(milliseconds: 1799));
      expect(tip, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tip, findsNothing);

      await tester.tap(mic, kind: kind);
      await tester.pump();
      expect(tip, findsOneWidget);
      final press = await tester.startGesture(
        tester.getCenter(mic),
        kind: kind,
      );
      await tester.pump();
      expect(tip, findsNothing);
      await press.up();
      await tester.pump();
      expect(tip, findsOneWidget);
      tester.testTextInput.enterText('draft!');
      await tester.pump();
      expect(draft.text, 'draft!');
      expect(tip, findsNothing);
      expectNoRecording();
    }, variant: variant);

    testWidgets('voice action closes + and points to the mic', (tester) async {
      await mount(tester);
      await tester.tap(find.byTooltip(strings.composerMore), kind: kind);
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.composerVoiceInput), kind: kind);
      await tester.pumpAndSettle();
      expect(find.byType(FlareComposerActionPanel), findsNothing);
      expect(mic, findsOneWidget);
      expect(tip, findsOneWidget);
      expectNoRecording();
    }, variant: variant);

    testWidgets('hold 280 ms, cross and return, release to cancel', (
      tester,
    ) async {
      await mount(tester);
      final origin = tester.getCenter(mic);
      final press = await tester.startGesture(origin, kind: kind);
      await tester.pump(const Duration(milliseconds: 279));
      expectNoRecording();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(capture.starts, 1);
      expect(find.text('松开发送'), findsOneWidget);
      if (phone) {
        expect(
          tester.getBottomLeft(find.text('松开发送')).dy,
          lessThan(tester.getTopLeft(find.byType(FlareComposer)).dy),
        );
      }
      expect(find.textContaining(phone ? '上滑取消' : '上移取消'), findsOneWidget);
      expect(find.byTooltip(strings.inlineVoicePause), findsNothing);

      Future<void> moveUp(double distance) async {
        await press.moveTo(origin - Offset(0, distance));
        await tester.pump();
      }

      capture.data.add(Uint8List(16000));
      await moveUp(threshold);
      expect(find.text('松开发送'), findsOneWidget);
      await moveUp(threshold + 1);
      expect(find.text('松开取消'), findsOneWidget);
      expect(find.textContaining(phone ? '滑回继续录音' : '移回继续录音'), findsOneWidget);
      await moveUp(threshold);
      expect(find.text('松开取消'), findsNothing);
      expect(find.text('松开发送'), findsOneWidget);
      expect(capture.starts, 1);
      expect(capture.pauses, 0);
      await moveUp(threshold + 1);
      await press.up();
      await tester.pump();
      expect(find.text('松开取消'), findsNothing);
      expect(find.byTooltip(strings.inlineVoiceResume), findsNothing);
      expect(editor, findsOneWidget);
      await waitFor(tester, () => capture.disposes == 1);
      expect(capture.stops, 1);
      expect(submissions, 0);
    }, variant: variant);
  }

  testWidgets('drift beyond 15 px before hold suppresses tap and hold', (
    tester,
  ) async {
    await mount(tester);
    final press = await tester.startGesture(tester.getCenter(mic));
    await press.moveBy(const Offset(16, 0));
    await press.moveBy(const Offset(-16, 0));
    await tester.pump(const Duration(milliseconds: 280));
    await press.up();
    await tester.pump();
    expectNoRecording();
    expect(find.text('按住说话，松开发送'), findsNothing);
  });

  testWidgets(
    'right click is ignored and Escape cancels a left hold',
    (tester) async {
      await mount(tester);
      final point = tester.getCenter(mic);
      final right = await tester.startGesture(
        point,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pump(const Duration(milliseconds: 280));
      await right.up();
      await tester.pump();
      expectNoRecording();
      expect(find.text('按住鼠标左键说话'), findsNothing);

      final left = await tester.startGesture(
        point,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 280));
      await tester.pump();
      expect(capture.starts, 1);
      capture.data.add(Uint8List(16000));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await waitFor(tester, () => capture.disposes == 1);
      expect(capture.stops, 1);
      expect(find.text('松开发送'), findsNothing);
      await left.up();
      await tester.pump();
      expect(capture.stops, 1);
      expect(editor, findsOneWidget);
      expect(submissions, 0);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final editing in [true, false]) {
    testWidgets('finish ${editing ? 'editing' : 'replying'} before voice', (
      tester,
    ) async {
      await mount(tester, editing: editing, replying: !editing);
      final press = await tester.startGesture(tester.getCenter(mic));
      await tester.pump(const Duration(milliseconds: 280));
      await press.up();
      await tester.pump();
      expect(find.text('请先完成当前编辑或回复'), findsOneWidget);
      expectNoRecording();
      expect(draft.text, 'draft');
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets(
      'mic semantics include the full voice target',
      (tester) async {
        await mount(tester);
        final rect = tester.getSemantics(mic).rect;
        final target = platform == TargetPlatform.android ? 48 : 44;
        expect(rect.width, greaterThanOrEqualTo(target));
        expect(rect.height, greaterThanOrEqualTo(target));
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'English large text, reduced motion and dark mode fit a narrow phone',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(2),
              disableAnimations: true,
            ),
            child: FlareStringsScope(
              strings: flareStringsEnglish,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: FlareComposer(
                    enableVoice: true,
                    onVoiceSend: (_, _) async => false,
                    actions: FlareComposerActionPanel.defaultActions,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final finder = find.byTooltip(flareStringsEnglish.composerVoice);
      final press = await tester.startGesture(tester.getCenter(finder));
      await tester.pump(const Duration(milliseconds: 280));
      await tester.pump();
      capture.data.add(Uint8List(56000 * 32));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Release to send'), findsOneWidget);
      expect(find.textContaining('Sending in 9s'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await press.cancel();
      final discard = find.byTooltip(flareStringsEnglish.inlineVoiceDiscard);
      await waitFor(tester, () => discard.evaluate().isNotEmpty);
      expect(tester.takeException(), isNull);
      await tester.tap(discard);
      await tester.pump();
      expect(
        find.text(flareStringsEnglish.voiceDiscardConfirm),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await waitFor(tester, () => capture.disposes == 1);
    },
  );
}
