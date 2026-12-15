import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show ViewFocusEvent, ViewFocusState;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../models/directory_data.dart';
import '../strings/flare_composer_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_button.dart';
import 'flare_hit_slop.dart';
import 'flare_media_controller.dart';
import 'flare_voice_seek_bar.dart';
import 'voice_waveform.dart';

part 'composer/voice_capture.dart';

/// Local capture only. The host owns sending and retains the file on success
/// until the host has copied or uploaded it. No message is sent on keyboard exit.
///
/// At rest the bar says how long a recording may be ([limitSeconds]). Discard,
/// and the keyboard key once there is a recording, ask in place first; a
/// recording shorter than a quarter second says so and cannot be sent. At the
/// limit the recording stops and is sent through [onSend], as the send key
/// would; a refused send keeps it to retry.
/// Paused clips have a seekable preview. Arrow keys move by 100 ms.
class FlareInlineVoice extends StatefulWidget {
  const FlareInlineVoice({
    super.key,
    required this.onKeyboard,
    required this.onSend,
    this.disabled = false,
    this.sendBlocked = false,
  }) : _capture = null;

  FlareInlineVoice._bar({
    required VoiceCapture capture,
    required this.onKeyboard,
    required this.onSend,
    required this.sendBlocked,
  }) : disabled = false,
       _capture = capture,
       super(key: ObjectKey(capture));

  final VoiceCapture? _capture;
  final VoidCallback onKeyboard;
  final Future<bool> Function(String path, int durationMs) onSend;
  final bool disabled;

  /// Block manual and time-limit sends while keeping the local recording.
  final bool sendBlocked;

  /// The longest recording, in seconds (16 kHz mono PCM).
  static const int limitSeconds = 65;
  @override
  State<FlareInlineVoice> createState() => _FlareInlineVoiceState();
}

/// What a discard asked in place leads to once confirmed.
enum _Discard { discard, keyboard }

/// Composer-only entry point. The standalone bar owns its own recording.
Widget voiceDraftBar({
  required VoiceCapture capture,
  required VoidCallback onKeyboard,
  required Future<bool> Function(String, int) onSend,
  required bool sendBlocked,
}) => FlareInlineVoice._bar(
  capture: capture,
  onKeyboard: onKeyboard,
  onSend: onSend,
  sendBlocked: sendBlocked,
);

class _FlareInlineVoiceState extends State<FlareInlineVoice> {
  late VoiceCapture _voice;
  _Discard? _confirm;

  double get _buttonSize => Theme.of(context).platform == TargetPlatform.android
      ? FlareSizes.touchTarget
      : FlareSizes.touchTargetMin;
  bool get _sendBlocked => widget.disabled || widget.sendBlocked;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _voice =
        widget._capture ??
        VoiceCapture(
          onLimit: () => unawaited(_finish()),
          onInterrupt: () => unawaited(_pause()),
        );
    _voice.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _unbind() {
    _voice.removeListener(_refresh);
    if (widget._capture == null) _voice.dispose();
  }

  @override
  void didUpdateWidget(FlareInlineVoice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disabled && !oldWidget.disabled) {
      _clear();
    }
  }

  @override
  void dispose() {
    _unbind();
    super.dispose();
  }

  void _clear() {
    if (widget._capture != null) {
      widget.onKeyboard();
      return;
    }
    _unbind();
    _bind();
    setState(() => _confirm = null);
  }

  Future<bool> _pause() => _voice.pause(FlareStrings.of(context));

  Future<void> _finish() async {
    if (await _pause() && mounted) await _send();
  }

  void _start() {
    if (!widget.disabled) unawaited(_voice.start(FlareStrings.of(context)));
  }

  void _preview([double? ratio]) {
    final path = _voice._path;
    if (path == null || _voice.busy || !_voice.paused || widget.disabled)
      return;
    unawaited(_voice._player.previewRecording(path, ratio));
  }

  Future<void> _askDiscard(_Discard then) async {
    if (_voice.recording) await _pause();
    if (mounted) setState(() => _confirm = then);
  }

  void _confirmDiscard() {
    final keyboard = _confirm == _Discard.keyboard;
    _clear();
    if (keyboard && widget._capture == null) widget.onKeyboard();
  }

  Future<void> _send() async {
    if (_sendBlocked || _confirm != null) return;
    // The bar can be unmounted by a chat switch while the host decides.
    final close = widget._capture == null ? null : widget.onKeyboard;
    final sent = await _voice.submit(FlareStrings.of(context), (
      path,
      ms,
    ) async {
      if (!mounted || _sendBlocked) return false;
      return widget.onSend(path, ms);
    });
    if (!sent) return;
    if (close != null) {
      close();
    } else if (mounted) {
      _clear();
      widget.onKeyboard();
    }
  }

  Widget _button(
    IconData icon,
    String label,
    VoidCallback? action, {
    bool accent = false,
    String? disabledReason,
  }) => IconButton(
    tooltip: label,
    onPressed: action,
    autofocus:
        widget._capture != null &&
        label == FlareStrings.of(context).inlineVoicePause,
    iconSize: flareControlIconSize(context),
    constraints: BoxConstraints.tightFor(
      width: _buttonSize,
      height: _buttonSize,
    ),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      backgroundColor: Colors.transparent,
      foregroundColor: accent ? FlareColors.of(context).primary : null,
    ),
    icon: Semantics(hint: disabledReason, child: Icon(icon)),
  );

  List<Widget> _notes(
    FlareColors colors,
    FlareStrings strings,
    String? offline,
  ) {
    final copy = FlareComposerStrings.of(context);
    final note = switch (_voice) {
      _ when _voice._player.previewFailed => strings.voicePlaybackFailed,
      _ when _voice.error != null => _voice.error,
      _ when _voice.paused && _voice.tooShort =>
        widget._capture == null ? strings.voiceTooShort : copy.pausedShort,
      _ when _voice.paused && _voice.interrupted => copy.paused,
      _ => null,
    };
    return [
      if (_voice.recording && _voice.remaining <= 10 && !_sendBlocked)
        Text(copy.remaining(_voice.remaining)),
      if (note != null)
        Text(
          note,
          style: TextStyle(
            color: _voice.error != null || _voice._player.previewFailed
                ? colors.errorText
                : colors.textSecondary,
            fontSize: flarePhoneControls(context) ? 17 : FlareSizes.fontSizeXl,
          ),
        ),
      if (offline != null &&
          (_voice.error == null || _voice.recording || _voice.paused))
        Semantics(
          liveRegion: true,
          child: Text(
            offline,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.warningText,
              fontSize: FlareSizes.fontSizeMd,
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final confirm = _confirm;
    final offline = widget.sendBlocked
        ? FlareComposerStrings.of(context).voiceOffline
        : null;
    return Focus(
      canRequestFocus: false,
      onFocusChange: (focused) {
        if (!focused && mounted && _voice.recording) _voice.interrupt();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
            decoration: BoxDecoration(
              color: colors.bgPrimary,
              border: Border.all(color: colors.borderPrimary),
              borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
            ),
            child: confirm != null
                ? _confirmRow(colors, strings)
                : LayoutBuilder(
                    builder: (_, constraints) => _controls(
                      constraints.maxWidth,
                      colors,
                      strings,
                      offline,
                    ),
                  ),
          ),
          ..._notes(colors, strings, offline),
        ],
      ),
    );
  }

  Widget _controls(
    double width,
    FlareColors colors,
    FlareStrings strings,
    String? offline,
  ) {
    final started = _voice.recording || _voice.paused;
    final canResume = _voice.paused && !_voice.atLimit;
    final preview = _voice.paused
        ? FlareVoiceSeekBar(
            levels: _voice.levels,
            progress: _voice.duration == 0
                ? 0
                : _voice._player.previewPositionMs / _voice.duration,
            previewDurationMs: _voice.duration,
            accent: colors.primary,
            onSeek: _voice.busy || _voice.duration == 0 ? null : _preview,
          )
        : null;
    // Allow nine clock characters between the 44-point controls.
    final clocks =
        MediaQuery.textScalerOf(context).scale(FlareSizes.fontSizeMd) * 9 + 6;
    final stacked =
        preview != null && width < (canResume ? 5 : 4) * _buttonSize + clocks;
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _button(
          flareIconGlyph('keyboard'),
          strings.inlineVoiceKeyboard,
          _voice.sending || (_voice.busy && _voice.duration > 0)
              ? null
              : started
              ? () => unawaited(_askDiscard(_Discard.keyboard))
              : () {
                  _clear();
                  if (widget._capture == null) widget.onKeyboard();
                },
        ),
        if (!_voice.paused)
          _button(
            flareIconGlyph(_voice.recording ? 'pause' : 'mic'),
            _voice.recording
                ? strings.inlineVoicePause
                : strings.inlineVoiceStart,
            _voice.busy || widget.disabled
                ? null
                : () => _voice.recording ? _pause() : _start(),
            accent: true,
          )
        else
          _button(
            flareIconGlyph(_voice._player.previewPlaying ? 'pause' : 'play'),
            strings.inlineVoicePreview,
            _voice.busy || _voice._player.previewLoading ? null : _preview,
          ),
        ..._meter(colors, strings, preview, stacked),
        if (canResume)
          _button(
            flareIconGlyph('mic'),
            strings.inlineVoiceResume,
            _voice.busy ? null : _start,
            accent: true,
          ),
        if (started)
          _button(
            flareIconGlyph('delete'),
            strings.inlineVoiceDiscard,
            _voice.busy || _voice.sending
                ? null
                : () => unawaited(_askDiscard(_Discard.discard)),
          ),
        if (_voice.paused)
          _button(
            flareIconGlyph('send'),
            strings.send,
            _voice.busy || _sendBlocked || (_voice.paused && _voice.tooShort)
                ? null
                : _send,
            disabledReason: offline,
            accent: true,
          ),
      ],
    );
    return stacked
        ? Column(mainAxisSize: MainAxisSize.min, children: [preview, row])
        : row;
  }

  List<Widget> _meter(
    FlareColors colors,
    FlareStrings strings,
    FlareVoiceSeekBar? preview,
    bool stacked,
  ) => [
    if (!_voice.recording && !_voice.paused)
      // At rest: how long a recording may be.
      Expanded(
        child: Text(
          strings.voiceMaxDuration.replaceAll(
            '{seconds}',
            '${FlareInlineVoice.limitSeconds}',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: FlareSizes.fontSizeSm,
            color: colors.textSecondary,
          ),
        ),
      )
    else if (preview != null) ...[
      if (!stacked) Expanded(child: preview),
    ] else ...[
      Expanded(
        child: FlareVoiceWaveform(
          levels: MediaQuery.disableAnimationsOf(context)
              ? const []
              : _voice.levels,
          color: colors.primary.withValues(alpha: .45),
        ),
      ),
      Text(
        flareVoiceClock(_voice.duration ~/ 1000),
        style: TextStyle(
          fontSize: flarePhoneControls(context) ? 17 : FlareSizes.fontSizeXl,
          color: colors.textSecondary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ],
  ];

  /// The question a discard asks in place: keep the recording, or drop it.
  Widget _confirmRow(FlareColors colors, FlareStrings strings) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: FlareSizes.spacingXs,
    children: [
      Text(
        strings.voiceDiscardConfirm,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: flarePhoneControls(context) ? 17 : FlareSizes.fontSizeXl,
          color: colors.textPrimary,
        ),
      ),
      FlareHitSlop(
        minSize: _buttonSize,
        child: FlareButton(
          label: strings.cancel,
          size: FlareControlSize.sm,
          variant: FlareButtonVariant.ghost,
          onPressed: () => setState(() => _confirm = null),
        ),
      ),
      FlareHitSlop(
        minSize: _buttonSize,
        child: FlareButton(
          label: strings.inlineVoiceDiscard,
          size: FlareControlSize.sm,
          variant: FlareButtonVariant.danger,
          onPressed: _confirmDiscard,
        ),
      ),
    ],
  );
}

/// A failure the bar explains in its own words (the strings table), shown
/// without an exception type in front of it.
class _VoiceError implements Exception {
  const _VoiceError(this.message);
  final String message;

  @override
  String toString() => message;
}
