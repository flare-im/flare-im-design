import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_stroke_glyph.dart';
import 'package:flare_im_design/src/components/voice_waveform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

/// D5: a solid play triangle; bars in the accent, played in full, the rest
/// at .76 while idle and .34 once playback moves.
void main() {
  Widget host(double progress, {bool playing = false}) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 300,
        child: FlareVoicePlayer(
          durationLabel: '0:07',
          progress: progress,
          playing: playing,
          amplitudes: const [0.4, 0.8, 0.6, 1],
          onToggle: () {},
        ),
      ),
    ),
  );

  FlareVoiceWaveform wave(WidgetTester tester) =>
      tester.widget<FlareVoiceWaveform>(find.byType(FlareVoiceWaveform));

  testWidgets('idle: a solid triangle and every bar at .76', (tester) async {
    await tester.pumpWidget(host(0));
    final play = tester.widget<CustomPaint>(strokeGlyph('play'));
    expect((play.painter! as FlareStrokeGlyph).filled, isTrue);
    final accent = FlareColors.light.primary;
    expect(wave(tester).filled, 0);
    expect(wave(tester).color, accent.withValues(alpha: 0.76));
  });

  testWidgets('half played: played bars in full, the rest at .34', (
    tester,
  ) async {
    await tester.pumpWidget(host(0.5, playing: true));
    expect(strokeGlyph('play'), findsNothing);
    final pause = tester.widget<CustomPaint>(strokeGlyph('pause'));
    expect((pause.painter! as FlareStrokeGlyph).filled, isTrue);
    final accent = FlareColors.light.primary;
    expect(wave(tester).filled, greaterThan(0));
    expect(wave(tester).filledColor, accent);
    expect(wave(tester).color, accent.withValues(alpha: 0.34));
  });
}
