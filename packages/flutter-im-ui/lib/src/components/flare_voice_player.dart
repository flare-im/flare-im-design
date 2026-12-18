import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_content_transition.dart';
import 'flare_overlay.dart' show flareReduceMotion;
import 'flare_voice_seek_bar.dart';
import 'icon_control.dart';

/// Voice-message player bubble — a play/pause control, a seekable waveform, an
/// elapsed/total time readout, a playback-speed pill, and an optional
/// speech-to-text transcript. Renders as an inbound bubble by default; when
/// [outbound] it tints toward the brand selection colour and mirrors its
/// corner radius. Spec: Message/VoicePlayer (`FlareVoicePlayer`).
///
/// A tap on the waveform seeks there ([onSeek]); a drag shows where it will
/// land and seeks once on release. The speed pill shows only with
/// [onCycleSpeed]. [loading] puts progress in the play control; [failed] says
/// the message could not be played, and the control retries ([onToggle]).
class FlareVoicePlayer extends StatelessWidget {
  const FlareVoicePlayer({
    super.key,
    required this.durationLabel,
    this.fileName,
    this.elapsedLabel,
    this.progress = 0,
    this.playing = false,
    this.amplitudes = const [],
    this.speed = 1,
    this.transcript,
    this.transcriptOpen = false,
    this.unplayed = false,
    this.outbound = false,
    this.onToggle,
    this.onSeek,
    this.onCycleSpeed,
    this.onToggleTranscript,
    this.loading = false,
    this.failed = false,
    this.framed = true,
  });

  final String durationLabel;
  final String? fileName;
  final String? elapsedLabel;
  final double progress;
  final bool playing;
  final List<double> amplitudes;
  final double speed;
  final String? transcript;
  final bool transcriptOpen;
  final bool unplayed;
  final bool outbound;
  final VoidCallback? onToggle;
  final void Function(double ratio)? onSeek;
  final VoidCallback? onCycleSpeed;
  final VoidCallback? onToggleTranscript;

  /// The message is being loaded: progress in place of the play glyph.
  final bool loading;

  /// The message could not be played: the time says so and the control
  /// retries.
  final bool failed;

  /// True draws the player as its own bubble; false fills the message bubble
  /// that frames it (the timeline's voice message), whose colours it takes.
  final bool framed;

  static const int _barCount = 32;

  List<double> _bars() {
    final out = List<double>.filled(_barCount, 0);
    for (var i = 0; i < _barCount; i++) {
      if (amplitudes.isEmpty) {
        out[i] = 0.5 + 0.5 * math.sin(i / _barCount * math.pi * 4);
      } else {
        out[i] = amplitudes[i % amplitudes.length].clamp(0.0, 1.0);
      }
    }
    return out;
  }

  String _speedLabel() {
    if (speed == speed.roundToDouble()) {
      return '${speed.toInt()}×';
    }
    return '${speed.toStringAsFixed(1)}×';
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final bg = outbound ? colors.bgSelected : colors.bgPrimary;
    final border = outbound
        ? colors.primary.withValues(alpha: 0.24)
        : colors.borderPrimary;
    final radius = outbound
        ? const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(16),
          );

    final strings = FlareStrings.of(context);
    final timeLabel = failed
        ? strings.voicePlaybackFailed
        : (playing && elapsedLabel != null)
        ? elapsedLabel!
        : durationLabel;

    return Container(
      constraints: const BoxConstraints(maxWidth: 300),
      // The play control and the transcript toggle are touch targets tall;
      // the padding above them, and below the last one, gives the difference
      // back. An open transcript ends the bubble with plain text. Inside a
      // message bubble the bubble's own padding frames it.
      padding: framed
          ? EdgeInsets.fromLTRB(
              FlareSizes.spacing2sm,
              FlareSizes.spacing2sm - _targetInset,
              FlareSizes.spacing2sm,
              FlareSizes.spacing2sm - _targetInset,
            )
          : EdgeInsets.zero,
      decoration: framed
          ? BoxDecoration(
              color: bg,
              borderRadius: radius,
              border: Border.all(color: border),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (fileName case final name? when name.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: FlareSizes.spacingSm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: FlareSizes.spacingXs,
                children: [
                  FlareIcon(
                    'waveform',
                    size: FlareSizes.iconSizeSm,
                    color: !framed && outbound
                        ? colors.messageOutgoingForeground
                        : colors.textPrimary,
                  ),
                  Flexible(
                    child: Text(
                      name,
                      style: TextStyle(
                        color: !framed && outbound
                            ? colors.messageOutgoingForeground
                            : colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              // The target's trailing inset is the gap to the waveform.
              _playButton(colors, strings, flareReduceMotion(context)),
              if (!failed) ...[
                Expanded(child: _waveform(colors)),
                const SizedBox(width: FlareSizes.spacingSm),
              ],
              Flexible(
                flex: failed ? 1 : 0,
                child: Text(
                  timeLabel,
                  style: TextStyle(
                    color: !framed && outbound
                        ? colors.messageOutgoingForeground
                        : colors.textPrimary,
                    fontSize: FlareSizes.fontSizeMd,
                    fontWeight: FontWeight.w400,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (unplayed && !playing && !failed) ...[
                const SizedBox(width: FlareSizes.spacingXs),
                Semantics(
                  label: strings.voiceUnplayed,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.error,
                    ),
                    child: const SizedBox.square(dimension: 6),
                  ),
                ),
              ],
              if (!failed && onCycleSpeed != null) ...[
                const SizedBox(width: FlareSizes.spacingSm),
                _speedPill(colors),
              ],
            ],
          ),
          // The row is a touch target tall; its lower inset and the toggle's
          // own inset are the gap above the transcript toggle.
          if (transcript != null) ...[
            // A text button a touch target tall, named by its own label.
            Semantics(
              container: true,
              button: true,
              enabled: onToggleTranscript != null,
              child: GestureDetector(
                onTap: onToggleTranscript,
                behavior: HitTestBehavior.opaque,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: FlareSizes.touchTarget,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.description_outlined,
                        size: 14,
                        color: colors.primaryText,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          transcriptOpen
                              ? strings.hideTranscript
                              : strings.showTranscript,
                          style: TextStyle(
                            color: colors.primaryText,
                            fontSize: FlareSizes.fontSizeSm,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _transcript(context, colors),
          ],
        ],
      ),
    );
  }

  Widget _transcript(BuildContext context, FlareColors colors) {
    final body = !transcriptOpen
        ? const SizedBox.shrink()
        : Container(
            margin: const EdgeInsets.only(top: FlareSizes.spacingSm),
            padding: EdgeInsets.only(
              top: FlareSizes.spacingSm,
              bottom: framed ? _targetInset : 0,
            ),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: colors.borderPrimary,
                  style: BorderStyle.solid,
                ),
              ),
            ),
            child: Text(
              transcript!,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                height: FlareSizes.lineHeightNormal,
              ),
            ),
          );
    if (flareReduceMotion(context)) return body;
    return AnimatedSize(
      alignment: AlignmentDirectional.topStart,
      duration: transcriptOpen ? FlareMotion.normal : FlareMotion.fast,
      curve: transcriptOpen ? FlareMotion.normalCurve : FlareMotion.fastCurve,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        heightFactor: 1,
        child: body,
      ),
    );
  }

  /// The prototype's 44 play key around a 34 disc (`.vo-play:before`, inset 5).
  static const double _key = FlareSizes.touchTargetMin;
  static const double _disc = 34;
  static const double _glyph = 18;

  /// How far the play control's touch target reaches past its key.
  static const double _targetInset = (FlareSizes.touchTarget - _key) / 2;

  Widget _playButton(FlareColors colors, FlareStrings strings, bool still) {
    // In a message bubble the disc is the bubble's accent (white on an
    // outgoing bubble), the glyph whichever of white or the brand reads on it.
    final glyphColor =
        framed ||
            ThemeData.estimateBrightnessForColor(colors.primary) ==
                Brightness.dark
        ? Colors.white
        : colors.messageOutgoingBackground;
    return FlareIconControl(
      label: loading
          ? strings.loading
          : failed
          ? strings.retry
          : playing
          ? strings.pause
          : strings.play,
      onTap: onToggle,
      // No tooltip: a long press on a voice message belongs to its bubble.
      tooltip: false,
      alignment: AlignmentDirectional.centerStart,
      child: SizedBox(
        width: _key,
        height: _key,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: _disc,
              height: _disc,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: framed ? null : colors.primary,
                gradient: framed
                    ? LinearGradient(
                        colors: [
                          colors.primary,
                          colors.primary.withValues(alpha: 0.82),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
              ),
              child: FlareContentTransition(
                changeKey: (loading, failed, playing),
                motion: FlareContentMotion.peer,
                child: loading
                    ? still
                          ? FlareIcon('clock', size: _glyph, color: glyphColor)
                          : SizedBox.square(
                              dimension: _glyph,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: glyphColor,
                              ),
                            )
                    : FlareIcon.themed(
                        failed
                            ? 'refresh'
                            : playing
                            ? 'pause'
                            : 'play',
                        filled: !failed,
                        size: _glyph,
                        color: glyphColor,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _waveform(FlareColors colors) => FlareVoiceSeekBar(
    levels: _bars(),
    progress: progress,
    accent: colors.primary,
    onSeek: onSeek,
  );

  /// The prototype's 44 square speed key in accent text.
  Widget _speedPill(FlareColors colors) {
    return Semantics(
      container: true,
      button: true,
      label: _speedLabel(),
      excludeSemantics: true,
      onTap: onCycleSpeed,
      child: GestureDetector(
        onTap: onCycleSpeed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox.square(
          dimension: FlareSizes.touchTargetMin,
          child: Center(
            child: Text(
              _speedLabel(),
              style: TextStyle(
                color: !framed && outbound
                    ? colors.messageOutgoingForeground
                    : colors.primaryText,
                fontSize: FlareSizes.fontSizeMd,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
