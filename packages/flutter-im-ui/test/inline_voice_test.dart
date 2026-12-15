import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/media_source.dart';
import 'package:flare_im_design/src/components/voice_waveform.dart';
import 'package:record_platform_interface/record_platform_interface.dart';
import 'package:video_player/video_player.dart';

class _PreviewPlayer extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  _PreviewPlayer()
    : super(const VideoPlayerValue(duration: Duration(seconds: 8)));

  final seeks = <Duration>[];
  bool failSeek = false;
  @override
  Future<void> initialize() async =>
      value = value.copyWith(isInitialized: true);
  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);
  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);
  @override
  Future<void> seekTo(Duration position) async {
    if (failSeek) throw StateError('seek');
    seeks.add(position);
    value = value.copyWith(position: position);
  }

  @override
  Future<void> dispose() async => super.dispose();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCapture extends RecordPlatform {
  final data = StreamController<Uint8List>.broadcast();
  int starts = 0, pauses = 0, resumes = 0, stops = 0, disposes = 0;
  Completer<bool>? permission;
  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async =>
      permission == null ? true : permission!.future;
  @override
  Future<Stream<Uint8List>> startStream(String id, RecordConfig config) async {
    starts++;
    return data.stream;
  }

  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
  @override
  Future<void> pause(String id) async {
    pauses++;
  }

  @override
  Future<void> resume(String id) async {
    resumes++;
  }

  @override
  Future<String?> stop(String id) async {
    stops++;
    return null;
  }

  @override
  Future<void> dispose(String id) async {
    disposes++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _strings = FlareStrings();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeCapture capture;
  late Directory temp;
  setUp(() async {
    capture = FakeCapture();
    RecordPlatform.instance = capture;
    temp = await Directory.systemTemp.createTemp('flare-voice-test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => temp.path,
        );
  });
  tearDown(() async {
    await capture.data.close();
    if (await temp.exists()) await temp.delete(recursive: true);
  });
  Future<void> settleIO(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });
    await tester.pump();
  }

  Future<void> waitFor(
    WidgetTester tester,
    bool Function() done, {
    int tries = 100,
  }) async {
    for (var i = 0; i < tries && !done(); i++) {
      await settleIO(tester);
    }
    expect(
      done(),
      isTrue,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .join(' | '),
    );
  }

  testWidgets(
    'pause/resume preserves PCM and failed send keeps a retryable WAV',
    (tester) async {
      var attempts = 0, keyboard = 0;
      String? path;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: FlareInlineVoice(
                onKeyboard: () {
                  keyboard++;
                },
                onSend: (p, duration) async {
                  path = p;
                  expect(duration, 2000);
                  attempts++;
                  return attempts > 1;
                },
              ),
            ),
          ),
        ),
      );
      expect(capture.starts, 0);
      await tester.tap(find.byTooltip(_strings.inlineVoiceStart));
      await tester.pump();
      await settleIO(tester);
      capture.data.add(Uint8List(32000));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byTooltip(_strings.inlineVoicePause));
      await waitFor(
        tester,
        () => find.byTooltip(_strings.inlineVoiceResume).evaluate().isNotEmpty,
      );
      expect(capture.pauses, 1);
      expect(
        find.byTooltip(_strings.inlineVoiceResume),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(" | "),
      );
      await tester.tap(find.byTooltip(_strings.inlineVoiceResume));
      await tester.pump();
      await settleIO(tester);
      capture.data.add(Uint8List(32000));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byTooltip(_strings.inlineVoicePause));
      await waitFor(
        tester,
        () => find.byTooltip(_strings.inlineVoiceResume).evaluate().isNotEmpty,
      );
      await tester.tap(find.byTooltip(_strings.send));
      await settleIO(tester);
      expect(attempts, 1);
      expect(keyboard, 0);
      // The failure is said in the strings table's words, without an
      // exception type in front of them.
      expect(find.text(_strings.inlineVoiceComposerSendFailed), findsOneWidget);
      final bytes = await tester.runAsync(() => File(path!).readAsBytes());
      expect(bytes!.length, 64044);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(ByteData.sublistView(bytes).getUint32(40, Endian.little), 64000);
      await tester.tap(find.byTooltip(_strings.send));
      await settleIO(tester);
      await waitFor(tester, () => keyboard == 1);
      expect(attempts, 2);
      expect(keyboard, 1);
      await tester.pumpWidget(const SizedBox());
      await waitFor(tester, () => capture.disposes == 1);
    },
  );
  testWidgets(
    'keyboard cancels a pending microphone request without starting capture',
    (tester) async {
      capture.permission = Completer<bool>();
      var keyboard = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareInlineVoice(
              onKeyboard: () {
                keyboard++;
              },
              onSend: (_, _) async => true,
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip(_strings.inlineVoiceStart));
      await tester.pump();
      await tester.tap(find.byTooltip(_strings.inlineVoiceKeyboard));
      await tester.pump();
      capture.permission!.complete(true);
      await tester.pump(const Duration(seconds: 1));
      await settleIO(tester);
      await waitFor(tester, () => keyboard == 1);
      expect(capture.starts, 0);
      expect(keyboard, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  Widget bar({
    required Future<bool> Function(String path, int durationMs) onSend,
    VoidCallback? onKeyboard,
  }) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 390,
        child: FlareInlineVoice(
          onKeyboard: onKeyboard ?? () {},
          onSend: onSend,
        ),
      ),
    ),
  );

  Future<void> record(WidgetTester tester, int bytes) async {
    await tester.tap(find.byTooltip(_strings.inlineVoiceStart));
    await tester.pump();
    await settleIO(tester);
    capture.data.add(Uint8List(bytes));
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> pause(WidgetTester tester) async {
    await tester.tap(find.byTooltip(_strings.inlineVoicePause));
    await waitFor(
      tester,
      () => find.byTooltip(_strings.inlineVoiceResume).evaluate().isNotEmpty,
    );
  }

  Future<_PreviewPlayer> preview(WidgetTester tester) async {
    final player = _PreviewPlayer();
    final original = flareMediaPlayerFactory;
    addTearDown(() => flareMediaPlayerFactory = original);
    flareMediaPlayerFactory = (source) {
      expect(source.scheme, 'file');
      expect(source.toFilePath(), startsWith(temp.path));
      return player;
    };
    await tester.pumpWidget(bar(onSend: (_, _) async => true));
    await record(tester, 8 * 32000);
    await pause(tester);
    return player;
  }

  testWidgets('X069 live PCM peaks, silence and duration freeze while paused', (
    tester,
  ) async {
    List<double> levels() => tester
        .widget<FlareVoiceWaveform>(find.byType(FlareVoiceWaveform))
        .levels;
    await tester.pumpWidget(bar(onSend: (_, _) async => true));
    await record(tester, 32000);
    expect(levels(), everyElement(0.0));
    expect(find.text('0:01'), findsOneWidget);
    // Split the negative full-scale sample across two stream events.
    capture.data.add(Uint8List.fromList([0]));
    capture.data.add(Uint8List(6399)..[0] = 128);
    await tester.pump(const Duration(milliseconds: 200));
    expect(levels(), contains(1.0));
    await pause(tester);
    final paused = levels().toList();
    expect(paused, contains(1.0));
    capture.data.add(Uint8List(32000));
    await tester.pump(const Duration(seconds: 1));
    expect(levels(), paused);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('X073 dragging before playback clamps to zero without playing', (
    tester,
  ) async {
    final player = await preview(tester);
    final wave = find.byType(FlareVoiceWaveform);
    final drag = await tester.startGesture(tester.getCenter(wave));
    await drag.moveBy(const Offset(-45, 0));
    await drag.moveBy(const Offset(-600, 0));
    await tester.pump();
    expect(player.seeks, isEmpty);
    await drag.up();
    await tester.pump();
    expect(player.seeks.single, Duration.zero);
    expect(player.value.isPlaying, isFalse);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('a narrow preview fits both clocks with large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      FlareStringsScope(
        strings: flareStringsEnglish,
        child: MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 320,
                child: FlareInlineVoice(
                  onKeyboard: () {},
                  onSend: (_, _) async => true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip(flareStringsEnglish.inlineVoiceStart));
    await waitFor(tester, () => capture.starts == 1);
    capture.data.add(Uint8List(8 * 32000));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byTooltip(flareStringsEnglish.inlineVoicePause));
    final slider = find.bySemanticsLabel('Preview position');
    await waitFor(tester, () => slider.evaluate().isNotEmpty);
    expect(
      tester.getSemantics(slider).value,
      '0:00.0 played, 0:08.0 remaining',
    );
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('0:08'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('tapping focuses the preview and a failed seek can be retried', (
    tester,
  ) async {
    final player = await preview(tester);
    await tester.tap(find.byType(FlareVoiceWaveform));
    await tester.pump();
    player.failSeek = true;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text(_strings.voicePlaybackFailed), findsOneWidget);
    final retry = _PreviewPlayer();
    flareMediaPlayerFactory = (_) => retry;
    await tester.tap(find.byTooltip(_strings.inlineVoicePreview));
    await tester.pump();
    expect(retry.value.isPlaying, isTrue);
    expect(find.text(_strings.voicePlaybackFailed), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('preview clocks follow playback, pause and completion', (
    tester,
  ) async {
    final player = await preview(tester);
    final toggle = find.byTooltip(_strings.inlineVoicePreview);
    await tester.tap(toggle);
    await tester.pump();
    expect(player.value.isPlaying, isTrue);
    player.value = player.value.copyWith(position: const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('0:03'), findsOneWidget);
    expect(find.text('0:05'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pump();
    expect(player.value.isPlaying, isFalse);
    expect(find.text('0:03'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pump();
    player.value = player.value.copyWith(
      position: player.value.duration,
      isPlaying: false,
      isCompleted: true,
    );
    await tester.pump();
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('0:08'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('preview arrows seek by tenths and announce both times', (
    tester,
  ) async {
    final player = await preview(tester);
    final slider = find.bySemanticsLabel(_strings.voicePreviewPosition);
    expect(slider, findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(player.seeks.single, const Duration(milliseconds: 100));
    expect(player.value.isPlaying, isFalse);
    expect(tester.getSemantics(slider).value, '已播放 0:00.1，剩余 0:07.9');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(player.seeks.last, Duration.zero);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(player.seeks.last, Duration.zero);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('preview drag seeks on release and clamps while playing', (
    tester,
  ) async {
    final player = await preview(tester);
    final wave = find.byType(FlareVoiceWaveform);
    expect(wave, findsOneWidget);
    await tester.tap(wave);
    await tester.pump();
    expect(player.seeks.single, const Duration(seconds: 4));
    expect(player.value.isPlaying, isFalse);
    await tester.tap(find.byTooltip(_strings.inlineVoicePreview));
    await tester.pump();
    expect(player.value.position, const Duration(seconds: 4));
    expect(player.value.isPlaying, isTrue);
    final drag = await tester.startGesture(tester.getCenter(wave));
    await drag.moveBy(const Offset(40, 0));
    await drag.moveBy(const Offset(400, 0));
    await tester.pump();
    expect(player.seeks, hasLength(1));
    await drag.up();
    await tester.pump();
    expect(player.seeks.last, const Duration(seconds: 8));
    expect(player.value.isPlaying, isTrue);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('a rejected recording at the limit hides only resume', (
    tester,
  ) async {
    var rejected = false;
    await tester.pumpWidget(
      bar(
        onSend: (_, _) async {
          rejected = true;
          return false;
        },
      ),
    );
    await record(tester, FlareInlineVoice.limitSeconds * 32000);
    await waitFor(tester, () => rejected);
    expect(find.byTooltip(_strings.inlineVoiceResume), findsNothing);
    for (final label in [
      _strings.inlineVoicePreview,
      _strings.inlineVoiceDiscard,
      _strings.send,
    ]) {
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) => widget is IconButton && widget.tooltip == label,
              ),
            )
            .onPressed,
        isNotNull,
      );
    }
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('at rest it says how long a recording may be; the time reads '
      'm:ss', (tester) async {
    await tester.pumpWidget(bar(onSend: (_, _) async => true));
    expect(find.text('最长 65 秒'), findsOneWidget);
    await record(tester, 64000);
    expect(find.text('最长 65 秒'), findsNothing);
    expect(find.text('0:02'), findsOneWidget);
    await pause(tester);
    expect(find.text('0:02'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('discard and the keyboard key ask in place before the '
      'recording goes', (tester) async {
    var keyboard = 0;
    await tester.pumpWidget(
      bar(onSend: (_, _) async => true, onKeyboard: () => keyboard++),
    );
    await record(tester, 32000);
    // Asked while recording: it pauses first.
    await tester.tap(find.byTooltip(_strings.inlineVoiceDiscard));
    await waitFor(
      tester,
      () => find.text(_strings.voiceDiscardConfirm).evaluate().isNotEmpty,
    );
    expect(capture.pauses, 1);
    await tester.tap(find.text(_strings.cancel));
    await tester.pump();
    // Kept: still paused, ready to send.
    expect(find.text(_strings.voiceDiscardConfirm), findsNothing);
    expect(find.byTooltip(_strings.send), findsOneWidget);
    final path = Directory(temp.path).listSync().single.path;

    await tester.tap(find.byTooltip(_strings.inlineVoiceKeyboard));
    await tester.pump();
    expect(find.text(_strings.voiceDiscardConfirm), findsOneWidget);
    expect(keyboard, 0);
    await tester.tap(find.text(_strings.inlineVoiceDiscard));
    await waitFor(tester, () => keyboard == 1);
    await tester.pump();
    expect(await tester.runAsync(() => File(path).exists()), isFalse);
    expect(find.text('最长 65 秒'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets('a recording under a quarter second says so and cannot be sent', (
    tester,
  ) async {
    var sends = 0;
    await tester.pumpWidget(
      bar(
        onSend: (_, _) async {
          sends++;
          return true;
        },
      ),
    );
    await record(tester, 3200);
    await pause(tester);
    expect(find.text(_strings.voiceTooShort), findsOneWidget);
    await tester.tap(find.byTooltip(_strings.send));
    await settleIO(tester);
    expect(sends, 0);
    // Recording on makes it long enough.
    await tester.tap(find.byTooltip(_strings.inlineVoiceResume));
    await tester.pump();
    await settleIO(tester);
    capture.data.add(Uint8List(32000));
    await tester.pump(const Duration(milliseconds: 200));
    await pause(tester);
    expect(find.text(_strings.voiceTooShort), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });

  testWidgets(
    'composer keeps a clip offline at the limit and blocks manual send',
    (tester) async {
      const reason = '离线时录音会保留，恢复连接后可发送';
      final sent = <int>[];
      Widget host(bool blocked) => MaterialApp(
        home: Scaffold(
          body: FlareComposer(
            enableVoice: true,
            sendBlocked: blocked,
            onVoiceSend: (_, duration) async {
              sent.add(duration);
              return true;
            },
          ),
        ),
      );
      await tester.pumpWidget(host(false));
      await tester.tap(find.byIcon(flareIconMap['mic']!));
      await tester.pump();
      await record(tester, 32000);
      await tester.pumpWidget(host(true));
      expect(find.text(reason), findsOneWidget);
      expect(find.text(_strings.presenceOffline), findsNothing);
      capture.data.add(Uint8List((FlareInlineVoice.limitSeconds - 1) * 32000));
      await waitFor(
        tester,
        () => find.byTooltip(_strings.send).evaluate().isNotEmpty,
      );
      expect(find.text(reason), findsOneWidget);
      expect(
        tester.getSemantics(find.byTooltip(_strings.send)),
        isSemantics(isEnabled: false, hasTapAction: false, hint: reason),
      );
      await tester.tap(find.byTooltip(_strings.send));
      await settleIO(tester);
      expect(sent, isEmpty);
      await tester.pumpWidget(host(false));
      expect(find.text(reason), findsNothing);
      expect(sent, isEmpty);
      await tester.tap(find.byTooltip(_strings.send));
      await waitFor(
        tester,
        () => find.byType(FlareInlineVoice).evaluate().isEmpty,
      );
      expect(sent, [FlareInlineVoice.limitSeconds * 1000]);
      await waitFor(tester, () => capture.disposes == 1);
    },
  );

  testWidgets(
    'offline mic starts locally and explains when the clip can send',
    (tester) async {
      const reason = 'Your recording stays here. Reconnect to send.';
      final sent = <int>[];
      Widget host(bool blocked) => MaterialApp(
        home: FlareStringsScope(
          strings: flareStringsEnglish,
          child: Scaffold(
            body: FlareComposer(
              enableVoice: true,
              sendBlocked: blocked,
              onVoiceSend: (_, duration) async {
                sent.add(duration);
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpWidget(host(true));
      await tester.tap(find.byTooltip(flareStringsEnglish.composerVoice));
      await tester.pump();
      expect(find.text(reason), findsOneWidget);
      expect(find.byKey(const ValueKey('composer-status-hint')), findsNothing);
      await tester.tap(find.byTooltip(flareStringsEnglish.inlineVoiceStart));
      await waitFor(tester, () => capture.starts == 1);
      capture.data.add(Uint8List(32000));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('0:01'), findsOneWidget);
      await tester.tap(find.byTooltip(flareStringsEnglish.inlineVoicePause));
      final send = find.byTooltip(flareStringsEnglish.send);
      await waitFor(tester, () => send.evaluate().isNotEmpty);
      expect(find.text(reason), findsOneWidget);
      await tester.tap(send);
      await tester.pumpWidget(host(false));
      expect(sent, isEmpty);
      expect(find.text(reason), findsNothing);
      await tester.tap(send);
      await waitFor(tester, () => capture.disposes == 1);
      expect(sent, [1000]);
    },
  );

  testWidgets('at the limit it stops and sends like the send key', (
    tester,
  ) async {
    var keyboard = 0;
    final sent = <int>[];
    await tester.pumpWidget(
      bar(
        onSend: (_, duration) async {
          sent.add(duration);
          return true;
        },
        onKeyboard: () => keyboard++,
      ),
    );
    await record(tester, FlareInlineVoice.limitSeconds * 32000 + 640);
    // A whole minute of audio is written before it goes.
    await waitFor(tester, () => keyboard == 1, tries: 400);
    expect(capture.pauses, 1);
    expect(sent, [FlareInlineVoice.limitSeconds * 1000]);
    await tester.pumpWidget(const SizedBox());
    await waitFor(tester, () => capture.disposes == 1);
  });
}
