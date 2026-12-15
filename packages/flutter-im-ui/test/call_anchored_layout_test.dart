import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flare_im_design/flare_im_ui.dart';

import 'glyph_finder.dart';

void main() {
  testWidgets('video header stays above picture and controls stay at bottom', (
    tester,
  ) async {
    for (final size in [const Size(720, 600), const Size(320, 640)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlareCallView(
              peerName: 'Peer',
              mode: FlareCallMode.video,
              state: FlareCallState.connected,
              durationLabel: '01:02',
              videoContent: const ColoredBox(color: Colors.black),
              localVideoContent: const ColoredBox(color: Colors.blue),
              onToggleMute: () {},
              onHangup: () {},
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(find.text('Peer')).dy, lessThan(80));
      expect(
        tester.getBottomLeft(find.byType(FlareCallControls)).dy,
        greaterThan(size.height - 40),
      );
      expect(
        tester.getTopLeft(find.byType(FlareCallControls)).dy,
        greaterThan(size.height / 2),
      );
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });
  testWidgets('a long press or a right click opens that key\'s own list', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(720, 600));
    final opened = <FlareCallDeviceKind>[];
    var mutes = 0;
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: FlareCallControls(
              mode: FlareCallMode.audio,
              speakerPicker: true,
              microphoneName: 'Built-in',
              speakerName: 'Headset',
              onToggleMute: () => mutes++,
              onPickDevices: (anchor, kind) {
                opened.add(kind);
                FlareCallDevicePicker.showAnchored(
                  anchor,
                  builder: (_) => FlareCallDevicePicker(
                    permission: FlareCapabilityState.available,
                    permissionText: '',
                    groups: [
                      FlareCallDeviceGroup(
                        kind: kind,
                        label: kind.name,
                        selectedId: 'a',
                        devices: const [
                          FlareCallDevice(id: 'a', label: 'Built-in'),
                          FlareCallDevice(id: 'b', label: 'USB'),
                        ],
                      ),
                    ],
                    onSelect: (_, id) => chosen = id,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    // The captions name the devices in use; no chevrons.
    expect(find.text('Built-in'), findsOneWidget);
    expect(find.text('Headset'), findsOneWidget);
    expect(strokeGlyph('chevron-up'), findsNothing);

    final mic = find.byTooltip('麦克风 · Built-in');
    final speaker = find.byTooltip('扬声器 · Headset');

    // A tap keeps the key's own job.
    await tester.tap(mic);
    await tester.pumpAndSettle();
    expect(mutes, 1);
    expect(opened, isEmpty);

    // A long press on the microphone lists microphones only, above the key.
    await tester.longPress(mic);
    await tester.pumpAndSettle();
    expect(opened, [FlareCallDeviceKind.microphone]);
    expect(mutes, 1);
    expect(find.text('microphone'), findsOneWidget);
    expect(find.text('speaker'), findsNothing);
    expect(
      tester.getBottomLeft(find.byType(FlareCallDevicePicker)).dy,
      lessThan(tester.getTopLeft(mic).dy),
    );
    await tester.tap(find.text('USB'));
    expect(chosen, 'b');
    await tester.tapAt(const Offset(16, 16));
    await tester.pumpAndSettle();

    // A right click on the speaker lists speakers only.
    await tester.tap(speaker, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(opened.last, FlareCallDeviceKind.speaker);
    expect(find.text('speaker'), findsOneWidget);
    expect(find.text('microphone'), findsNothing);
    await tester.tapAt(const Offset(16, 16));
    await tester.pumpAndSettle();
    expect(find.byType(FlareCallDevicePicker), findsNothing);

    // The whole key takes the long press: its caption too.
    await tester.longPress(find.text('Headset'));
    await tester.pumpAndSettle();
    expect(opened.last, FlareCallDeviceKind.speaker);
    expect(find.text('speaker'), findsOneWidget);
    await tester.tapAt(const Offset(16, 16));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}
