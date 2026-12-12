import 'dart:io';
import 'dart:typed_data' show ByteData;

import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/action_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

// An audio call can be switched to video: the call keys draw a "switch to
// video" key after the speaker when the host supplies onStartVideo, never in a
// video call; the one-to-one and the group call screens forward it.

const _strings = FlareStrings();

Widget _host(Widget child, {FlareStrings strings = _strings}) => MaterialApp(
  home: FlareStringsScope(
    strings: strings,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: SizedBox(width: 390, height: 844, child: child),
    ),
  ),
);

/// The keys' names, in display order.
List<String> _keys(WidgetTester tester) => tester
    .widgetList<IconButton>(find.byType(IconButton))
    .map((button) => button.tooltip ?? '')
    .toList();

void main() {
  testWidgets(
    'stands above the microphone row in an audio call, asks the host',
    (tester) async {
      var asked = 0;
      await tester.pumpWidget(
        _host(
          FlareCallControls(
            mode: FlareCallMode.audio,
            onToggleMute: () {},
            onToggleSpeaker: () {},
            onAddMember: () {},
            onHangup: () {},
            onStartVideo: () => asked++,
          ),
        ),
      );
      expect(_keys(tester), [
        _strings.callSwitchToVideo,
        _strings.addMember,
        _strings.microphone,
        _strings.hangUp,
        _strings.speaker,
      ]);
      // The video glyph, captioned by the strings table.
      final key = find.byTooltip(_strings.callSwitchToVideo);
      expect(
        find.descendant(
          of: key,
          matching: find.byIcon(flareIconGlyph('video')),
        ),
        findsOneWidget,
      );
      expect(find.text(_strings.callSwitchToVideo), findsOneWidget);
      await tester.tap(key);
      expect(asked, 1);
    },
  );

  testWidgets('is not drawn in a video call, nor without onStartVideo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(FlareCallControls(mode: FlareCallMode.video, onStartVideo: () {})),
    );
    expect(find.byTooltip(_strings.callSwitchToVideo), findsNothing);

    await tester.pumpWidget(
      _host(const FlareCallControls(mode: FlareCallMode.audio)),
    );
    expect(_keys(tester), [
      _strings.microphone,
      _strings.hangUp,
      _strings.speaker,
    ]);
  });

  testWidgets('is labelled from the host strings', (tester) async {
    await tester.pumpWidget(
      _host(
        FlareCallControls(mode: FlareCallMode.audio, onStartVideo: () {}),
        strings: flareStringsEnglish,
      ),
    );
    expect(flareStringsEnglish.callSwitchToVideo, 'Switch to video');
    expect(_strings.callSwitchToVideo, '切换到视频');
    expect(find.byTooltip('Switch to video'), findsOneWidget);
  });

  // Measured in Roboto from the Flutter SDK: the test font draws every glyph
  // a full em wide, so no caption would fit.
  final roboto = File(
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
    'material_fonts/Roboto-Regular.ttf',
  );
  testWidgets(
    'its English caption is never cut on a 360 wide phone',
    skip: !roboto.existsSync(),
    (tester) async {
      await tester.runAsync(
        () => (FontLoader(
          'Roboto',
        )..addFont(roboto.readAsBytes().then(ByteData.sublistView))).load(),
      );
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          FlareCallControls(
            mode: FlareCallMode.audio,
            onAddMember: () {},
            onStartVideo: () {},
          ),
          strings: flareStringsEnglish,
        ),
      );
      final caption = tester.renderObject<RenderParagraph>(
        find.text('Switch to video'),
      );
      // A key-wide slot fits it on two lines rather than "Switch to v…".
      expect(caption.didExceedMaxLines, isFalse);
    },
  );

  testWidgets('the call screens forward it in audio calls only', (
    tester,
  ) async {
    Widget oneToOne(FlareCallMode mode, VoidCallback onStartVideo) =>
        FlareCallView(
          peerName: '周屿',
          mode: mode,
          state: FlareCallState.connected,
          onStartVideo: onStartVideo,
        );
    Widget group(FlareCallMode mode, VoidCallback onStartVideo) =>
        FlareGroupCallView(
          participants: const [FlareCallParticipant(id: 'a', name: 'A')],
          mode: mode,
          state: FlareCallState.connected,
          onStartVideo: onStartVideo,
        );
    for (final screen in [oneToOne, group]) {
      var asked = 0;
      await tester.pumpWidget(
        _host(screen(FlareCallMode.audio, () => asked++)),
      );
      await tester.tap(find.byTooltip(_strings.callSwitchToVideo));
      expect(asked, 1);

      await tester.pumpWidget(_host(screen(FlareCallMode.video, () {})));
      expect(find.byTooltip(_strings.callSwitchToVideo), findsNothing);
    }
  });
}
