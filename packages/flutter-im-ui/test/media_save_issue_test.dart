import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// P6-8: a saved copy turns save into locate (named for the window), an album
// saves or locates only the picture the press is on, and a failed download or
// a saved file since moved says so where the media is drawn, with the save
// again beside it.

const _strings = FlareStrings();

FlareMessageData _incoming(String id, FlareMessageContent content) =>
    FlareMessageData(
      id: id,
      senderId: 'bob',
      senderName: 'Bob',
      content: content,
      timeLabel: '09:41',
      sentAtMs: DateTime(2026, 9, 28, 9, 41).millisecondsSinceEpoch,
    );

class _Chat extends StatelessWidget {
  const _Chat(this.messages, {this.states = const {}, required this.log});

  final List<FlareMessageData> messages;
  final Map<String, FlareMediaDownloadState> states;
  final List<String> log;

  String _item(FlareMessageData message, FlareMessageContent content) {
    if (message.content case FlareImageGroupContent(:final images)) {
      return '${message.id}#${images.indexOf(content as FlareImageContent)}';
    }
    return message.id;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: FlareMessageList(
        messages: messages,
        currentUserId: 'me',
        locale: 'zh-CN',
        mediaDownloadStates: states,
        availableIntents: {
          FlareMessageIntentAction.mediaDownload,
          FlareMessageIntentAction.mediaReveal,
        },
        onIntent: (intent) {
          switch (intent) {
            case FlareMessageMediaIntent(
              action: FlareMessageIntentAction.mediaDownload,
            ):
              {
                final m = intent.message;
                final c = intent.content;
                log.add('save ${_item(m, c)}');
              }
            case FlareMessageMediaIntent(
              action: FlareMessageIntentAction.mediaReveal,
            ):
              {
                final m = intent.message;
                final c = intent.content;
                log.add('locate ${_item(m, c)}');
              }
            default:
              break;
          }
          return null;
        },

        menu: FlareMessageMenuSource(
          availability: (_) =>
              const FlareMessageActionAvailability(canSave: true),
          perform: (m, id) => log.add('perform ${m.id} $id'),
        ),
      ),
    ),
  );
}

void main() {
  final pictures = [
    for (var i = 0; i < 3; i++) FlareImageContent(url: '', alt: 'p$i'),
  ];
  final album = _incoming(
    'a',
    FlareImageGroupContent(images: pictures, description: '旅行'),
  );
  Finder tile(int n) => find.bySemanticsLabel(RegExp('第 $n 张图片'));

  Future<void> size(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('a long press on an album picture saves that picture only; once '
      'saved, a phone names locate 查看保存位置', (tester) async {
    await size(tester, const Size(390, 844));
    final log = <String>[];
    await tester.pumpWidget(_Chat([album], log: log));
    await tester.longPress(tile(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_strings.messageActionSave));
    await tester.pumpAndSettle();
    expect(log, ['save a#1']);

    log.clear();
    await tester.pumpWidget(
      _Chat(
        [album],
        states: const {
          'a#image:1': FlareMediaDownloadState(
            status: FlareMediaDownloadStatus.done,
          ),
        },
        log: log,
      ),
    );
    await tester.longPress(tile(2));
    await tester.pumpAndSettle();
    expect(find.text(_strings.messageActionSave), findsNothing);
    await tester.tap(find.text(_strings.messageActionLocate));
    await tester.pumpAndSettle();
    expect(log, ['locate a#1']);

    // Another picture of the album is not saved: it offers its own save.
    await tester.longPress(tile(1));
    await tester.pumpAndSettle();
    expect(find.text(_strings.messageActionLocate), findsNothing);
    await tester.tap(find.text(_strings.messageActionSave));
    await tester.pumpAndSettle();
    expect(log, ['locate a#1', 'save a#0']);

    // Off the pictures (the caption) the menu saves nothing.
    await tester.longPress(find.text('旅行'));
    await tester.pumpAndSettle();
    expect(find.text(_strings.messageActionSave), findsNothing);
    expect(find.text(_strings.messageActionLocate), findsNothing);
  });

  testWidgets(
    'a secondary click on a saved album picture on a wide window '
    'offers 在文件夹中显示 for that picture',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (tester) async {
      await size(tester, const Size(1280, 800));
      final log = <String>[];
      await tester.pumpWidget(
        _Chat(
          [album],
          states: const {
            'a#image:2': FlareMediaDownloadState(
              status: FlareMediaDownloadStatus.done,
            ),
          },
          log: log,
        ),
      );
      await tester.tapAt(
        tester.getCenter(tile(3)),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text(_strings.messageActionLocate), findsNothing);
      await tester.tap(find.text(_strings.showInFolder));
      await tester.pumpAndSettle();
      expect(log, ['locate a#2']);
    },
  );

  testWidgets('a failed download and a moved file say so under the media; '
      'the line saves it again, an album\'s for its own picture', (
    tester,
  ) async {
    final log = <String>[];
    final image = _incoming('i', FlareImageContent(url: '', alt: 'x'));
    final video = _incoming(
      'v',
      const FlareVideoContent(url: 'https://media.example/v.mp4'),
    );
    await tester.pumpWidget(
      _Chat(
        [image, video, album],
        states: const {
          'i': FlareMediaDownloadState(status: FlareMediaDownloadStatus.failed),
          'v': FlareMediaDownloadState(status: FlareMediaDownloadStatus.moved),
          'a#image:1': FlareMediaDownloadState(
            status: FlareMediaDownloadStatus.moved,
          ),
        },
        log: log,
      ),
    );
    // The timeline hands the album its states after the frame.
    await tester.pump();
    final failed = find.text(
      '${_strings.mediaDownloadFailed} · ${_strings.retry}',
      findRichText: true,
    );
    final moved = find.text(
      '${_strings.mediaFileMoved} · ${_strings.mediaResave}',
      findRichText: true,
    );
    final albumLine = find.text(
      '${_strings.imagePreviewPosition(2, 3)} · ${_strings.mediaFileMoved} · '
      '${_strings.mediaResave}',
      findRichText: true,
    );
    expect(failed, findsOneWidget);
    expect(moved, findsOneWidget);
    expect(albumLine, findsOneWidget);
    // A screen reader hears the problem and is told the action.
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(albumLine),
      matchesSemantics(
        label:
            '${_strings.imagePreviewPosition(2, 3)} ${_strings.mediaFileMoved}',
        hint: _strings.mediaResave,
        isButton: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
    await tester.tap(failed);
    await tester.tap(moved);
    await tester.tap(albumLine);
    expect(log, ['save i', 'save v', 'save a#1']);
    // No toast: nothing else on screen speaks of it.
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('the preview and the player name their key after a save gone '
      'wrong, and it saves again', (tester) async {
    final saves = <String>[];
    final state = ValueNotifier<FlareMediaDownloadState?>(
      const FlareMediaDownloadState(status: FlareMediaDownloadStatus.failed),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => FlareImagePreview.present(
              context,
              imageSrc: 'https://cdn.example/a.jpg',
              onDownload: () => saves.add('image'),
              downloadState: state,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final failed = '${_strings.mediaDownloadFailed} · ${_strings.retry}';
    await tester.tap(find.bySemanticsLabel(failed));
    expect(saves, ['image']);
    state.value = const FlareMediaDownloadState(
      status: FlareMediaDownloadStatus.moved,
    );
    await tester.pump();
    expect(
      find.bySemanticsLabel(
        '${_strings.mediaFileMoved} · ${_strings.mediaResave}',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: FlareVideoPlayer(
          show: true,
          videoSrc: 'https://cdn.example/v.mp4',
          onPlay: () {},
          onDownload: () => saves.add('video'),
          downloadIssue: failed,
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel(failed));
    expect(saves, ['image', 'video']);
  });
}
