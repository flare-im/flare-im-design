import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'voice_test_support.dart';

const _strings = FlareStrings();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCapture capture;
  late Directory temp;
  late List<(String, String, int)> sent;
  Completer<bool>? pending;
  final mic = find.byTooltip(_strings.composerVoice);
  final resume = find.byTooltip(_strings.inlineVoiceResume);
  final send = find.byTooltip(_strings.send);

  setUp(() async {
    capture = FakeCapture();
    temp = await installCapture(capture);
    sent = [];
    pending = null;
  });

  Widget host({
    String chat = 'a',
    bool offline = false,
    bool accept = true,
    bool replying = false,
  }) => MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: FlareComposer(
          conversationKey: chat,
          enableVoice: true,
          sendBlocked: offline,
          replyTo: replying
              ? const FlareReplyTarget(
                  messageId: '1',
                  senderName: 'A',
                  summary: 'hello',
                )
              : null,
          onVoiceSend: (path, ms) async {
            sent.add((chat, path, ms));
            return pending == null ? accept : pending!.future;
          },
        ),
      ),
    ),
  );

  Future<void> audio(WidgetTester tester, int milliseconds) async {
    capture.data.add(Uint8List(32 * milliseconds));
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<TestGesture> hold(WidgetTester tester, {int ms = 250}) async {
    final gesture = await tester.startGesture(tester.getCenter(mic));
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump();
    if (ms > 0) await audio(tester, ms);
    return gesture;
  }

  Future<void> paused(WidgetTester tester) async {
    await waitFor(tester, () => resume.evaluate().isNotEmpty);
    expect(find.byTooltip(_strings.inlineVoicePreview), findsOneWidget);
    expect(sent, isEmpty);
  }

  testWidgets('250 ms of PCM sends once and accepted WAV stays with the host', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await hold(tester);
    await gesture.up();
    await waitFor(
      tester,
      () => sent.isNotEmpty && capture.disposes == capture.creates,
    );
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
    expect(sent.single.$3, 250);
    expect(File(sent.single.$2).lengthSync(), 8044);
  });

  testWidgets('249 ms after a long hold is still too short and cleans up', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await hold(tester, ms: 249);
    await tester.pump(const Duration(seconds: 3));
    await gesture.up();
    await settleIO(tester);
    expect(sent, isEmpty);
    expect(find.text('说话时间太短，未发送'), findsOneWidget);
    await waitFor(tester, () => capture.disposes == 1);
    expect(temp.listSync(), isEmpty);
  });

  testWidgets('offline while holding keeps a clip for manual send only', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await hold(tester, ms: 1000);
    await tester.pumpWidget(host(offline: true));
    expect(find.text('松开保留'), findsOneWidget);
    await gesture.up();
    await paused(tester);
    await tester.tap(send);
    await tester.pumpWidget(host());
    expect(sent, isEmpty);
    await tester.tap(send);
    await waitFor(
      tester,
      () => sent.isNotEmpty && capture.disposes == capture.creates,
    );
    expect(sent.single.$3, 1000);
  });

  for (final cancel in [false, true]) {
    testWidgets('last ten seconds and release race at 65s, cancel=$cancel', (
      tester,
    ) async {
      await tester.pumpWidget(host());
      final gesture = await hold(tester, ms: 55000);
      expect(find.textContaining('10 秒后自动发送'), findsOneWidget);
      await audio(tester, 9999);
      expect(find.textContaining('1 秒后自动发送'), findsOneWidget);
      if (cancel) await gesture.moveBy(const Offset(0, -81));
      await audio(tester, 80);
      await gesture.up();
      await waitFor(tester, () => capture.disposes == 1);
      await settleIO(tester);
      expect(sent.map((x) => x.$3), cancel ? isEmpty : [65000]);
      if (cancel) expect(temp.listSync(), isEmpty);
    });
  }

  testWidgets(
    'system touch cancel keeps a draft, confirmed discard deletes WAV',
    (tester) async {
      await tester.pumpWidget(host());
      final gesture = await hold(tester);
      await gesture.cancel();
      await paused(tester);
      expect(temp.listSync(), hasLength(1));
      await tester.tap(find.byTooltip(_strings.inlineVoiceDiscard));
      await tester.pump();
      expect(find.text(_strings.voiceDiscardConfirm), findsOneWidget);
      await tester.tap(find.text(_strings.inlineVoiceDiscard));
      await waitFor(
        tester,
        () => capture.disposes == 1 && temp.listSync().isEmpty,
      );
      expect(sent, isEmpty);
    },
  );

  testWidgets(
    'background and late up pause once, resume app never resumes capture',
    (tester) async {
      await tester.pumpWidget(host());
      final gesture = await hold(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await gesture.up();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await paused(tester);
      expect(capture.resumes, 0);
      expect(capture.pauses, 1);
      await tester.pumpWidget(const SizedBox());
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  testWidgets('conversation switch isolates interrupted PCM until returning', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    final gesture = await hold(tester, ms: 900);
    await tester.pumpWidget(host(chat: 'b'));
    await gesture.up();
    await settleIO(tester);
    expect(resume, findsNothing);
    expect(mic, findsOneWidget);
    expect(sent, isEmpty);
    await tester.pumpWidget(host());
    await paused(tester);
    await tester.tap(resume);
    await tester.pump();
    await audio(tester, 500);
    await tester.tap(find.byTooltip(_strings.inlineVoicePause));
    await paused(tester);
    await tester.tap(send);
    await waitFor(
      tester,
      () => sent.isNotEmpty && capture.disposes == capture.creates,
    );
    expect(sent.single.$1, 'a');
    expect(sent.single.$3, 1400);
  });

  testWidgets(
    'reply appearing while recording interrupts and cannot quote audio',
    (tester) async {
      await tester.pumpWidget(host());
      final gesture = await hold(tester);
      await tester.pumpWidget(host(replying: true));
      await gesture.up();
      await settleIO(tester);
      expect(sent, isEmpty);
      expect(resume, findsNothing);
      await tester.pumpWidget(host());
      await paused(tester);
      await tester.pumpWidget(const SizedBox());
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  testWidgets('granting the system permission ends this press', (tester) async {
    capture.granted = false;
    capture.permission = Completer<bool>();
    await tester.pumpWidget(host());
    final gesture = await hold(tester, ms: 0);
    expect(capture.permissionRequests, 1);
    capture.granted = true;
    capture.permission!.complete(true);
    await tester.pump();
    expect(capture.starts, 0);
    await gesture.up();
    await tester.pump();
    final again = await hold(tester);
    expect(capture.starts, 1);
    await again.up();
    await waitFor(
      tester,
      () => sent.isNotEmpty && capture.disposes == capture.creates,
    );
    expect(sent.single.$3, 250);
  });

  for (final key in [
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.space,
    null,
  ]) {
    testWidgets('hands-free via ${key?.keyLabel ?? "accessibility action"}', (
      tester,
    ) async {
      await tester.pumpWidget(host());
      if (key == null) {
        final node = tester.getSemantics(mic);
        node.owner!.performAction(node.id, SemanticsAction.tap);
      } else {
        final icon = find.byIcon(flareIconMap['mic']!);
        Focus.of(tester.element(icon)).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(key);
      }
      await tester.pump();
      await audio(tester, 500);
      expect(capture.starts, 1);
      expect(find.text('松开发送'), findsNothing);
      await tester.tap(find.byTooltip(_strings.inlineVoicePause));
      await paused(tester);
      await tester.tap(send);
      await waitFor(
        tester,
        () => sent.isNotEmpty && capture.disposes == capture.creates,
      );
      expect(sent.single.$3, 500);
    });
  }

  testWidgets(
    'manual send that finishes in another chat removes only its own draft',
    (tester) async {
      await tester.pumpWidget(host());
      await (await hold(tester)).cancel();
      await paused(tester);
      pending = Completer<bool>();
      await tester.tap(send);
      await waitFor(tester, () => sent.length == 1);
      await tester.pumpWidget(host(chat: 'b'));
      pending!.complete(true);
      await waitFor(tester, () => capture.disposes == 1);
      await tester.pumpWidget(host());
      expect(resume, findsNothing);
      expect(mic, findsOneWidget);
      expect(File(sent.single.$2).existsSync(), isTrue);
    },
  );

  testWidgets(
    'interrupting release during WAV creation keeps the clip without sending',
    (tester) async {
      await tester.pumpWidget(host());
      final gesture = await hold(tester);
      await gesture.up();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await paused(tester);
      await tester.pumpWidget(const SizedBox());
      await waitFor(
        tester,
        () => capture.disposes == 1 && temp.listSync().isEmpty,
      );
    },
  );

  testWidgets('hands-free pauses when focus leaves the composer', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    Focus.of(tester.element(find.byIcon(flareIconMap['mic']!))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await audio(tester, 500);
    await tester.pump();
    final focus = FocusManager.instance.primaryFocus!;
    expect(
      focus.context?.findAncestorWidgetOfExactType<FlareInlineVoice>(),
      isNotNull,
    );
    focus.unfocus();
    await tester.pump();
    await paused(tester);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('refusal allows retry with the same WAV, no second capture', (
    tester,
  ) async {
    await tester.pumpWidget(host(accept: false));
    await (await hold(tester, ms: 750)).up();
    await waitFor(tester, () => resume.evaluate().isNotEmpty);
    expect(sent.single.$3, 750);
    expect(File(sent.single.$2).existsSync(), isTrue);
    await tester.pumpWidget(host());
    await tester.tap(send);
    await waitFor(tester, () => capture.disposes == 1);
    expect(sent.length, 2);
    expect(sent.last, sent.first);
    expect(capture.starts, 1);
  });

  testWidgets('late permission after release never starts audio', (
    tester,
  ) async {
    capture.granted = false;
    capture.permission = Completer<bool>();
    await tester.pumpWidget(host());
    final press = await hold(tester, ms: 0);
    expect(capture.permissionRequests, 1);
    await press.up();
    capture.permission!.complete(true);
    await waitFor(tester, () => capture.disposes == 1);
    expect(capture.starts, 0);
    expect(sent, isEmpty);
    expect(find.text('说话时间太短，未发送'), findsNothing);
    expect(mic, findsOneWidget);
  });
}
