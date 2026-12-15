import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_media_controller.dart';
import 'package:flare_im_design/src/components/icon_control.dart';
import 'package:flare_im_design/src/components/media_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

// The real ValueNotifier contract, with no platform player or network.
class _Audio extends VideoPlayerController {
  _Audio(Uri source) : super.networkUrl(source);

  @override
  Future<void> initialize() async {
    value = value.copyWith(
      isInitialized: true,
      duration: const Duration(seconds: 8),
    );
  }

  @override
  Future<void> play() async => value = value.copyWith(isPlaying: true);

  @override
  Future<void> pause() async => value = value.copyWith(isPlaying: false);
}

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'only active voice follows playback through pause and resume (reduced=$reduced)',
      (tester) async {
        final platform = tester.binding.platformDispatcher;
        platform.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
          disableAnimations: reduced,
        );
        addTearDown(platform.clearAccessibilityFeaturesTestValue);
        final original = flareMediaPlayerFactory;
        addTearDown(() => flareMediaPlayerFactory = original);
        final players = <_Audio>[];
        flareMediaPlayerFactory = (source) {
          final player = _Audio(source);
          players.add(player);
          return player;
        };
        final media = FlareMediaController();
        addTearDown(media.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FlareMediaScope(
                controller: media,
                child: Column(
                  children: [
                    for (final key in ['first', 'second'])
                      FlareVoicePlaybackMessage(
                        messageId: key,
                        content: FlareAudioContent(
                          url: 'https://media.example/$key.wav',
                          durationSec: 8,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

        final voices = find.byType(FlareVoicePlayer);
        FlareVoicePlayer row(int i) => tester.widget(voices.at(i));
        Future<void> toggle(int i) async {
          await tester.tap(
            find.descendant(
              of: voices.at(i),
              matching: find.byType(FlareIconControl),
            ),
          );
          await tester.pump();
        }

        final untouched = row(1);
        await toggle(0);
        final first = players.single;
        for (final ms in [100, 200, 375, 3000]) {
          first.value = first.value.copyWith(
            position: Duration(milliseconds: ms),
          );
          await tester.pump();
          expect(row(0).progress, closeTo(ms / 8000, .0001));
          expect(row(1), same(untouched));
        }
        await toggle(0);
        expect(first.value.isPlaying, isFalse);
        await tester.pump(FlareMotion.fast);
        expect(row(0).progress, 3 / 8);
        await toggle(0);
        expect(players.single, same(first));
        expect(first.value.isPlaying, isTrue);
        expect(row(0).progress, 3 / 8);
        expect(row(1), same(untouched));

        await toggle(1);
        expect(first.value.isPlaying, isFalse);
        expect(row(0).progress, 0);
        expect(row(1).playing, isTrue);
        final previous = row(0);
        final second = players.last;
        second.value = second.value.copyWith(
          position: const Duration(seconds: 2),
        );
        await tester.pump();
        expect(row(1).progress, .25);
        expect(row(0), same(previous));
      },
    );
  }
}
