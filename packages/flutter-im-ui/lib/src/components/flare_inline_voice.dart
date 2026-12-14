import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';
import '../models/directory_data.dart';
import '../strings/flare_composer_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_button.dart';
import 'voice_waveform.dart' show flareVoiceClock;

/// Local capture only. The host owns sending and retains the file on success
/// until the host has copied or uploaded it. No message is sent on keyboard exit.
///
/// At rest the bar says how long a recording may be ([limitSeconds]). Discard,
/// and the keyboard key once there is a recording, ask in place first; a
/// recording shorter than a quarter second says so and cannot be sent. At the
/// limit the recording stops and is sent through [onSend], as the send key
/// would; a refused send keeps it to retry.
class FlareInlineVoice extends StatefulWidget {
  const FlareInlineVoice({
    super.key,
    required this.onKeyboard,
    required this.onSend,
    this.disabled = false,
    this.sendBlocked = false,
  });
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

class _FlareInlineVoiceState extends State<FlareInlineVoice>
    with WidgetsBindingObserver {
  final _recorder = AudioRecorder();
  final _pcm = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _stream;
  VideoPlayerController? _player;
  Timer? _timer;
  bool _recording = false, _paused = false, _busy = false, _sending = false;
  int _generation = 0, _bytes = 0;
  String? _error, _path;
  _Discard? _confirm;
  static const _limitMs = FlareInlineVoice.limitSeconds * 1000;
  static const _limitBytes = FlareInlineVoice.limitSeconds * 32000;
  int get _duration => (_bytes * 1000 ~/ 32000).clamp(0, _limitMs);
  bool get _tooShort => _paused && _duration < 250;
  bool get _sendBlocked => widget.disabled || widget.sendBlocked;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(FlareInlineVoice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.disabled && !oldWidget.disabled) unawaited(_clear());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _recording) unawaited(_pause());
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_stream?.cancel());
    unawaited(_recorder.dispose());
    unawaited(_player?.dispose());
    final path = _path;
    if (path != null && !_sending)
      unawaited(File(path).delete().catchError((_) => File(path)));
    super.dispose();
  }

  Future<void> _start() async {
    if (_busy || widget.disabled) return;
    final strings = FlareStrings.of(context);
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (kIsWeb || !await _recorder.hasPermission())
        throw _VoiceError(strings.inlineVoiceMicrophoneUnavailable);
      if (!mounted || generation != _generation) return;
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      if (!mounted || generation != _generation) {
        await _recorder.stop();
        return;
      }
      _stream = stream.listen(
        (data) {
          final remaining = _limitBytes - _bytes;
          if (remaining <= 0) return;
          final chunk = data.length > remaining
              ? data.sublist(0, remaining)
              : data;
          _pcm.add(chunk);
          _bytes += chunk.length;
          // At the limit it stops and goes out like the send key.
          if (_bytes >= _limitBytes && _recording) {
            unawaited(_pause().then((_) => mounted ? _send() : null));
          }
        },
        onError: (Object e) {
          if (mounted) {
            unawaited(_clear());
            setState(() => _error = e.toString());
          }
        },
      );
      setState(() {
        _recording = true;
        _paused = false;
      });
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (mounted) setState(() {});
      });
    } catch (e) {
      if (mounted && generation == _generation)
        setState(() => _error = e.toString());
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _pause() async {
    if (!_recording) return;
    final generation = _generation;
    setState(() {
      _recording = false;
      _busy = true;
    });
    try {
      await _recorder.pause();
      if (!mounted || generation != _generation) return;
      _timer?.cancel();
      final pcm = _pcm.toBytes();
      final header = ByteData(44);
      void ascii(int offset, String text) {
        for (var i = 0; i < text.length; i++) {
          header.setUint8(offset + i, text.codeUnitAt(i));
        }
      }

      ascii(0, 'RIFF');
      header.setUint32(4, pcm.length + 36, Endian.little);
      ascii(8, 'WAVE');
      ascii(12, 'fmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, 16000, Endian.little);
      header.setUint32(28, 32000, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      ascii(36, 'data');
      header.setUint32(40, pcm.length, Endian.little);
      final directory = await getTemporaryDirectory();
      if (!mounted || generation != _generation) return;
      _path ??=
          '${directory.path}/flare-voice-${DateTime.now().microsecondsSinceEpoch}.wav';
      await _player?.dispose();
      _player = null;
      if (!mounted || generation != _generation) return;
      final file = File(_path!);
      await file.writeAsBytes([
        ...header.buffer.asUint8List(),
        ...pcm,
      ], flush: true);
      if (!mounted || generation != _generation) {
        if (await file.exists()) await file.delete();
        return;
      }
      setState(() => _paused = true);
    } catch (e) {
      if (mounted && generation == _generation)
        setState(() => _error = e.toString());
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _resume() async {
    if (_busy || widget.disabled || _duration >= _limitMs) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _player?.pause();
      if (!mounted || generation != _generation) return;
      await _recorder.resume();
      if (!mounted || generation != _generation) return;
      setState(() {
        _paused = false;
        _recording = true;
      });
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (mounted) setState(() {});
      });
    } catch (e) {
      if (mounted && generation == _generation)
        setState(() => _error = e.toString());
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _preview() async {
    try {
      if (_path == null) return;
      if (_player == null) {
        _player = VideoPlayerController.file(File(_path!));
        await _player!.initialize();
        _player!.addListener(() {
          if (mounted) setState(() {});
        });
      }
      if (_player!.value.isPlaying) {
        await _player!.pause();
      } else {
        if (_player!.value.position >= _player!.value.duration)
          await _player!.seekTo(Duration.zero);
        await _player!.play();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  /// Discard (or leave for the keyboard) asks in place first; a recording
  /// that is still running pauses while the bar asks.
  Future<void> _askDiscard(_Discard then) async {
    if (_recording) await _pause();
    if (mounted) setState(() => _confirm = then);
  }

  Future<void> _confirmDiscard() async {
    final then = _confirm;
    setState(() => _confirm = null);
    await _clear();
    if (mounted && then == _Discard.keyboard) widget.onKeyboard();
  }

  Future<void> _clear() async {
    _generation++;
    _timer?.cancel();
    await _stream?.cancel();
    _stream = null;
    try {
      await _recorder.stop();
    } catch (_) {
      /* Capture may still be requesting permission. */
    }
    await _player?.dispose();
    _player = null;
    final path = _path;
    _path = null;
    if (path != null && await File(path).exists()) await File(path).delete();
    _pcm.clear();
    _bytes = 0;
    if (mounted)
      setState(() {
        _recording = false;
        _paused = false;
        _busy = false;
        _confirm = null;
      });
  }

  Future<void> _send() async {
    if (_busy ||
        _path == null ||
        _duration < 250 ||
        _sendBlocked ||
        _confirm != null) {
      return;
    }
    final strings = FlareStrings.of(context);
    setState(() {
      _busy = true;
      _sending = true;
      _error = null;
    });
    try {
      await _player?.pause();
      if (!mounted || _sendBlocked) return;
      if (!await widget.onSend(_path!, _duration))
        throw _VoiceError(strings.inlineVoiceComposerSendFailed);
      // The host owns an accepted source file; do not delete it during asynchronous upload.
      _path = null;
      await _clear();
      if (mounted) widget.onKeyboard();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      _sending = false;
      if (mounted) setState(() => _busy = false);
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
    iconSize: 20,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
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
    final note = _error ?? (_tooShort ? strings.voiceTooShort : null);
    return [
      if (note != null)
        Text(
          note,
          style: TextStyle(
            color: _error != null ? colors.errorText : colors.textSecondary,
            fontSize: FlareSizes.fontSizeSm,
          ),
        ),
      if (offline != null && (_error == null || _recording || _paused))
        Semantics(
          liveRegion: true,
          child: Text(
            offline,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.warningText,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final started = _recording || _paused;
    final confirm = _confirm;
    final offline = widget.sendBlocked
        ? FlareComposerStrings.of(context).voiceOffline
        : null;
    return Column(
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
              : Row(
                  children: [
                    _button(
                      flareIconGlyph('keyboard'),
                      strings.inlineVoiceKeyboard,
                      _sending
                          ? null
                          : started
                          ? () => unawaited(_askDiscard(_Discard.keyboard))
                          : () {
                              unawaited(_clear());
                              widget.onKeyboard();
                            },
                    ),
                    if (!_paused)
                      _button(
                        flareIconGlyph(_recording ? 'pause' : 'mic'),
                        _recording
                            ? strings.inlineVoicePause
                            : strings.inlineVoiceStart,
                        _busy || widget.disabled
                            ? null
                            : () => _recording ? _pause() : _start(),
                        accent: true,
                      )
                    else
                      _button(
                        flareIconGlyph(
                          _player?.value.isPlaying == true ? 'pause' : 'play',
                        ),
                        strings.inlineVoicePreview,
                        _busy ? null : _preview,
                      ),
                    if (!started)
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
                    else ...[
                      Expanded(
                        child: SizedBox(
                          height: 28,
                          child: CustomPaint(
                            painter: _VoiceWave(colors: colors),
                          ),
                        ),
                      ),
                      Text(
                        flareVoiceClock(_duration ~/ 1000),
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    if (_paused)
                      _button(
                        flareIconGlyph('mic'),
                        strings.inlineVoiceResume,
                        _busy || _duration >= _limitMs ? null : _resume,
                        accent: true,
                      ),
                    if (started)
                      _button(
                        flareIconGlyph('delete'),
                        strings.inlineVoiceDiscard,
                        _busy || _sending
                            ? null
                            : () => unawaited(_askDiscard(_Discard.discard)),
                      ),
                    if (_paused)
                      _button(
                        flareIconGlyph('send'),
                        strings.send,
                        _busy || _sendBlocked || _tooShort ? null : _send,
                        disabledReason: offline,
                        accent: true,
                      ),
                  ],
                ),
        ),
        ..._notes(colors, strings, offline),
      ],
    );
  }

  /// The question a discard asks in place: keep the recording, or drop it.
  Widget _confirmRow(FlareColors colors, FlareStrings strings) => Row(
    children: [
      const SizedBox(width: FlareSizes.spacingSm),
      Expanded(
        child: Text(
          strings.voiceDiscardConfirm,
          style: TextStyle(
            fontSize: FlareSizes.fontSizeMd,
            color: colors.textPrimary,
          ),
        ),
      ),
      FlareButton(
        label: strings.cancel,
        size: FlareControlSize.sm,
        variant: FlareButtonVariant.ghost,
        onPressed: () => setState(() => _confirm = null),
      ),
      const SizedBox(width: FlareSizes.spacingXs),
      FlareButton(
        label: strings.inlineVoiceDiscard,
        size: FlareControlSize.sm,
        variant: FlareButtonVariant.danger,
        onPressed: () => unawaited(_confirmDiscard()),
      ),
      const SizedBox(width: FlareSizes.spacingXs),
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

class _VoiceWave extends CustomPainter {
  _VoiceWave({required this.colors});
  final FlareColors colors;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colors.primary.withValues(alpha: .45)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (double x = 3; x < size.width; x += 6) {
      final h = 4 + (x.toInt() * 17 % 20);
      canvas.drawLine(
        Offset(x, (size.height - h) / 2),
        Offset(x, (size.height + h) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_VoiceWave old) => colors != old.colors;
}
