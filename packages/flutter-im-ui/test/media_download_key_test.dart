import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/media_source.dart';
import 'package:flare_im_design/src/components/flare_media_controller.dart'
    show flareMediaDownloadEntry;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

// The media key: a download until the media is saved on this device, progress
// while it downloads, then a folder that shows the file in its folder. The
// timeline's file card, image preview and video player all follow the host's
// per-message state, the viewers live while they are open. Every message's
// time sits on the trailing edge.

const _strings = FlareStrings();

class _Downloads extends ValueNotifier<Map<String, FlareMediaDownloadState>> {
  _Downloads() : super({});
  bool get listening => hasListeners;
}

const _downloading = FlareMediaDownloadState(
  status: FlareMediaDownloadStatus.downloading,
  progressPct: 40,
);
const _saved = FlareMediaDownloadState(status: FlareMediaDownloadStatus.done);
const _unavailable = FlareMediaDownloadState(
  status: FlareMediaDownloadStatus.unavailable,
);

/// A player that loads instantly and never touches a platform.
class _FakePlayer extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  _FakePlayer() : super(const VideoPlayerValue(duration: Duration.zero));

  @override
  Future<void> initialize() async {
    value = value.copyWith(
      isInitialized: true,
      duration: const Duration(seconds: 7),
      size: const Size(160, 90),
    );
  }

  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);

  @override
  Future<void> dispose() async => super.dispose();

  @override
  int get playerId => VideoPlayerController.kUninitializedPlayerId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

FlareMessageData _incoming(
  String id,
  FlareMessageContent content, {
  String sender = 'bob',
}) => FlareMessageData(
  id: id,
  senderId: sender,
  senderName: 'Bob',
  content: content,
  timeLabel: '09:41',
  sentAtMs: DateTime(2026, 9, 28, 9, 41).millisecondsSinceEpoch,
);

/// A chat that keeps the per-message download state the way an app does: the
/// key starts a download, and the test says how it goes.
class _Chat extends StatefulWidget {
  const _Chat(this.messages);

  final List<FlareMessageData> messages;

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  Map<String, FlareMediaDownloadState> states = const {};
  final downloads = <String>[];
  final reveals = <String>[];
  final opened = <String>[];

  void set(String id, FlareMediaDownloadState state) =>
      setState(() => states = {...states, id: state});

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: FlareMessageList(
        messages: widget.messages,
        currentUserId: 'me',
        locale: 'zh-CN',
        mediaDownloadStates: states,
        availableIntents: {
          FlareMessageIntentAction.openFile,
          FlareMessageIntentAction.mediaDownload,
          FlareMessageIntentAction.mediaReveal,
        },
        onIntent: (intent) {
          switch (intent) {
            case FlareOpenFileIntent():
              {
                final message = intent.message;
                opened.add(message.id);
              }
            case FlareMessageMediaIntent(
              action: FlareMessageIntentAction.mediaDownload,
            ):
              {
                final message = intent.message;
                downloads.add(message.id);
                set(
                  message.id,
                  const FlareMediaDownloadState(
                    status: FlareMediaDownloadStatus.downloading,
                  ),
                );
              }
            case FlareMessageMediaIntent(
              action: FlareMessageIntentAction.mediaReveal,
            ):
              {
                final message = intent.message;
                reveals.add(message.id);
              }
            default:
              break;
          }
          return null;
        },
      ),
    ),
  );
}

Finder _viewerKey(String icon) => find.byWidgetPredicate(
  (widget) => widget is FlareIconButton && widget.icon == icon,
);

Finder _cardGlyph(String icon) => find.descendant(
  of: find.byType(FlareFileMessage),
  matching: find.byWidgetPredicate(
    (widget) => widget is FlareIcon && widget.name == icon,
  ),
);

void main() {
  test('C251 audio save state belongs to the message', () {
    const audio = FlareAudioContent(url: 'https://media.test/song');
    expect(
      flareMediaDownloadStateKey(_incoming('sound', audio), audio),
      'sound',
    );
  });

  group('file card key', () {
    testWidgets('unknown progress keeps the file action at the same position', (
      tester,
    ) async {
      Widget file(bool pending) => _host(
        Center(
          child: FlareFileMessage(
            name: 'A.pdf',
            size: '1.4 MB',
            ext: 'PDF',
            onDownload: () {},
            downloadState: pending
                ? FlareMediaDownloadState(
                    status: FlareMediaDownloadStatus.downloading,
                    onCancel: () {},
                  )
                : null,
          ),
        ),
      );
      await tester.pumpWidget(file(false));
      final start = tester.getCenter(_cardGlyph('download'));
      await tester.pumpWidget(file(true));
      expect(tester.getCenter(_cardGlyph('close')), start);
      expect(find.textContaining(_strings.downloading), findsOneWidget);
    });

    test('an unrelated download does not refresh the current preview', () {
      final states = _Downloads();
      addTearDown(states.dispose);
      final entry = flareMediaDownloadEntry(states, 'a');
      var calls = 0;
      void listen() => calls++;
      entry.addListener(listen);
      states.value = {'b': _downloading};
      expect(calls, 0);
      states.value = {'a': _downloading, 'b': _saved};
      expect(calls, 1);
      states.value = {'a': _downloading};
      expect(calls, 1);
      entry.removeListener(listen);
      expect(states.listening, isFalse);
    });

    testWidgets(
      'file slot replaces hit and semantics immediately, only glyph fades',
      (tester) async {
        final actions = <String>[];
        Widget card(FlareMediaDownloadState? state) => _host(
          FlareFileMessage(
            name: 'Notes',
            size: '1 KB',
            downloadState: state,
            onDownload: () => actions.add('download'),
            onReveal: () => actions.add('reveal'),
          ),
        );
        await tester.pumpWidget(card(null));
        final before = tester.getCenter(_cardGlyph('download'));
        final press = await tester.startGesture(before);
        await tester.pumpWidget(card(_saved));
        await press.up();
        expect(actions, isEmpty);
        expect(_cardGlyph('download'), findsNothing);
        expect(tester.getCenter(_cardGlyph('folder')), before);
        final fade = find.ancestor(
          of: _cardGlyph('folder'),
          matching: find.byType(FadeTransition),
        );
        double opacity() =>
            tester.widgetList<FadeTransition>(fade).first.opacity.value;
        expect(opacity(), lessThan(1));
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(opacity(), inExclusiveRange(0, 1));
        await tester.tap(_cardGlyph('folder'));
        expect(actions, ['reveal']);
        await tester.pump(FlareMotion.fast ~/ 2);
        expect(opacity(), 1);
        await tester.pumpWidget(card(_unavailable));
        expect(_cardGlyph('folder'), findsNothing);
      },
    );

    testWidgets(
      'unknown progress has text, no number and no ticker when reduced',
      (tester) async {
        final platform = tester.binding.platformDispatcher;
        addTearDown(platform.clearAccessibilityFeaturesTestValue);
        const pending = FlareMediaDownloadState(
          status: FlareMediaDownloadStatus.downloading,
        );
        await tester.pumpWidget(
          _host(
            FlareFileMessage(
              name: 'Notes',
              size: '1 KB',
              downloadState: pending,
              onDownload: () {},
            ),
          ),
        );
        expect(find.textContaining(_strings.downloading), findsOneWidget);
        expect(find.textContaining('%'), findsNothing);
        expect(
          tester
              .widget<CircularProgressIndicator>(
                find.byType(CircularProgressIndicator),
              )
              .value,
          isNull,
        );
        platform.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets(
      'a preview never invents zero percent for an unknown download',
      (tester) async {
        final platform = tester.binding.platformDispatcher;
        addTearDown(platform.clearAccessibilityFeaturesTestValue);
        platform.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        await tester.pumpWidget(
          _host(
            FlareImagePreview(
              show: true,
              imageSrc: 'photo',
              downloading: true,
              onDownload: () {},
              imageBuilder: (_, _) => const SizedBox.expand(),
            ),
          ),
        );
        expect(find.text('0'), findsNothing);
        expect(find.bySemanticsLabel(_strings.downloading), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );

    testWidgets(
      'C158 a cancellable save keeps progress and does not open the document',
      (tester) async {
        final taps = <String>[];
        await tester.pumpWidget(
          _host(
            FlareFileMessage(
              name: 'sheet.xlsx',
              size: '1 KB',
              onOpen: () => taps.add('open'),
              onDownload: () => taps.add('download'),
              downloadState: FlareMediaDownloadState(
                status: FlareMediaDownloadStatus.downloading,
                onCancel: () => taps.add('cancel'),
              ),
            ),
          ),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await tester.tap(find.bySemanticsLabel(_strings.mediaCancelSave));
        expect(taps, ['cancel']);
      },
    );

    testWidgets(
      'idle offers download and failed or moved offer retry on the right; '
      'failed and moved say so in the line under the name',
      (tester) async {
        final handle = tester.ensureSemantics();
        final taps = <String>[];
        for (final (state, sub, label) in [
          (null, '2.4 MB · PDF', _strings.download),
          (
            const FlareMediaDownloadState(
              status: FlareMediaDownloadStatus.failed,
            ),
            '${_strings.mediaDownloadFailed} · ${_strings.retry}',
            _strings.retry,
          ),
          (
            const FlareMediaDownloadState(
              status: FlareMediaDownloadStatus.moved,
            ),
            '${_strings.mediaFileMoved} · ${_strings.mediaResave}',
            _strings.mediaResave,
          ),
        ]) {
          taps.clear();
          await tester.pumpWidget(
            _host(
              FlareFileMessage(
                name: 'spec.pdf',
                size: '2.4 MB',
                ext: 'PDF',
                downloadState: state,
                onOpen: () => taps.add('open'),
                onDownload: () => taps.add('download'),
                onReveal: () => taps.add('reveal'),
              ),
            ),
          );
          expect(
            _cardGlyph(state == null ? 'download' : 'refresh'),
            findsOneWidget,
          );
          expect(_cardGlyph('folder'), findsNothing);
          expect(find.text(sub), findsOneWidget);
          // The key is the card's trailing element, a full touch target.
          final card = tester.getRect(find.byType(FlareFileMessage));
          final key = tester.getRect(find.bySemanticsLabel(label));
          expect(key.right, card.right);
          expect(key.width, greaterThanOrEqualTo(FlareSizes.touchTargetMin));
          expect(key.height, greaterThanOrEqualTo(FlareSizes.touchTargetMin));
          await tester.tap(find.bySemanticsLabel(label));
          expect(taps, ['download']);
          await tester.tap(find.text('spec.pdf'));
          expect(taps, ['download', 'open']);
        }
        handle.dispose();
      },
    );

    testWidgets('downloading shows progress that cannot be pressed', (
      tester,
    ) async {
      final taps = <String>[];
      await tester.pumpWidget(
        _host(
          FlareFileMessage(
            name: 'spec.pdf',
            size: '2.4 MB',
            ext: 'PDF',
            downloadState: _downloading,
            onDownload: () => taps.add('download'),
            onReveal: () => taps.add('reveal'),
          ),
        ),
      );
      expect(_cardGlyph('download'), findsNothing);
      expect(_cardGlyph('folder'), findsNothing);
      final ring = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(ring.value, 0.4);
      expect(find.text('2.4 MB · PDF'), findsOneWidget);
      await tester.tap(find.byType(CircularProgressIndicator));
      expect(taps, isEmpty);
    });

    testWidgets('saved shows the folder, which reveals the file', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final taps = <String>[];
      await tester.pumpWidget(
        _host(
          FlareFileMessage(
            name: 'spec.pdf',
            size: '2.4 MB',
            ext: 'PDF',
            downloadState: _saved,
            onDownload: () => taps.add('download'),
            onReveal: () => taps.add('reveal'),
          ),
        ),
      );
      expect(_cardGlyph('folder'), findsOneWidget);
      expect(_cardGlyph('download'), findsNothing);
      expect(find.text('2.4 MB · PDF'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(_strings.showInFolder));
      expect(taps, ['reveal']);
      handle.dispose();
    });

    testWidgets('a saved file with nothing to reveal it has no spent key', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          FlareFileMessage(
            name: 'spec.pdf',
            downloadState: _saved,
            onDownload: () {},
          ),
        ),
      );
      // The type badge stays; there is no download or reveal key.
      expect(_cardGlyph('download'), findsNothing);
      expect(_cardGlyph('folder'), findsNothing);
    });

    testWidgets('in the timeline the key follows the host state, and the '
        'folder reports the message', (tester) async {
      final file = _incoming(
        'doc',
        const FlareFileContent(
          name: '连调测试.txt',
          url: 'https://media.example/a.txt',
          sizeBytes: 8704,
        ),
      );
      await tester.pumpWidget(_Chat([file]));
      final chat = tester.state<_ChatState>(find.byType(_Chat));
      expect(find.text('8.5 KB · TXT'), findsOneWidget);

      await tester.tap(_cardGlyph('download'));
      await tester.pump();
      expect(chat.downloads, ['doc']);
      // No second download while one runs, and no bar under the card: the
      // key is the progress.
      expect(_cardGlyph('download'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.tap(find.byType(CircularProgressIndicator));
      expect(chat.downloads, ['doc']);

      chat.set('doc', _saved);
      await tester.pump();
      expect(find.text('8.5 KB · TXT'), findsOneWidget);
      await tester.tap(_cardGlyph('folder'));
      expect(chat.reveals, ['doc']);
      expect(chat.opened, isEmpty);

      chat.set('doc', _unavailable);
      await tester.pump();
      expect(_cardGlyph('folder'), findsNothing);
      expect(_cardGlyph('download'), findsNothing);
      expect(find.text('8.5 KB · TXT'), findsOneWidget);

      // The file was gone: the host puts the download back.
      chat.set('doc', const FlareMediaDownloadState());
      await tester.pump();
      expect(_cardGlyph('download'), findsOneWidget);
      expect(_cardGlyph('folder'), findsNothing);

      // The card itself still opens the file.
      await tester.tap(find.text('连调测试.txt'));
      expect(chat.opened, ['doc']);
    });
  });

  group('viewer key follows the live state', () {
    setUp(() => flareMediaPlayerFactory = (_) => _FakePlayer());
    tearDown(() => flareMediaPlayerFactory = VideoPlayerController.networkUrl);

    testWidgets('an open image loses retry and regains reveal', (tester) async {
      final state = ValueNotifier<FlareMediaDownloadState?>(
        const FlareMediaDownloadState(status: FlareMediaDownloadStatus.failed),
      );
      addTearDown(state.dispose);
      final taps = <String>[];
      await tester.pumpWidget(_host(const Text('open')));
      final closed = FlareImagePreview.present(
        tester.element(find.text('open')),
        imageSrc: 'https://media.example/full.jpg',
        onDownload: () => taps.add('download'),
        onReveal: () => taps.add('reveal'),
        downloadState: state,
      );
      await tester.pumpAndSettle();
      final retry = '${_strings.mediaDownloadFailed} · ${_strings.retry}';
      expect(find.bySemanticsLabel(retry), findsOneWidget);

      state.value = _unavailable;
      await tester.pump();
      expect(find.bySemanticsLabel(retry), findsNothing);
      expect(_viewerKey('folder'), findsNothing);
      expect(_viewerKey('download'), findsNothing);

      state.value = _saved;
      await tester.pump();
      await tester.tap(_viewerKey('folder'));
      expect(taps, ['reveal']);
      Navigator.of(tester.element(find.byType(FlareImagePreview))).pop();
      await tester.pumpAndSettle();
      await closed;
    });

    testWidgets('a removed source vanishes even during gallery exit', (
      tester,
    ) async {
      await tester.pumpWidget(
        _Chat([
          _incoming(
            'img',
            const FlareImageContent(url: 'https://media.example/full.jpg'),
          ),
        ]),
      );
      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      final image = find.byType(FlareImagePreview);
      Navigator.of(tester.element(image)).pop();
      await tester.pump();
      await tester.pump(FlareMotion.fast ~/ 4);
      expect(image, findsOneWidget);
      await tester.pumpWidget(_Chat([]));
      await tester.pump(FlareMotion.fast ~/ 4);
      expect(image, findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(FlareMessageList), findsOneWidget);
    });

    testWidgets('image preview: download, progress, folder, without closing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _Chat([
          _incoming(
            'img',
            const FlareImageContent(url: 'https://media.example/full.jpg'),
          ),
        ]),
      );
      final chat = tester.state<_ChatState>(find.byType(_Chat));
      await tester.tap(find.byType(FlareImageMessage));
      await tester.pumpAndSettle();
      FlareImagePreview preview() =>
          tester.widget<FlareImagePreview>(find.byType(FlareImagePreview));
      expect(_viewerKey('download'), findsOneWidget);

      await tester.tap(_viewerKey('download'));
      await tester.pump();
      await tester.pump();
      expect(chat.downloads, ['img']);
      expect(preview().downloading, isTrue);
      expect(_viewerKey('download'), findsNothing);

      chat.set('img', _saved);
      await tester.pump();
      await tester.pump();
      expect(preview().saved, isTrue);
      expect(_viewerKey('folder'), findsOneWidget);
      await tester.tap(_viewerKey('folder'));
      expect(chat.reveals, ['img']);

      chat.set('img', _unavailable);
      await tester.pump();
      await tester.pump();
      expect(preview().onDownload, isNull);
      expect(preview().onReveal, isNull);
      expect(_viewerKey('folder'), findsNothing);
      expect(_viewerKey('download'), findsNothing);

      // The saved copy was deleted: the key offers the download again.
      chat.set('img', const FlareMediaDownloadState());
      await tester.pump();
      await tester.pump();
      expect(_viewerKey('folder'), findsNothing);
      expect(_viewerKey('download'), findsOneWidget);
      expect(find.byType(FlareImagePreview), findsOneWidget);
    });

    testWidgets('video player: download, progress, folder, without closing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _Chat([
          _incoming(
            'vid',
            const FlareVideoContent(url: 'https://media.example/clip.mp4'),
          ),
        ]),
      );
      final chat = tester.state<_ChatState>(find.byType(_Chat));
      await tester.tap(find.byType(FlareVideoMessage));
      await tester.pumpAndSettle();
      FlareVideoPlayer player() =>
          tester.widget<FlareVideoPlayer>(find.byType(FlareVideoPlayer));
      expect(_viewerKey('download'), findsOneWidget);

      await tester.tap(_viewerKey('download'));
      await tester.pump();
      await tester.pump();
      expect(chat.downloads, ['vid']);
      expect(player().downloading, isTrue);

      chat.set('vid', _unavailable);
      await tester.pump();
      await tester.pump();
      expect(player().onDownload, isNull);
      expect(player().onReveal, isNull);
      expect(_viewerKey('folder'), findsNothing);
      expect(_viewerKey('download'), findsNothing);

      chat.set('vid', _saved);
      await tester.pump();
      await tester.pump();
      expect(player().saved, isTrue);
      await tester.tap(_viewerKey('folder'));
      expect(chat.reveals, ['vid']);
      expect(find.byType(FlareVideoPlayer), findsOneWidget);
    });
  });

  group('the time sits on the trailing edge', () {
    Future<({Rect bubble, Rect meta})> layout(
      WidgetTester tester,
      FlareMessageData message,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareMessageBubble(message: message, currentUserId: 'me'),
          ),
        ),
      );
      final meta = find.byType(FlareMessageMeta);
      final surface = find
          .ancestor(of: meta, matching: find.byType(DecoratedBox))
          .first;
      return (bubble: tester.getRect(surface), meta: tester.getRect(meta));
    }

    testWidgets('an incoming bubble wider than its time', (tester) async {
      final r = await layout(
        tester,
        _incoming('t', const FlareTextContent('a longer line than the time')),
      );
      expect(
        r.meta.right,
        moreOrLessEquals(r.bubble.right - FlareSizes.componentBubblePaddingX),
      );
      expect(
        tester.getRect(find.text('a longer line than the time')).left,
        moreOrLessEquals(r.bubble.left + FlareSizes.componentBubblePaddingX),
      );
    });

    testWidgets('an incoming bubble narrower than its time keeps its body '
        'at the start', (tester) async {
      final r = await layout(
        tester,
        _incoming('t', const FlareTextContent('ok')),
      );
      expect(
        r.meta.right,
        moreOrLessEquals(r.bubble.right - FlareSizes.componentBubblePaddingX),
      );
      final body = tester.getRect(find.text('ok'));
      expect(
        body.left,
        moreOrLessEquals(r.bubble.left + FlareSizes.componentBubblePaddingX),
      );
      expect(body.right, lessThan(r.meta.right));
    });

    testWidgets(
      'an incoming file card has its time below it, at its trailing edge',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlareMessageBubble(
                message: _incoming(
                  'f',
                  const FlareFileContent(
                    name: '连调测试.txt',
                    url: '',
                    sizeBytes: 8704,
                  ),
                ),
                currentUserId: 'me',
              ),
            ),
          ),
        );
        // spec/message-meta-placement-vectors.json file-incoming: card surface, placement below.
        final card = tester.getRect(find.byType(FlareFileMessage));
        final meta = tester.getRect(find.byType(FlareMessageMeta));
        expect(meta.top, greaterThanOrEqualTo(card.bottom));
        // Trailing: it ends at the card frame's edge (the frame pads the file row), not under the name.
        expect(meta.right, greaterThanOrEqualTo(card.right));
        expect(meta.center.dx, greaterThan(card.center.dx));
      },
    );

    testWidgets('an own bubble keeps its time on the right', (tester) async {
      final r = await layout(
        tester,
        _incoming('t', const FlareTextContent('mine'), sender: 'me'),
      );
      expect(
        r.meta.right,
        moreOrLessEquals(r.bubble.right - FlareSizes.componentBubblePaddingX),
      );
    });

    testWidgets('under incoming media, the time ends at the media\'s right '
        'edge', (tester) async {
      for (final content in <FlareMessageContent>[
        const FlareImageContent(url: 'https://media.example/a.jpg'),
        const FlareVideoContent(url: 'https://media.example/a.mp4'),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlareMessageBubble(
                message: _incoming('m', content),
                currentUserId: 'me',
              ),
            ),
          ),
        );
        final media = tester.getRect(
          find.byType(
            content is FlareImageContent
                ? FlareImageMessage
                : FlareVideoMessage,
          ),
        );
        final meta = tester.getRect(find.byType(FlareMessageMeta));
        expect(meta.right, moreOrLessEquals(media.right));
        expect(meta.top, greaterThanOrEqualTo(media.bottom));
        // The media itself stays on the sender's side.
        expect(media.left, lessThan(400));
      }
    });
  });

  group('video thumbnail', () {
    testWidgets('an unknown length draws no badge instead of 00:00', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(
            content: FlareVideoContent(url: 'https://media.example/a.mp4'),
          ),
        ),
      );
      expect(find.text('00:00'), findsNothing);
      expect(find.byType(Text), findsNothing);
      // The image width at 16:9, with the play disc in the middle.
      expect(tester.getSize(find.byType(FlareVideoMessage)).width, 240);
      final play = find.byWidgetPredicate(
        (widget) => widget is FlareIcon && widget.name == 'play',
      );
      expect(
        tester.getCenter(play),
        tester.getCenter(find.byType(FlareVideoMessage)),
      );

      await tester.pumpWidget(
        _host(
          const FlareMessageContentView(
            content: FlareVideoContent(
              url: 'https://media.example/a.mp4',
              durationSec: 65,
            ),
          ),
        ),
      );
      expect(find.text('01:05'), findsOneWidget);
    });
  });
}
