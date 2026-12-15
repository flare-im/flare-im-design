import 'dart:async';

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/media_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

const _strings = FlareStrings();

class _Player extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  _Player(this.ready) : super(const VideoPlayerValue(duration: Duration.zero));

  final Future<void>? ready;
  int plays = 0;
  int disposals = 0;

  @override
  Future<void> initialize() async {
    if (ready != null) await ready;
    if (disposals > 0) return;
    value = value.copyWith(
      isInitialized: true,
      duration: const Duration(minutes: 2),
      size: const Size(320, 180),
    );
  }

  @override
  Future<void> play() async {
    plays++;
    if (disposals == 0) value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);

  @override
  Future<void> dispose() async {
    disposals++;
    super.dispose();
  }

  @override
  int get playerId => VideoPlayerController.kUninitializedPlayerId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final players = <_Player>[];
  Completer<void>? pending;
  final modal = find.byType(FlareVideoPlayer);
  late final close = find.bySemanticsLabel(_strings.close);
  late final play = find.bySemanticsLabel(_strings.play);
  late final pause = find.bySemanticsLabel(_strings.pause);

  setUp(() {
    players.clear();
    pending = null;
    flareMediaPlayerFactory = (_) {
      final player = _Player(pending?.future);
      players.add(player);
      return player;
    };
  });

  tearDown(() => flareMediaPlayerFactory = VideoPlayerController.networkUrl);

  testWidgets(
    'a replaced timeline video closes without auto-playing its replacement',
    (tester) async {
      Widget host(String source) => MaterialApp(
        home: Scaffold(
          body: FlareMessageList(
            currentUserId: 'me',
            messages: [
              FlareMessageData(
                id: 'm',
                senderId: 'a',
                senderName: 'A',
                content: FlareVideoContent(
                  url: 'https://media.example/$source.mp4',
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(host('one'));
      await tester.pumpAndSettle();
      tester
          .widget<FlareVideoMessage>(find.byType(FlareVideoMessage))
          .onPlay!();
      await tester.pumpAndSettle();
      expect(players.single.plays, 1);
      await tester.pumpWidget(host('one'));
      await tester.pumpAndSettle();
      expect(players.single.disposals, 0);
      await tester.pumpWidget(host('two'));
      await tester.pumpAndSettle();
      expect(players.single.disposals, 1);
      expect(modal, findsNothing);
      expect(find.byType(FlareMessageList), findsOneWidget);
    },
  );

  void reduce(WidgetTester tester) {
    final platform = tester.binding.platformDispatcher;
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('chat'))),
    );
    unawaited(
      FlareVideoPlayer.present(
        tester.element(find.text('chat')),
        videoSrc: 'https://media.example/movie.mp4',
        title: 'Movie',
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a nested navigator cannot open two root players', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('nested chat')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final origin = tester.element(find.text('nested chat'));
    for (final source in ['first.mp4', 'next.mp4']) {
      unawaited(
        FlareVideoPlayer.present(
          origin,
          videoSrc: 'https://media.example/$source',
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(players, hasLength(1));
    expect(players.single.plays, 1);
    Navigator.of(origin, rootNavigator: true).pop();
    await tester.pumpAndSettle();
    expect(players.single.disposals, 1);
  });

  testWidgets(
    'a second tap cannot mount another player before the barrier paints',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('chat'))),
      );
      final origin = tester.element(find.text('chat'));
      for (final source in ['first.mp4', 'next.mp4']) {
        unawaited(
          FlareVideoPlayer.present(
            origin,
            videoSrc: 'https://media.example/$source',
          ),
        );
      }
      await tester.pumpAndSettle();
      expect(players.single.plays, 1);
      expect(modal, findsOneWidget);
      final route = ModalRoute.of(tester.element(modal))!;
      route.navigator!.removeRoute(route);
      await tester.pump();
      expect(players.single.disposals, 1);
      expect(modal, findsNothing);
    },
  );

  testWidgets(
    'video uses one normal entry and fast exit; pop releases before exit ends',
    (tester) async {
      await open(tester);
      final route = ModalRoute.of(tester.element(modal))!;
      expect(route.transitionDuration, FlareMotion.normal);
      await tester.pump(FlareMotion.normal ~/ 2);
      expect(route.animation!.value, inExclusiveRange(0, 1));
      await tester.pump(FlareMotion.normal ~/ 2);
      expect(players.single.plays, 1);
      expect(route.reverseTransitionDuration, FlareMotion.fast);
      await tester.tap(close);
      await tester.pump();
      expect(players.single.disposals, 1);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(route.animation!.value, inExclusiveRange(0, 1));
      expect(pause, findsNothing);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(route.animation!.value, 0);
      // The route unmounts on the frame following the final zero sample.
      await tester.pump(const Duration(milliseconds: 1));
      expect(modal, findsNothing);
      expect(players.single.disposals, 1);
    },
  );

  testWidgets(
    'back during initialization invalidates a late result on the first frame',
    (tester) async {
      pending = Completer<void>();
      await open(tester);
      await tester.pump(FlareMotion.normal);
      await tester.binding.handlePopRoute();
      await tester.pump();
      pending!.complete();
      await tester.pump();
      expect(players.single.plays, 0);
      expect(players.single.disposals, 1);
      await tester.pumpAndSettle();
      expect(players.single.disposals, 1);
    },
  );

  testWidgets(
    'progress changes the clock without rebuilding controls, header or texture',
    (tester) async {
      await open(tester);
      await tester.pumpAndSettle();
      final header = tester.widget(find.text('Movie'));
      final texture = tester.widget(find.byType(VideoPlayer));
      final key = tester.widget(pause);
      for (var i = 1; i <= 8; i++) {
        final player = players.single;
        player.value = player.value.copyWith(position: Duration(seconds: i));
        await tester.pump();
        expect(find.text('0:0$i / 2:00'), findsOneWidget);
        expect(tester.widget(find.text('Movie')), same(header));
        expect(tester.widget(find.byType(VideoPlayer)), same(texture));
        expect(tester.widget(pause), same(key));
      }
    },
  );

  testWidgets(
    'video commands and semantics switch immediately while the control fades once',
    (tester) async {
      await open(tester);
      await tester.pumpAndSettle();
      await tester.tap(pause);
      await tester.pump();
      expect(players.single.value.isPlaying, isFalse);
      expect(pause, findsNothing);
      expect(play, findsOneWidget);
      double alpha() => tester
          .widgetList<FadeTransition>(
            find.ancestor(of: play, matching: find.byType(FadeTransition)),
          )
          .first
          .opacity
          .value;
      expect(alpha(), lessThan(1));
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(alpha(), inExclusiveRange(0, 1));
      reduce(tester);
      await tester.pump();
      expect(alpha(), 1);
      await tester.tap(play);
      await tester.pump();
      expect(players.single.plays, 2);
      expect(play, findsNothing);
      expect(pause, findsOneWidget);
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pumpAndSettle();
      expect(players.single.plays, 2);
    },
  );

  testWidgets(
    'reduced motion stops an in-flight video route and does not replay',
    (tester) async {
      await open(tester);
      final route = ModalRoute.of(tester.element(modal))!;
      await tester.pump(FlareMotion.normal ~/ 2);
      reduce(tester);
      await tester.pump();
      expect(route.animation!.value, 1);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(players.single.disposals, 1);
    },
  );

  testWidgets(
    'reduced video loading and unknown download progress have no moving or fake values',
    (tester) async {
      reduce(tester);
      pending = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: FlareVideoPlayer(
            show: true,
            videoSrc: 'https://media.example/movie.mp4',
            downloading: true,
            onDownload: () {},
          ),
        ),
      );
      expect(find.text(_strings.loading), findsOneWidget);
      expect(find.bySemanticsLabel(_strings.downloading), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('%')), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      pending!.complete();
      await tester.pumpAndSettle();
      expect(pause, findsOneWidget);
      expect(find.text(_strings.loading), findsNothing);
    },
  );

  testWidgets(
    'a failed or replaced source never resumes or keeps a second player',
    (tester) async {
      Widget source(String value) => MaterialApp(
        home: FlareVideoPlayer(
          show: true,
          videoSrc: 'https://media.example/$value',
        ),
      );
      pending = Completer<void>();
      await tester.pumpWidget(source('first.mp4'));
      final first = pending!;
      pending = null;
      await tester.pumpWidget(source('second.mp4'));
      first.complete();
      await tester.pumpAndSettle();
      expect(players, hasLength(2));
      expect(players.first.disposals, 1);
      expect(players.first.plays, 0);
      expect(players.last.plays, 1);
      players.last.value = players.last.value.copyWith(
        errorDescription: 'cannot decode',
      );
      await tester.pump();
      expect(find.text(_strings.videoLoadFailed), findsOneWidget);
      expect(players.last.disposals, 1);
    },
  );
}
