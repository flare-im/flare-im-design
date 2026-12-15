part of '../flare_composer.dart';

const _tipDuration = Duration(milliseconds: 1800);

extension _VoiceFeedback on FlareComposerState {
  Widget _voiceFeedback(BuildContext overlay, OverlayChildLayoutInfo info) {
    final voice = _held;
    final tip = _tip;
    if (tip == null && voice == null) return const SizedBox.shrink();
    final bounds = info.overlaySize;
    final key = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final bar = context.findRenderObject()! as RenderBox;
    final top = bar
        .localToGlobal(
          Offset.zero,
          ancestor: Overlay.of(context).context.findRenderObject(),
        )
        .dy;
    final width =
        (tip != null
                ? 254.0
                : _mouse
                ? 226.0
                : 246.0)
            .clamp(0.0, bounds.width - 16);
    final left = (key.center.dx - width / 2).clamp(
      8.0,
      bounds.width - width - 8,
    );
    final arrow = (key.center.dx - left).clamp(14.0, width - 14);
    final colors = FlareColors.of(context);
    // On touch, leave the editor and the first 80 px of the slide unobscured.
    final anchor = tip != null
        ? top
        : _mouse
        ? key.top
        : math.min(top, key.center.dy - 80);
    final bottom = (bounds.height - anchor + 12).clamp(
      8.0,
      bounds.height - 100,
    );
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            left: left,
            width: width,
            bottom: bottom,
            child: Material(
              type: MaterialType.transparency,
              child: tip != null
                  ? _VoiceEntry(
                      key: ObjectKey(_tipTimer),
                      effect: _VoiceEffect.tip,
                      child: _tipBubble(tip, arrow, colors),
                    )
                  : ValueListenableBuilder<int>(
                      valueListenable: voice!.elapsedSeconds,
                      builder: (_, seconds, _) =>
                          _recordingBubble(voice, seconds, arrow, colors),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipBubble(String tip, double arrow, FlareColors colors) => Semantics(
    liveRegion: true,
    child: _bubble(
      colors.textPrimary,
      arrow,
      Text(
        tip,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: colors.bgPrimary,
          fontSize: FlareSizes.fontSizeLg,
          fontWeight: FontWeight.w500,
        ),
      ),
      tip: true,
    ),
  );

  Widget _bubble(
    Color background,
    double arrow,
    Widget child, {
    bool tip = false,
  }) {
    final side = tip ? 9.0 : 14.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: arrow - side / 2,
          bottom: -side / 2 + 1,
          child: Transform.rotate(
            angle: .785398,
            child: SizedBox.square(
              dimension: side,
              child: ColoredBox(color: background),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: background,
            boxShadow: FlareShadows.of(Theme.of(context).brightness).md,
            borderRadius: BorderRadius.circular(
              tip ? FlareSizes.radiusLg : FlareSizes.radius2xl,
            ),
          ),
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: tip ? 8 : 14),
          child: child,
        ),
      ],
    );
  }

  Widget _recordingBubble(
    VoiceCapture voice,
    int seconds,
    double arrow,
    FlareColors colors,
  ) {
    final signal = _cancelVoice ? colors.error : colors.primary;
    Widget wave(List<double> levels) =>
        FlareVoiceWaveform(levels: levels, color: Colors.white, maxHeight: 32);
    final meter = Row(
      children: [
        if (_cancelVoice) ...[
          FlareIcon.themed('close', color: Colors.white, size: 22),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: RepaintBoundary(
            child: _cancelVoice || flareReduceMotion(context)
                ? wave(List.filled(32, 0))
                : ListenableBuilder(
                    listenable: voice,
                    builder: (_, _) => wave(voice.levels),
                  ),
          ),
        ),
        const SizedBox(width: 14),
        Text(
          flareVoiceClock(seconds),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    final hint = _releaseHint(voice, colors);
    Widget bubble(Widget content) => _VoiceEntry(
      key: ObjectKey(voice),
      effect: _VoiceEffect.bubble,
      immediate: _cancelVoice,
      child: _bubble(signal, arrow, content),
    );
    if (_mouse) {
      return bubble(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [meter, const SizedBox(height: 9), hint],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        bubble(
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: meter,
          ),
        ),
        const SizedBox(height: 20),
        _VoiceEntry(
          effect: _VoiceEffect.hint,
          immediate: _cancelVoice,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            child: hint,
          ),
        ),
      ],
    );
  }

  Widget _releaseHint(VoiceCapture voice, FlareColors colors) {
    final copy = FlareComposerStrings.of(context);
    final result = _cancelVoice
        ? widget.voiceCancelLabel ?? copy.releaseCancel
        : widget.sendBlocked
        ? copy.releaseKeep
        : widget.voiceRecordingLabel ?? copy.releaseSend;
    final action = _cancelVoice
        ? (_mouse ? copy.moveBack : copy.slideBack)
        : (_mouse ? copy.moveCancel : copy.slideCancel);
    final countdown =
        !widget.sendBlocked &&
        !_cancelVoice &&
        voice.remaining > 0 &&
        voice.remaining <= 10;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            result,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mouse
                  ? Colors.white
                  : _cancelVoice
                  ? colors.errorText
                  : colors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: _mouse ? FlareSizes.fontSizeXl : 17,
            ),
          ),
        ),
        Text(
          '${_cancelVoice ? "↓" : "↑"} $action${countdown ? " · ${copy.remaining(voice.remaining)}" : ""}',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _mouse ? Colors.white : colors.textSecondary,
            fontSize: FlareSizes.fontSizeMd,
          ),
        ),
      ],
    );
  }
}

enum _VoiceEffect { tip, bubble, hint, draft }

/// Presentation only. A new gesture, an interruption or a sent clip removes
/// the previous subtree immediately, independently of the recording clock.
class _VoiceEntry extends StatefulWidget {
  const _VoiceEntry({
    super.key,
    required this.effect,
    required this.child,
    this.immediate = false,
  });

  final _VoiceEffect effect;
  final Widget child;
  final bool immediate;

  @override
  State<_VoiceEntry> createState() => _VoiceEntryState();
}

class _VoiceEntryState extends State<_VoiceEntry>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: switch (widget.effect) {
      _VoiceEffect.hint => FlareMotion.normal,
      _ => FlareMotion.fast,
    },
  );
  bool _settled = false;
  Timer? _fadeOut;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.immediate ||
        flareReduceMotion(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _settle();
    } else if (!_settled && _progress.isDismissed && !_progress.isAnimating) {
      _progress.forward();
      if (widget.effect == _VoiceEffect.tip) {
        // Hold the settled hint without scheduling frames. The composer's
        // original timer still owns dismissal, even with animations off.
        _fadeOut = Timer(_tipDuration - FlareMotion.fast, _progress.reverse);
      }
    }
  }

  @override
  void didUpdateWidget(_VoiceEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.immediate) _settle();
  }

  void _settle() {
    _settled = true;
    _fadeOut?.cancel();
    _progress.stop();
  }

  @override
  void dispose() {
    _fadeOut?.cancel();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _progress,
    child: widget.child,
    builder: (context, child) {
      final t = _settled ? 1.0 : _progress.value;
      final fastUnits =
          _progress.duration!.inMilliseconds / FlareMotion.fast.inMilliseconds;
      final fast = FlareMotion.fastCurve.transform(math.min(1, t * fastUnits));
      switch (widget.effect) {
        case _VoiceEffect.tip:
          return Transform.translate(
            offset: _progress.status == AnimationStatus.reverse
                ? Offset.zero
                : Offset(0, FlareSizes.componentVoiceTipOffset * (1 - fast)),
            child: Opacity(
              opacity: fast,
              alwaysIncludeSemantics: true,
              child: child,
            ),
          );
        case _VoiceEffect.bubble:
          return Transform.translate(
            offset: Offset(0, FlareSizes.componentVoiceOffset * (1 - fast)),
            child: Transform.scale(
              scale: 1 - (1 - FlareSizes.componentVoiceScale) * (1 - fast),
              child: Opacity(
                opacity: 1 - (1 - FlareOpacity.voice) * (1 - fast),
                child: child,
              ),
            ),
          );
        case _VoiceEffect.hint:
          final normal = FlareMotion.normalCurve.transform(t);
          return Transform.translate(
            offset: Offset(
              0,
              FlareSizes.componentVoiceHintOffset * (1 - normal),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: FlareColors.of(context).bgPrimary.withValues(
                  alpha: 1 - (1 - FlareOpacity.voiceHint) * (1 - fast),
                ),
                boxShadow: FlareShadows.of(Theme.of(context).brightness).card,
                borderRadius: BorderRadius.circular(FlareSizes.radius2xl),
              ),
              child: child,
            ),
          );
        case _VoiceEffect.draft:
          return Opacity(
            opacity: fast,
            alwaysIncludeSemantics: true,
            child: child,
          );
      }
    },
  );
}
