part of '../flare_inline_voice.dart';

/// One conversation's PCM and local WAV. A successful hand-off transfers
/// ownership of the WAV to the sender, even if the view has since closed.
class VoiceCapture extends ChangeNotifier with WidgetsBindingObserver {
  VoiceCapture({required this.onLimit, required this.onInterrupt}) {
    WidgetsBinding.instance.addObserver(this);
    _player.addListener(_refresh);
  }

  final VoidCallback onLimit, onInterrupt;
  final _player = FlareMediaController();
  final _pcm = BytesBuilder(copy: false);
  final _peaks = <double>[];
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _stream;
  Timer? _timer;
  int _bytes = 0, _lowByte = 0;
  bool recording = false, paused = false, busy = false, sending = false;
  bool interrupted = false;
  bool _disposed = false;
  String? _path, error;
  int _generation = 0;

  static const _limitBytes = FlareInlineVoice.limitSeconds * 32000;
  int get duration => _bytes ~/ 32;
  final elapsedSeconds = ValueNotifier<int>(0);
  bool get tooShort => duration < 250;
  bool get atLimit => _bytes >= _limitBytes;
  int get remaining => FlareInlineVoice.limitSeconds - duration ~/ 1000;

  // A paused recorder must not keep the microphone across conversations.
  Future<void> detach() => _stopRecorder();

  void _refresh() {
    if (_disposed) return;
    elapsedSeconds.value = duration ~/ 1000;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) interrupt();
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.state == ViewFocusState.unfocused) interrupt();
  }

  void interrupt() {
    if (_disposed) return;
    if (recording) interrupted = true;
    _generation++;
    unawaited(_player.stopVoice());
    onInterrupt();
  }

  void _capture(Uint8List chunk) {
    _pcm.add(chunk);
    // A stream event may end halfway through a little-endian PCM16 sample.
    for (final byte in chunk) {
      if (_bytes.isEven) {
        _lowByte = byte;
      } else {
        if (_bytes % 3200 == 1) _peaks.add(0);
        final peak = ((byte << 8) | _lowByte).toSigned(16).abs() / 32768;
        if (peak > _peaks.last) _peaks.last = peak;
      }
      _bytes++;
    }
  }

  List<double> get levels {
    const bars = 32;
    if (!paused) {
      // Keep the latest samples visible as the recording grows.
      return List.generate(bars, (i) {
        final index = _peaks.length - bars + i;
        return index < 0 ? 0.0 : _peaks[index];
      });
    }
    // The seek bar represents the full clip. Preserve short peaks when folding.
    if (_peaks.length <= bars) return _peaks;
    final levels = List<double>.filled(bars, 0);
    for (var i = 0; i < _peaks.length; i++) {
      final index = i * bars ~/ _peaks.length;
      if (_peaks[i] > levels[index]) levels[index] = _peaks[i];
    }
    return levels;
  }

  Future<bool> start(FlareStrings strings, {bool hold = false}) async {
    if (_disposed || busy || recording || atLimit) return false;
    final generation = ++_generation;
    busy = true;
    error = null;
    _refresh();
    try {
      await _player.stopVoice();
      if (_disposed || generation != _generation) return false;
      if (kIsWeb) throw _VoiceError(strings.inlineVoiceMicrophoneUnavailable);
      final recorder = _recorder ??= AudioRecorder();
      if (_stream != null) {
        await recorder.resume();
      } else {
        // A real OS prompt ends a press even if the platform reports no blur.
        final granted = await recorder.hasPermission(request: false);
        if (_disposed || generation != _generation) return false;
        if (!granted) {
          if (!await recorder.hasPermission()) {
            throw _VoiceError(strings.inlineVoiceMicrophoneUnavailable);
          }
          if (hold || _disposed || generation != _generation) return false;
        }
        final stream = await recorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1,
          ),
        );
        if (!_disposed) {
          _stream = stream.listen(
            _receive,
            onError: (Object _) {
              error = strings.inlineVoiceMicrophoneUnavailable;
              interrupt();
            },
            onDone: () {
              if (recording) interrupt();
            },
          );
        }
      }
      if (_disposed) return false;
      if (generation != _generation) {
        await _stopRecorder();
        return false;
      }
      // A resumed clip must never send or preview the previous snapshot.
      final previous = _path;
      _path = null;
      if (previous != null) unawaited(_delete(previous));
      paused = false;
      interrupted = false;
      recording = true;
      _timer = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => _refresh(),
      );
      return true;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        error = strings.inlineVoiceMicrophoneUnavailable;
      }
      return false;
    } finally {
      busy = false;
      _refresh();
    }
  }

  void _receive(Uint8List data) {
    if (!recording || atLimit) return;
    final remaining = _limitBytes - _bytes;
    _capture(data.length > remaining ? data.sublist(0, remaining) : data);
    if (atLimit) onLimit();
  }

  Future<bool> pause(FlareStrings strings) async {
    if (!recording || _disposed) return false;
    final generation = _generation;
    recording = false;
    busy = true;
    _timer?.cancel();
    _refresh();
    try {
      try {
        await _recorder!.pause();
      } catch (_) {
        // Preserve already captured PCM if the OS has closed the input.
        await _stopRecorder();
      }
      if (_disposed) return false;
      await _writeWave();
      return !_disposed && generation == _generation;
    } catch (_) {
      error = strings.inlineVoiceComposerSendFailed;
      return false;
    } finally {
      paused = true;
      busy = false;
      _refresh();
    }
  }

  Future<void> _writeWave() async {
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
    if (_disposed) return;
    final file = File(
      '${directory.path}/flare-voice-${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    try {
      final bytes = Uint8List(44 + pcm.length)
        ..setAll(0, header.buffer.asUint8List())
        ..setAll(44, pcm);
      await file.writeAsBytes(bytes, flush: true);
      if (!_disposed) _path = file.path;
    } finally {
      if (_path != file.path) await _delete(file.path);
    }
  }

  Future<bool> submit(
    FlareStrings strings,
    Future<bool> Function(String, int) send,
  ) async {
    if (_disposed || busy || !paused || tooShort) return false;
    final generation = _generation;
    busy = true;
    error = null;
    _refresh();
    try {
      await _player.stopVoice();
      if (_path == null) await _writeWave();
      if (_disposed || generation != _generation) return false;
      sending = true;
      if (!await send(_path!, duration)) {
        error = strings.inlineVoiceComposerSendFailed;
        return false;
      }
      _path = null;
      return true;
    } catch (_) {
      error = strings.inlineVoiceComposerSendFailed;
      return false;
    } finally {
      sending = busy = false;
      if (_disposed && _path != null) await _delete(_path!);
      _refresh();
    }
  }

  Future<void> _stopRecorder() async {
    final stream = _stream;
    _stream = null;
    final recorder = _recorder;
    _recorder = null;
    if (recorder == null) return;
    try {
      await stream?.cancel();
    } finally {
      try {
        await recorder.stop();
      } catch (_) {
        // Best effort when permission or the system has closed the microphone.
      } finally {
        await recorder.dispose();
      }
    }
  }

  static Future<void> _delete(String path) async {
    try {
      await File(path).delete();
    } on FileSystemException {
      // The OS may already have reclaimed this temporary file.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    recording = false;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_stopRecorder());
    _player.dispose();
    elapsedSeconds.dispose();
    if (_path != null && !sending) unawaited(_delete(_path!));
    super.dispose();
  }
}
