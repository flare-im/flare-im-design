part of '../flare_composer.dart';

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
                  ? _tipBubble(tip, arrow, colors)
                  : ListenableBuilder(
                      listenable: voice!,
                      builder: (_, _) => _recordingBubble(voice, arrow, colors),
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
    double arrow,
    FlareColors colors,
  ) {
    final signal = _cancelVoice ? colors.error : colors.primary;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final meter = Row(
      children: [
        if (_cancelVoice) ...[
          Icon(flareIconGlyph('close'), color: Colors.white, size: 22),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: FlareVoiceWaveform(
            levels: reduced ? List.filled(32, 0) : voice.levels,
            color: Colors.white,
            maxHeight: 32,
          ),
        ),
        const SizedBox(width: 14),
        Text(
          flareVoiceClock(voice.duration ~/ 1000),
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
    if (_mouse) {
      return _bubble(
        signal,
        arrow,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [meter, const SizedBox(height: 9), hint],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _bubble(
          signal,
          arrow,
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: meter,
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: colors.bgPrimary,
            boxShadow: FlareShadows.of(Theme.of(context).brightness).card,
            borderRadius: BorderRadius.circular(FlareSizes.radius2xl),
          ),
          child: hint,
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
