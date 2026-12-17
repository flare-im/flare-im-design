import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/icon_control.dart';
import 'package:flare_im_design/src/components/media_source.dart';
import 'package:flare_im_design/src/components/voice_waveform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import 'hanging_http.dart';

// FR-078: without a host media handler, a received image opens in the kit
// preview, a video in the kit player and a voice message plays in its bubble,
// one at a time. A host handler takes every media tap instead.

const _strings = FlareStrings();

/// A player that loads instantly (or fails) and never touches a platform.
class _FakePlayer extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  _FakePlayer(this.source, {this.fail = false})
    : super(const VideoPlayerValue(duration: Duration.zero));

  final Uri source;
  final bool fail;
  int plays = 0;
  int pauses = 0;
  bool disposed = false;

  @override
  Future<void> initialize() async {
    if (fail) throw Exception('cannot load $source');
    value = value.copyWith(
      isInitialized: true,
      duration: const Duration(seconds: 7),
      size: const Size(160, 90),
    );
  }

  @override
  Future<void> play() async {
    plays++;
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    pauses++;
    if (!disposed) value = value.copyWith(isPlaying: false);
  }

  final seeks = <Duration>[];
  final speeds = <double>[];

  @override
  Future<void> seekTo(Duration position) async {
    seeks.add(position);
    value = value.copyWith(position: position);
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    speeds.add(speed);
    value = value.copyWith(playbackSpeed: speed);
  }

  /// The platform reports progress.
  void advance(Duration position) => value = value.copyWith(position: position);

  /// The platform reports the end of the media.
  void complete() => value = value.copyWith(
    isPlaying: false,
    isCompleted: true,
    position: value.duration,
  );

  @override
  Future<void> dispose() async {
    disposed = true;
    super.dispose();
  }

  @override
  int get playerId => VideoPlayerController.kUninitializedPlayerId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FlareMessageData _message(String id, FlareMessageContent content) =>
    FlareMessageData(
      id: id,
      senderId: 'bob',
      senderName: 'Bob',
      content: content,
      sentAtMs: DateTime(2024, 5, 1, 10).millisecondsSinceEpoch,
    );

Widget _chat(
  List<FlareMessageData> messages, {
  void Function(FlareMessageData, FlareMessageContent)? onMediaAction,
  FlareMediaController? mediaController,
}) => MaterialApp(
  home: Scaffold(
    body: FlareMessageList(
      messages: messages,
      currentUserId: 'me',
      locale: 'zh-CN',
      availableIntents: {
        if (onMediaAction != null) FlareMessageIntentAction.mediaOpen,
      },
      onIntent: (intent) {
        switch (intent) {
          case FlareMessageMediaIntent(
            action: FlareMessageIntentAction.mediaOpen,
          ):
            {
              onMediaAction?.call(intent.message, intent.content);
            }
          default:
            break;
        }
        return null;
      },
      mediaController: mediaController,
    ),
  ),
);

const _voiceA = FlareAudioContent(
  url: 'https://media.example/a.m4a',
  durationSec: 7,
);
const _voiceB = FlareAudioContent(
  url: 'https://media.example/b.m4a',
  durationSec: 12,
);

/// Rows as the reader sees them, top to bottom. The timeline grows upwards
/// from the newest message (a reversed viewport), so element order is not
/// reading order: sort the widgets by where they are drawn.
List<T> _topToBottom<T extends Widget>(WidgetTester tester) {
  final widgets = tester.widgetList<T>(find.byType(T)).toList();
  widgets.sort(
    (a, b) => tester
        .getTopLeft(find.byWidget(a))
        .dy
        .compareTo(tester.getTopLeft(find.byWidget(b)).dy),
  );
  return widgets;
}

List<FlareVoicePlayer> _voices(WidgetTester tester) =>
    _topToBottom<FlareVoicePlayer>(tester);

/// The play key of the voice message at [index], counting from the oldest.
Finder _voiceAt(WidgetTester tester, int index) => find.descendant(
  of: find.byWidget(_voices(tester)[index]),
  matching: find.byType(FlareIconControl),
);

/// The play key of the only voice message.
final _playKey = find.descendant(
  of: find.byType(FlareVoicePlayer),
  matching: find.byType(FlareIconControl),
);

void main() {
  // A tap on a picture that failed to load retries it; these tests are about
  // what a tap on a loading picture opens.
  installHangingHttp(setUpAll, tearDownAll);
  late List<_FakePlayer> players;
  late Set<String> failing;

  setUp(() {
    players = [];
    failing = {};
    flareMediaPlayerFactory = (source) {
      final player = _FakePlayer(
        source,
        fail: failing.contains(source.toString()),
      );
      players.add(player);
      return player;
    };
  });
  tearDown(() => flareMediaPlayerFactory = VideoPlayerController.networkUrl);

  testWidgets(
    'authorized local voice plays while a wire file URL is rejected',
    (tester) async {
      await tester.pumpWidget(
        _chat([
          _message(
            'cached',
            const FlareAudioContent(url: '', localPath: '/cache/voice.wav'),
          ),
        ]),
      );
      await tester.tap(_voiceAt(tester, 0));
      await tester.pumpAndSettle();
      expect(players.single.source, Uri.file('/cache/voice.wav'));
      expect(_voices(tester).single.playing, isTrue);
      await tester.pumpWidget(
        _chat([
          _message(
            'wire',
            const FlareAudioContent(url: 'file:///private/untrusted.wav'),
          ),
        ]),
      );
      await tester.tap(_voiceAt(tester, 0));
      await tester.pumpAndSettle();
      expect(players, hasLength(1));
      expect(_voices(tester).single.failed, isTrue);
    },
  );

  testWidgets('authorized local video shows a paused frame and plays locally', (
    tester,
  ) async {
    await tester.pumpWidget(
      _chat([
        _message(
          'cached-video',
          const FlareVideoContent(url: '', localPath: '/cache/video.mp4'),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(players.single.source, Uri.file('/cache/video.mp4'));
    expect(players.single.plays, 0);

    await tester.tap(find.byType(FlareVideoMessage));
    await tester.pumpAndSettle();
    expect(players, hasLength(2));
    expect(players.last.source, Uri.file('/cache/video.mp4'));
    expect(players.last.plays, 1);
  });

  group('image', () {
    testWidgets('only animated pictures carry the badge and spoken label, '
        'and a tap opens the original', (tester) async {
      const animated = FlareImageContent(
        url: 'https://media.example/full.webp',
        thumbnailUrl: 'https://media.example/thumb.jpg',
        alt: '海边',
        animated: true,
      );
      const still = FlareImageContent(url: 'https://media.example/still.png');
      await tester.pumpWidget(
        _chat([_message('motion', animated), _message('still', still)]),
      );
      expect(find.text('动图'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('海边.*动图', dotAll: true)),
        findsOneWidget,
      );
      await tester.tap(find.text('动图'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlareImagePreview>(find.byType(FlareImagePreview))
            .imageSrc,
        animated.url,
      );
      await tester.tap(find.bySemanticsLabel(_strings.closePreview));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _chat([
          _message(
            'album',
            const FlareImageGroupContent(images: [animated, still]),
          ),
        ]),
      );
      expect(find.text('动图'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('第 1 张图片.*动图', dotAll: true)),
        findsOneWidget,
      );
    });

    testWidgets('a tap opens the preview on the full-size address; closing '
        'and back both leave it', (tester) async {
      await tester.pumpWidget(
        _chat([
          _message(
            'img',
            const FlareImageContent(
              url: 'https://media.example/full.jpg',
              thumbnailUrl: 'https://media.example/thumb.jpg',
            ),
          ),
        ]),
      );
      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      final preview = tester.widget<FlareImagePreview>(
        find.byType(FlareImagePreview),
      );
      expect(preview.imageSrc, 'https://media.example/full.jpg');
      // No download key unless a host supplies one.
      expect(find.bySemanticsLabel(_strings.download), findsNothing);

      await tester.tap(find.bySemanticsLabel(_strings.closePreview));
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsNothing);

      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsNothing);
    });

    testWidgets('without a full-size address the thumbnail opens', (
      tester,
    ) async {
      await tester.pumpWidget(
        _chat([
          _message(
            'img',
            const FlareImageContent(
              url: '',
              thumbnailUrl: 'https://media.example/thumb.jpg',
            ),
          ),
        ]),
      );
      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FlareImagePreview>(find.byType(FlareImagePreview))
            .imageSrc,
        'https://media.example/thumb.jpg',
      );
    });

    testWidgets('a swipe down at normal size closes the preview', (
      tester,
    ) async {
      var closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: FlareImagePreview(
            show: true,
            imageSrc: 'https://media.example/full.jpg',
            imageBuilder: (_, _) => const SizedBox.square(dimension: 200),
            onClose: () => closed++,
          ),
        ),
      );
      // A short pull settles back.
      await tester.timedDrag(
        find.byType(InteractiveViewer),
        const Offset(0, 40),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(closed, 0);
      await tester.fling(
        find.byType(InteractiveViewer),
        const Offset(0, 300),
        1500,
      );
      await tester.pumpAndSettle();
      expect(closed, 1);
    });
  });

  group('video', () {
    testWidgets('a tap opens the player, which plays; pause, play and close '
        'are named', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _chat([
          _message(
            'vid',
            const FlareVideoContent(
              url: 'https://media.example/clip.mp4',
              durationSec: 7,
            ),
          ),
        ]),
      );
      await tester.tap(find.byType(FlareVideoMessage));
      // The route fades in; its controls join the semantics tree once shown.
      await tester.pumpAndSettle();
      expect(find.byType(FlareVideoPlayer), findsOneWidget);
      expect(
        players.single.source.toString(),
        'https://media.example/clip.mp4',
      );
      expect(players.single.plays, 1);

      await tester.tap(find.bySemanticsLabel(_strings.pause));
      await tester.pump();
      expect(players.single.value.isPlaying, isFalse);
      expect(find.bySemanticsLabel(_strings.play), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(_strings.close));
      await tester.pumpAndSettle();
      expect(find.byType(FlareVideoPlayer), findsNothing);
      expect(players.single.disposed, isTrue);

      // The platform back gesture closes it too.
      await tester.tap(find.byType(FlareVideoMessage));
      await tester.pumpAndSettle();
      expect(find.byType(FlareVideoPlayer), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FlareVideoPlayer), findsNothing);
      expect(players.last.disposed, isTrue);
      handle.dispose();
    });

    testWidgets('an address that fails shows 重试 and 关闭, never a blank '
        'screen', (tester) async {
      failing.add('https://media.example/broken.mp4');
      var closed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: FlareVideoPlayer(
            show: true,
            videoSrc: 'https://media.example/broken.mp4',
            onClose: () => closed++,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(_strings.videoLoadFailed), findsOneWidget);
      await tester.tap(find.text(_strings.retry));
      await tester.pump();
      expect(players, hasLength(2));
      expect(find.text(_strings.videoLoadFailed), findsOneWidget);

      failing.clear();
      await tester.tap(find.text(_strings.retry));
      await tester.pump();
      await tester.pump();
      expect(find.text(_strings.videoLoadFailed), findsNothing);
      expect(players.last.plays, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: FlareVideoPlayer(
            show: true,
            // Not an address the kit plays: it never reaches a player.
            videoSrc: 'file:///private/clip.mp4',
            onClose: () => closed++,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(_strings.videoLoadFailed), findsOneWidget);
      expect(players, hasLength(3));
      await tester.tap(find.text(_strings.close));
      expect(closed, 1);
    });
  });

  group('voice', () {
    testWidgets('a tap plays in the bubble; a second message stops the first', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _chat([_message('a', _voiceA), _message('b', _voiceB)]),
      );
      expect(_voices(tester).map((v) => v.playing), [false, false]);

      await tester.tap(_voiceAt(tester, 0));
      await tester.pump();
      await tester.pump();
      expect(_voices(tester).map((v) => v.playing), [true, false]);
      expect(find.bySemanticsLabel(_strings.pause), findsOneWidget);

      // What is left shows while playing.
      players.single.advance(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('0:04'), findsOneWidget);

      await tester.tap(_voiceAt(tester, 1));
      await tester.pump();
      await tester.pump();
      expect(players, hasLength(2));
      expect(players.first.disposed, isTrue);
      expect(_voices(tester).map((v) => v.playing), [false, true]);

      // Tapping the playing one pauses it; tapping again resumes.
      await tester.tap(_voiceAt(tester, 1));
      await tester.pump();
      expect(_voices(tester).map((v) => v.playing), [false, false]);
      await tester.tap(_voiceAt(tester, 1));
      await tester.pump();
      expect(_voices(tester).map((v) => v.playing), [false, true]);
      expect(players, hasLength(2));

      // At the end it rests again, ready to play from the start.
      players.last.complete();
      await tester.pump();
      await tester.pump();
      expect(_voices(tester).map((v) => v.playing), [false, false]);
      expect(players.last.disposed, isTrue);
      handle.dispose();
    });

    testWidgets('the pill steps the thread through 1×, 1.5× and 2×; the one '
        'playing changes speed in place and the next starts at it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _chat([_message('a', _voiceA), _message('b', _voiceB)]),
      );
      expect(find.text('1×'), findsNWidgets(2));
      await tester.tap(_voiceAt(tester, 0));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('1×').first);
      await tester.pump();
      // Every message shows the thread's speed; the playing one took it.
      expect(find.text('1.5×'), findsNWidgets(2));
      expect(players.single.speeds, [1.5]);
      expect(_voices(tester).map((v) => v.playing), [true, false]);

      await tester.tap(find.text('1.5×').first);
      await tester.pump();
      expect(find.text('2×'), findsNWidgets(2));
      await tester.tap(_voiceAt(tester, 1));
      await tester.pump();
      await tester.pump();
      expect(players.last.speeds, [2]);
      await tester.tap(find.text('2×').first);
      await tester.pump();
      expect(find.text('1×'), findsNWidgets(2));
      expect(players.last.speeds, [2, 1]);
    });

    testWidgets('a drag shows where it lands and seeks once on release; a seek '
        'on a message at rest loads it paused there', (tester) async {
      await tester.pumpWidget(_chat([_message('a', _voiceA)]));
      final box = tester.getRect(find.byType(FlareVoiceWaveform));
      // A tap at the middle of a message at rest: loaded, paused there.
      await tester.tapAt(box.center);
      await tester.pump();
      await tester.pump();
      expect(players, hasLength(1));
      expect(players.single.plays, 0);
      expect(players.single.seeks.single.inMilliseconds, closeTo(3500, 200));
      expect(_voices(tester).single.playing, isFalse);
      expect(_voices(tester).single.progress, closeTo(0.5, 0.05));
      expect(find.text('0:04'), findsOneWidget);

      // Play goes on from there.
      await tester.tap(_playKey);
      await tester.pump();
      expect(players.single.plays, 1);

      // A drag to the start: no seek until it is let go.
      final drag = await tester.startGesture(box.center);
      await drag.moveBy(const Offset(-20, 0));
      await drag.moveTo(box.centerLeft);
      await tester.pump();
      expect(players.single.seeks, hasLength(1));
      await drag.up();
      await tester.pump();
      expect(players.single.seeks, hasLength(2));
      expect(players.single.seeks.last, Duration.zero);
      expect(_voices(tester).single.playing, isTrue);
    });

    testWidgets('a failure shows a failed state that retries', (tester) async {
      final handle = tester.ensureSemantics();
      failing.add(_voiceA.url);
      await tester.pumpWidget(_chat([_message('a', _voiceA)]));
      await tester.tap(_playKey);
      await tester.pump();
      await tester.pump();
      expect(_voices(tester).single.failed, isTrue);
      expect(find.text(_strings.voicePlaybackFailed), findsOneWidget);
      expect(find.bySemanticsLabel(_strings.retry), findsOneWidget);

      failing.clear();
      await tester.tap(find.bySemanticsLabel(_strings.retry));
      await tester.pump();
      await tester.pump();
      expect(players, hasLength(2));
      expect(_voices(tester).single.playing, isTrue);
      handle.dispose();
    });

    testWidgets('while selecting, a tap selects instead of playing', (
      tester,
    ) async {
      final toggled = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(
              messages: [
                _message('a', _voiceA),
                _message(
                  'img',
                  const FlareImageContent(url: 'https://media.example/i.jpg'),
                ),
              ],
              currentUserId: 'me',
              multiSelectMode: true,
              availableIntents: {FlareMessageIntentAction.toggleSelect},
              onIntent: (intent) {
                switch (intent) {
                  case FlareRowIntent(
                    action: FlareMessageIntentAction.toggleSelect,
                  ):
                    {
                      final message = intent.message;
                      toggled.add(message.id);
                    }
                  default:
                    break;
                }
                return null;
              },
            ),
          ),
        ),
      );
      await tester.tap(_playKey);
      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      expect(toggled, ['a', 'img']);
      expect(players, isEmpty);
      expect(find.byType(FlareImagePreview), findsNothing);
    });

    testWidgets('playback survives a list refresh with new message objects', (
      tester,
    ) async {
      await tester.pumpWidget(_chat([_message('a', _voiceA)]));
      await tester.tap(_playKey);
      await tester.pump();
      await tester.pump();
      // The host rereads the thread (a receipt arrived): same id, new objects.
      await tester.pumpWidget(
        _chat([_message('a', _voiceA), _message('c', _voiceB)]),
      );
      await tester.pump();
      expect(_voices(tester).first.playing, isTrue);
      expect(players.single.disposed, isFalse);
    });

    testWidgets('playback stops when the list goes away', (tester) async {
      await tester.pumpWidget(_chat([_message('a', _voiceA)]));
      await tester.tap(_playKey);
      await tester.pump();
      await tester.pump();
      expect(players.single.value.isPlaying, isTrue);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();
      expect(players.single.disposed, isTrue);
    });

    testWidgets('playback stops when another screen covers the chat', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: FlareMessageList(
              messages: [_message('a', _voiceA)],
              currentUserId: 'me',
            ),
          ),
        ),
      );
      await tester.tap(_playKey);
      await tester.pump();
      await tester.pump();
      expect(players.single.disposed, isFalse);
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      );
      await tester.pumpAndSettle();
      expect(players.single.disposed, isTrue);
    });
  });

  group('host handler', () {
    testWidgets('takes precedence over every default', (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _chat([
          _message(
            'img',
            const FlareImageContent(url: 'https://media.example/full.jpg'),
          ),
          _message(
            'vid',
            const FlareVideoContent(url: 'https://media.example/clip.mp4'),
          ),
          _message('voice', _voiceA),
        ], onMediaAction: (message, content) => taps.add(message.id)),
      );
      await tester.tap(find.byType(FlareImageMessage));
      await tester.tap(find.byType(FlareVideoMessage));
      await tester.tap(_playKey);
      await tester.pumpAndSettle();
      expect(taps, ['img', 'vid', 'voice']);
      expect(find.byType(FlareImagePreview), findsNothing);
      expect(find.byType(FlareVideoPlayer), findsNothing);
      expect(players, isEmpty);
    });

    testWidgets('a file tap goes to onOpenFile; image, video and voice keep '
        'the kit defaults', (tester) async {
      final files = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(
              messages: [
                _message(
                  'file',
                  const FlareFileContent(
                    name: 'spec.pdf',
                    url: 'https://media.example/spec.pdf',
                  ),
                ),
                _message('voice', _voiceA),
                _message(
                  'img',
                  const FlareImageContent(
                    url: 'https://media.example/full.jpg',
                  ),
                ),
              ],
              currentUserId: 'me',
              availableIntents: {FlareMessageIntentAction.openFile},
              onIntent: (intent) {
                switch (intent) {
                  case FlareOpenFileIntent():
                    {
                      final message = intent.message;
                      final file = intent.file;
                      files.add('${message.id}:${file.name}');
                    }
                  default:
                    break;
                }
                return null;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.byType(FlareFileMessage));
      expect(files, ['file:spec.pdf']);
      // No download key without a download handler.
      expect(
        find.descendant(
          of: find.byType(FlareFileMessage),
          matching: find.byType(FlareIcon),
        ),
        findsNothing,
      );

      await tester.tap(_playKey);
      await tester.pump();
      await tester.pump();
      expect(_voices(tester).single.playing, isTrue);

      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      expect(find.byType(FlareImagePreview), findsOneWidget);
      expect(files, hasLength(1));
    });

    testWidgets('onMediaAction still takes the file tap over onOpenFile', (
      tester,
    ) async {
      final taps = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageList(
              messages: [
                _message(
                  'file',
                  const FlareFileContent(
                    name: 'spec.pdf',
                    url: 'https://media.example/spec.pdf',
                  ),
                ),
              ],
              currentUserId: 'me',
              availableIntents: {
                FlareMessageIntentAction.mediaOpen,
                FlareMessageIntentAction.openFile,
              },
              onIntent: (intent) {
                switch (intent) {
                  case FlareMessageMediaIntent(
                    action: FlareMessageIntentAction.mediaOpen,
                  ):
                    {
                      taps.add('media');
                    }
                  case FlareOpenFileIntent():
                    {
                      final file = intent.file;
                      taps.add('file');
                    }
                  default:
                    break;
                }
                return null;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.byType(FlareFileMessage));
      expect(taps, ['media']);
    });
  });
}
