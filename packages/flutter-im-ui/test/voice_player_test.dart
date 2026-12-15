import 'package:flare_im_design/flare_im_ui.dart';
import 'package:flare_im_design/src/components/flare_stroke_glyph.dart';
import 'package:flare_im_design/src/components/voice_waveform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'glyph_finder.dart';

/// D5: a solid play triangle; bars in the accent, played in full, the rest
/// at .76 while idle and .34 once playback moves.
void main() {
  testWidgets(
    'transcript reveals vertically without cutting the line from the side',
    (tester) async {
      Widget host(bool open) => MaterialApp(
        home: Scaffold(
          body: FlareVoicePlayer(
            durationLabel: '0:07',
            transcript: 'The meeting starts at two.',
            transcriptOpen: open,
          ),
        ),
      );
      await tester.pumpWidget(host(false));
      await tester.pumpWidget(host(true));
      await tester.pump(FlareMotion.normal ~/ 2);
      final line = find.text('The meeting starts at two.');
      final size = find.ancestor(of: line, matching: find.byType(AnimatedSize));
      expect(
        tester.getSize(size).width,
        greaterThanOrEqualTo(tester.getSize(line).width),
      );
    },
  );

  testWidgets(
    'play state changes immediately and progress never restarts the glyph',
    (tester) async {
      var toggles = 0;
      Widget player(bool playing, double progress) => MaterialApp(
        home: Scaffold(
          body: FlareVoicePlayer(
            durationLabel: '0:07',
            progress: progress,
            playing: playing,
            onToggle: () => toggles++,
          ),
        ),
      );
      await tester.pumpWidget(player(false, 0));
      await tester.pumpWidget(player(true, .25));
      final pause = strokeGlyph('pause');
      double alpha() => tester
          .widgetList<FadeTransition>(
            find.ancestor(of: pause, matching: find.byType(FadeTransition)),
          )
          .first
          .opacity
          .value;
      expect(strokeGlyph('play'), findsNothing);
      expect(alpha(), lessThan(1));
      await tester.tap(pause);
      expect(toggles, 1);
      await tester.pump(FlareMotion.fast ~/ 2);
      final middle = alpha();
      await tester.pumpWidget(player(true, .65));
      expect(alpha(), middle);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(alpha(), 1);
      await tester.pumpWidget(player(false, .65));
      expect(strokeGlyph('play'), findsOneWidget);
      expect(pause, findsNothing);
    },
  );

  testWidgets(
    'transcript grows locally, collapses, and disappears on revocation',
    (tester) async {
      final platform = tester.binding.platformDispatcher;
      addTearDown(platform.clearAccessibilityFeaturesTestValue);
      Widget player(bool open, {String? text = 'Transcript'}) => MaterialApp(
        home: Scaffold(
          body: FlareVoicePlayer(
            durationLabel: '0:07',
            transcript: text,
            transcriptOpen: open,
            onToggleTranscript: () {},
          ),
        ),
      );
      double height() => tester.getSize(find.byType(FlareVoicePlayer)).height;
      await tester.pumpWidget(player(false));
      final initial = height();
      final anchor = tester.getCenter(strokeGlyph('play'));
      await tester.pumpWidget(player(true));
      expect(height(), initial);
      await tester.pump(FlareMotion.normal ~/ 2);
      final partial = height();
      await tester.pump(FlareMotion.normal ~/ 2);
      final full = height();
      expect(partial, inExclusiveRange(initial, full));
      expect(tester.getCenter(strokeGlyph('play')), anchor);
      await tester.pumpWidget(player(false));
      expect(find.text('Transcript'), findsNothing);
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(height(), inExclusiveRange(initial, full));
      await tester.pump(FlareMotion.fast ~/ 2);
      expect(height(), initial);
      await tester.pumpWidget(player(true));
      await tester.pump(FlareMotion.normal ~/ 2);
      platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      await tester.pump();
      expect(height(), full);
      await tester.pumpWidget(player(true, text: null));
      expect(find.text('Transcript'), findsNothing);
      expect(height(), lessThan(initial));
    },
  );

  testWidgets('loading with reduced motion keeps its static state', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    platform.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FlareVoicePlayer(durationLabel: '0:07', loading: true),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel(const FlareStrings().loading), findsWidgets);
  });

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
