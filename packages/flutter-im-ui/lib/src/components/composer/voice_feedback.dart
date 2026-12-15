part of '../flare_composer.dart';

const _tipDuration = Duration(milliseconds: 1800);

abstract final class _VoiceSizes {
  static const width = 246.0, maxFraction = .82, height = 68.0, radius = 24.0;
  static const mouseWidth = 226.0, mouseFraction = .96, mouseRadius = 19.0;
  static const compactHeight = 320.0, compactOrb = 54.0;
  static const gap = 28.0, grip = 52.0, glyph = 26.0, text = 17.0;
  static const floorCurve = 30.0, overhang = .18, inset = 18.0, top = 22.0;
  static const mouseMeter = 29.0, mouseBar = 2.5, bar = 3.0;
  static const mouseTop = 13.0, mouseGap = 9.0, blur = 2.0;
}

extension _VoiceFeedback on FlareComposerState {
  Widget _voiceFeedback(OverlayChildLayoutInfo info, bool wide) {
    final voice = _held;
    final tip = _tip;
    if (tip == null && voice == null) return const SizedBox.shrink();
    final colors = FlareColors.of(context);
    final key = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final ancestor = Overlay.of(context).context.findRenderObject();
    Rect bounds(RenderBox box) => MatrixUtils.transformRect(
      box.getTransformTo(ancestor),
      Offset.zero & box.size,
    );
    // The chat scaffold can occupy just one column of a wider overlay.
    final scaffold = context.findAncestorStateOfType<ScaffoldState>();
    final box = scaffold?.context.findRenderObject();
    final screen = Offset.zero & info.overlaySize;
    final chat = box is RenderBox ? screen.intersect(bounds(box)) : screen;
    final bar = bounds(context.findRenderObject()! as RenderBox);
    // A visible keyboard resizes the scaffold body, not the overlay.
    final pane = Rect.fromLTRB(
      chat.left,
      chat.top,
      chat.right,
      math.min(chat.bottom, bar.bottom),
    );
    final touch = tip == null && !_mouse;
    final width = math.min(
      tip != null ? 254.0 : _VoiceSizes.mouseWidth,
      math.min(
        pane.width - 2 * FlareSizes.spacingSm,
        pane.width * _VoiceSizes.mouseFraction,
      ),
    );
    final left = (key.center.dx - width / 2).clamp(
      pane.left + FlareSizes.spacingSm,
      pane.right - width - FlareSizes.spacingSm,
    );
    final arrow = (key.center.dx - left).clamp(
      _VoiceSizes.inset,
      width - _VoiceSizes.inset,
    );
    final bottom =
        screen.bottom -
        (tip != null
            ? bar.top - FlareSizes.spacingMd
            : key.top +
                  (wide ? (key.height - FlareSizes.controlHeightMd) / 2 : 0) -
                  FlareSizes.spacing2sm);
    final child = Material(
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
                  _recordingBubble(voice, seconds, arrow, colors, pane.size),
            ),
    );
    return IgnorePointer(
      child: Stack(
        children: [
          if (touch)
            Positioned.fromRect(rect: pane, child: child)
          else
            Positioned(left: left, width: width, bottom: bottom, child: child),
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
    final side = tip ? _VoiceSizes.mouseGap : FlareSizes.spacingLg;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: arrow - side / 2,
          bottom: tip ? -FlareSizes.spacingXs : -FlareSizes.spacing2xs,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(FlareSizes.radiusBubbleTail),
              child: SizedBox.square(
                dimension: side,
                child: ColoredBox(color: background),
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: background,
            boxShadow: FlareShadows.of(Theme.of(context).brightness).md,
            borderRadius: BorderRadius.circular(
              tip
                  ? FlareSizes.radiusLg
                  : _mouse
                  ? _VoiceSizes.mouseRadius
                  : _VoiceSizes.radius,
            ),
          ),
          padding: tip
              ? const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingLg,
                  vertical: FlareSizes.spacingSm,
                )
              : _mouse
              ? const EdgeInsets.fromLTRB(
                  FlareSizes.spacingLg,
                  _VoiceSizes.mouseTop,
                  FlareSizes.spacingLg,
                  FlareSizes.spacing2md,
                )
              : const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingXl,
                  vertical: FlareSizes.spacing2xs,
                ),
          child: child,
        ),
      ],
    );
  }

  Widget _meter(VoiceCapture voice, int seconds, FlareColors colors) {
    final ink = colors.messageStatusOnOutgoing;
    Widget wave(List<double> levels) => FlareVoiceWaveform(
      levels: levels,
      color: ink,
      barWidth: _mouse ? _VoiceSizes.mouseBar : _VoiceSizes.bar,
      maxHeight: _mouse
          ? _VoiceSizes.mouseMeter
          : FlareSizes.componentRecordIconSize,
    );
    return Row(
      children: [
        Expanded(
          child: RepaintBoundary(
            child: flareReduceMotion(context)
                ? wave(List.filled(32, 0))
                : _cancelLevels != null
                ? wave(_cancelLevels!)
                : ListenableBuilder(
                    listenable: voice,
                    builder: (_, _) => wave(voice.levels),
                  ),
          ),
        ),
        SizedBox(width: _mouse ? FlareSizes.spacing2md : FlareSizes.spacingLg),
        Text(
          flareVoiceClock(seconds),
          style: TextStyle(
            color: ink,
            fontSize: _mouse ? FlareSizes.fontSizeXl : _VoiceSizes.text,
            height: 1.4,
            fontWeight: _mouse ? FontWeight.w500 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _recordingBubble(
    VoiceCapture voice,
    int seconds,
    double arrow,
    FlareColors colors,
    Size pane,
  ) {
    final signal = _cancelVoice ? colors.error : colors.primary;
    final meter = _meter(voice, seconds, colors);
    final compact = !_mouse && pane.height <= _VoiceSizes.compactHeight;
    final hint = _releaseHint(voice, colors, compact);
    final width = math.min(
      _VoiceSizes.width,
      pane.width * _VoiceSizes.maxFraction,
    );
    Widget bubble(Widget content) => _VoiceEntry(
      key: ObjectKey(voice),
      effect: _VoiceEffect.bubble,
      immediate: _cancelVoice,
      child: _bubble(signal, _mouse ? arrow : width / 2, content),
    );
    if (_mouse) {
      return bubble(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            meter,
            const SizedBox(height: _VoiceSizes.mouseGap),
            hint,
          ],
        ),
      );
    }
    final solid = MediaQuery.highContrastOf(context) || reduceTransparency;
    final height = compact ? _VoiceSizes.compactOrb : _VoiceSizes.height;
    final cue = DecoratedBox(
      key: const ValueKey('voice-cue'),
      decoration: BoxDecoration(
        color: solid ? colors.bgSecondary : null,
        gradient: solid
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.scrim.withValues(alpha: FlareOpacity.voiceHint),
                  colors.scrim.withValues(alpha: FlareOpacity.back),
                ],
              ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            width: width,
            child: bubble(
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: height - 2 * FlareSizes.spacing2xs,
                ),
                child: meter,
              ),
            ),
          ),
          SizedBox(height: compact ? FlareSizes.spacingLg : _VoiceSizes.gap),
          _VoiceEntry(
            effect: _VoiceEffect.hint,
            immediate: _cancelVoice || solid,
            child: _floor(hint, colors, compact),
          ),
        ],
      ),
    );
    if (solid) return cue;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: _VoiceSizes.blur,
          sigmaY: _VoiceSizes.blur,
        ),
        child: cue,
      ),
    );
  }

  Widget _floor(Widget hint, FlareColors colors, bool compact) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      key: const ValueKey('voice-floor'),
      padding: compact
          ? const EdgeInsets.all(FlareSizes.spacing2sm)
          : EdgeInsets.fromLTRB(
              FlareSizes.spacingMd,
              _VoiceSizes.top,
              FlareSizes.spacingMd,
              math.max(bottom, _VoiceSizes.inset),
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: compact ? FlareSizes.touchTargetMin : 0,
            ),
            child: Center(child: hint),
          ),
          if (!compact) ...[
            const SizedBox(height: FlareSizes.spacing2md),
            Center(
              child: ExcludeSemantics(
                child: DecoratedBox(
                  key: const ValueKey('voice-grip'),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _cancelVoice
                        ? Color.alphaBlend(
                            colors.errorText.withValues(
                              alpha: FlareOpacity.tintWeak,
                            ),
                            colors.bgPrimary,
                          )
                        : colors.bgSelected,
                  ),
                  child: SizedBox.square(
                    dimension: _VoiceSizes.grip,
                    child: Center(
                      child: FlareIcon.themed(
                        _cancelVoice ? 'close' : 'mic',
                        color: _cancelVoice
                            ? colors.errorText
                            : colors.primaryText,
                        size: _VoiceSizes.glyph,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _releaseHint(VoiceCapture voice, FlareColors colors, bool compact) {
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
      spacing: _mouse ? FlareSizes.spacing2md : _VoiceSizes.inset,
      runSpacing: FlareSizes.spacingXs,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            result,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _mouse
                  ? colors.messageStatusOnOutgoing
                  : _cancelVoice
                  ? colors.errorText
                  : colors.textPrimary,
              height: 1.4,
              fontWeight: _mouse ? FontWeight.w500 : FontWeight.w600,
              fontSize: _mouse
                  ? FlareSizes.fontSizeMd
                  : compact
                  ? FlareSizes.fontSize2xl
                  : _VoiceSizes.text,
            ),
          ),
        ),
        Text(
          '${_cancelVoice ? "↓" : "↑"} $action${countdown ? " · ${copy.remaining(voice.remaining)}" : ""}',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _mouse
                ? colors.messageStatusOnOutgoing
                : colors.textSecondary,
            height: 1.4,
            fontWeight: FontWeight.w500,
            fontSize: _mouse ? FlareSizes.fontSizeMd : FlareSizes.fontSizeXl,
          ),
        ),
      ],
    );
  }
}

// Match the prototype's oversized ellipse, clipped to the pane at each edge.
class _VoiceFloorClipper extends CustomClipper<Path> {
  const _VoiceFloorClipper();

  @override
  Path getClip(Size size) {
    final extra = size.width * _VoiceSizes.overhang;
    final rect = Rect.fromLTRB(-extra, 0, size.width + extra, size.height);
    final curve = Radius.elliptical(rect.width / 2, _VoiceSizes.floorCurve);
    return Path()..addRRect(
      RRect.fromRectAndCorners(rect, topLeft: curve, topRight: curve),
    );
  }

  @override
  bool shouldReclip(_VoiceFloorClipper oldClipper) => false;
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
            child: ClipPath(
              clipper: const _VoiceFloorClipper(),
              child: ColoredBox(
                color: FlareColors.of(context).bgPrimary.withValues(
                  alpha: 1 - (1 - FlareOpacity.voiceHint) * (1 - fast),
                ),
                child: child,
              ),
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
