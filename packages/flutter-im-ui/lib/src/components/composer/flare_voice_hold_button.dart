import 'dart:async';
import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/haptics.dart';
import '../../tokens/flare_strings.dart';
import '../../tokens/flare_tokens.dart';

/// Hold-to-talk voice button (语音). A composable composer part: press and hold
/// to record, release to send, slide up past the threshold to cancel. The host
/// owns the actual recording via the callbacks.
class FlareVoiceHoldButton extends StatefulWidget {
  const FlareVoiceHoldButton({
    super.key,
    this.label,
    this.recordingLabel,
    this.cancelLabel,
    this.cancelThreshold = 80,
    this.onStart,
    this.onEnd,
    this.onCancel,
  });

  final String? label;
  final String? recordingLabel;

  /// Text shown while sliding up to cancel (host-provided, no baked-in language).
  final String? cancelLabel;

  /// Vertical drag (upward) beyond this many logical px cancels the recording.
  final double cancelThreshold;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;
  final VoidCallback? onCancel;

  @override
  State<FlareVoiceHoldButton> createState() => _FlareVoiceHoldButtonState();
}

class _FlareVoiceHoldButtonState extends State<FlareVoiceHoldButton> {
  String get _label =>
      widget.label ?? FlareStrings.of(context).voiceHoldButtonLabel;
  String get _recordingLabel =>
      widget.recordingLabel ?? FlareStrings.of(context).composerVoiceRecording;
  String get _cancelLabel =>
      widget.cancelLabel ?? FlareStrings.of(context).composerVoiceCancel;
  bool _pressing = false;
  bool _willCancel = false;
  void _finish(bool cancel) {
    setState(() {
      _pressing = false;
      _willCancel = false;
    });
    cancel ? widget.onCancel?.call() : widget.onEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final bg = !_pressing
        ? colors.bgSecondary
        : (_willCancel ? colors.error : colors.primary);
    final fg = !_pressing ? colors.textSecondary : Colors.white;

    return VoicePress(
      touchThreshold: widget.cancelThreshold,
      onStart: (_) {
        setState(() => _pressing = true);
        widget.onStart?.call();
      },
      onSlide: (cancel) => setState(() => _willCancel = cancel),
      onEnd: _finish,
      onInterrupt: () => _finish(true),
      builder: (_) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(FlareSizes.radiusXl),
        ),
        child: Text(
          _pressing ? (_willCancel ? _cancelLabel : _recordingLabel) : _label,
          style: TextStyle(
            color: fg,
            fontSize: FlareSizes.fontSizeLg,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

/// Shared by the standalone button and the composer's original mic key.
/// The pointer owns the press even after moving outside the key.
class VoicePress extends StatefulWidget {
  const VoicePress({
    super.key,
    required this.builder,
    required this.onStart,
    required this.onSlide,
    required this.onEnd,
    required this.onInterrupt,
    this.onTap,
    this.touchThreshold = 80,
  });

  final Widget Function(bool down) builder;
  final ValueChanged<bool> onStart, onSlide, onEnd;
  final ValueChanged<bool>? onTap;
  final VoidCallback onInterrupt;
  final double touchThreshold;

  @override
  State<VoicePress> createState() => VoicePressState();
}

class VoicePressState extends State<VoicePress> with WidgetsBindingObserver {
  Timer? _timer;
  PointerDownEvent? _down;
  bool _held = false, _cancel = false;

  bool get _mouse => _down?.kind == PointerDeviceKind.mouse;

  void _begin(PointerDownEvent event) {
    if (_down != null || event.buttons != kPrimaryButton) return;
    setState(() => _down = event);
    _focus = FocusManager.instance.primaryFocus;
    FocusManager.instance.addListener(_focusChanged);
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_escape);
    _timer = Timer(const Duration(milliseconds: 280), () {
      _held = true;
      widget.onStart(_mouse);
    });
  }

  void _move(PointerEvent event) {
    final down = _down;
    if (down == null || event.pointer != down.pointer) return;
    final delta = down.position - event.position;
    if (!_held) {
      if (delta.distance > 15) reset();
      return;
    }
    final cancel = delta.dy > (_mouse ? 48 : widget.touchThreshold);
    if (!flareHapticCrossed(was: _cancel, now: cancel)) return;
    _cancel = cancel;
    flareHapticTick();
    widget.onSlide(cancel);
  }

  void _up(PointerUpEvent event) {
    _move(event);
    if (_down?.pointer != event.pointer) return;
    final held = _held, cancel = _cancel, mouse = _mouse;
    reset();
    if (held) {
      widget.onEnd(cancel);
    } else {
      widget.onTap?.call(mouse);
    }
  }

  bool _escape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    final held = _held;
    reset();
    if (held) widget.onEnd(true);
    return true;
  }

  FocusNode? _focus;

  void _focusChanged() {
    if (_focus != null && !_focus!.hasPrimaryFocus) interrupt();
  }

  void interrupt() {
    final held = _held;
    reset();
    if (held) widget.onInterrupt();
  }

  void reset() {
    if (_down != null) setState(_clear);
  }

  void _clear() {
    if (_down == null) return;
    FocusManager.instance.removeListener(_focusChanged);
    _focus = null;
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_escape);
    _timer?.cancel();
    _down = null;
    _held = _cancel = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) interrupt();
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.state == ViewFocusState.unfocused) interrupt();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _begin,
    onPointerMove: _move,
    onPointerUp: _up,
    onPointerCancel: (event) {
      if (event.pointer == _down?.pointer) interrupt();
    },
    // Claim the pointer before the inner IconButton can also activate on up.
    child: RawGestureDetector(
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: widget.builder(_down != null),
    ),
  );
}
