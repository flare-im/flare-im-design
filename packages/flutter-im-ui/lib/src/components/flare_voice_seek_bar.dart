import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'voice_waveform.dart';

/// The waveform as a seek bar: a tap seeks there; a drag shows where it will
/// land and seeks once, on release. Its width comes from the row, so it reads
/// its own size rather than asking for constraints (a message bubble measures
/// its content). Internal, shared by message bubbles and recording previews.
class FlareVoiceSeekBar extends StatefulWidget {
  const FlareVoiceSeekBar({
    super.key,
    required this.levels,
    required this.progress,
    required this.accent,
    this.onSeek,
    this.previewDurationMs,
  });

  final List<double> levels;
  final double progress;

  /// Recording previews show both clocks and step in tenths of a second.
  /// Message bubbles keep their compact percentage control.
  final int? previewDurationMs;

  /// The bars' colour: played bars in full, the rest dimmed (D5).
  final Color accent;
  final void Function(double ratio)? onSeek;

  @override
  State<FlareVoiceSeekBar> createState() => _VoiceSeekBarState();
}

class _VoiceSeekBarState extends State<FlareVoiceSeekBar> {
  /// Where a drag would seek to, while it lasts.
  double? _dragging;
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  double _ratio(Offset local) {
    final width = context.size?.width ?? 0;
    return width <= 0 ? 0 : (local.dx / width).clamp(0.0, 1.0);
  }

  String _value(double ratio) {
    final duration = widget.previewDurationMs;
    if (duration == null) return '${(ratio * 100).round()}%';
    final position = (ratio * duration).round();
    String clock(int ms) => '${flareVoiceClock(ms ~/ 1000)}.${ms ~/ 100 % 10}';
    return FlareStrings.of(context).voicePreviewTime
        .replaceAll('{elapsed}', clock(position))
        .replaceAll('{remaining}', clock(duration - position));
  }

  Widget _preview(Widget bars, int duration, double ratio) {
    final position = (ratio * duration).round();
    final colors = FlareColors.of(context);
    return Container(
      constraints: BoxConstraints(
        minHeight: Theme.of(context).platform == TargetPlatform.android
            ? FlareSizes.touchTarget
            : FlareSizes.touchTargetMin,
      ),
      foregroundDecoration: _focus.hasFocus
          ? BoxDecoration(border: Border.all(color: widget.accent))
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bars,
          ExcludeSemantics(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: FlareSizes.fontSizeMd,
                color: colors.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: Wrap(
                spacing: 6,
                children: [
                  Text(flareVoiceClock(position ~/ 1000)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('−'),
                      Text(
                        flareVoiceClock((duration - position + 999) ~/ 1000),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seek = widget.onSeek;
    final at = widget.progress.clamp(0.0, 1.0);
    final shown = _dragging ?? at;
    final duration = widget.previewDurationMs;
    final delta = duration == null || duration == 0 ? .1 : 100 / duration;
    final step = (at + delta).clamp(0.0, 1.0);
    final back = (at - delta).clamp(0.0, 1.0);
    final bars = FlareVoiceWaveform(
      levels: widget.levels,
      // Idle, every bar at .76; once playback moves, the rest at .34.
      color: widget.accent.withValues(alpha: shown > 0 ? 0.34 : 0.76),
      filledColor: widget.accent,
      filled: (shown * widget.levels.length).round(),
      maxHeight: 26,
    );
    final track = Semantics(
      slider: seek != null,
      label: duration == null
          ? null
          : FlareStrings.of(context).voicePreviewPosition,
      value: _value(shown),
      increasedValue: seek == null ? null : _value(step),
      decreasedValue: seek == null ? null : _value(back),
      onIncrease: seek == null ? null : () => seek(step),
      onDecrease: seek == null ? null : () => seek(back),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: duration == null || seek == null
            ? null
            : (_) => _focus.requestFocus(),
        onTapUp: seek == null ? null : (d) => seek(_ratio(d.localPosition)),
        onHorizontalDragStart: seek == null
            ? null
            : (d) => setState(() => _dragging = _ratio(d.localPosition)),
        onHorizontalDragUpdate: seek == null
            ? null
            : (d) => setState(() => _dragging = _ratio(d.localPosition)),
        onHorizontalDragEnd: seek == null
            ? null
            : (_) {
                final to = _dragging;
                setState(() => _dragging = null);
                if (to != null) seek(to);
              },
        onHorizontalDragCancel: seek == null
            ? null
            : () => setState(() => _dragging = null),
        child: duration == null ? bars : _preview(bars, duration, shown),
      ),
    );
    if (duration == null || seek == null) return track;
    return Focus(
      focusNode: _focus,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          seek(step);
        } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          seek(back);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: track,
    );
  }
}
