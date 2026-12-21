part of '../flare_composer.dart';

extension _FlareComposerVoice on FlareComposerState {
  VoiceCapture? get _voice => _voices[widget.conversationKey];
  bool get _editingOrReplying => widget.editing || widget.replyTo != null;
  bool get _voiceMode => _voice != null && _held == null && !_editingOrReplying;
  double get _voiceTarget =>
      Theme.of(context).platform == TargetPlatform.android
      ? FlareSizes.touchTarget
      : FlareSizes.touchTargetMin;

  void _updateVoice(FlareComposer before) {
    final revoke = widget.disabled || !_voiceTool || widget.onVoiceSend == null;
    if (widget.conversationKey == before.conversationKey &&
        !revoke &&
        !_editingOrReplying)
      return;
    _hideVoiceTip();
    _voicePress.currentState?.reset();
    final previous = _voices[before.conversationKey];
    if (previous != null) {
      previous.interrupt();
      if (previous != _voice) unawaited(previous.detach());
    }
    if (revoke) _voices.remove(widget.conversationKey)?.dispose();
  }

  void _hideVoiceTip() {
    if (_tip == null) return;
    _tipTimer?.cancel();
    _tip = null;
    _dismissFeedback();
  }

  void _dismissFeedback() {
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _held == null && _tip == null) _voicePortal.hide();
      });
    } else {
      _voicePortal.hide();
    }
  }

  void _showTip(String message) {
    _tipTimer?.cancel();
    _tip = message;
    _voicePortal.show();
    _tipTimer = Timer(_tipDuration, _hideVoiceTip);
  }

  void _voiceTip(bool mouse) {
    if (_voice != null && !_editingOrReplying) return;
    final copy = FlareComposerStrings.of(context);
    _showTip(_editingOrReplying ? copy.finishEdit : copy.tip(mouse));
  }

  Widget _micKey(_Metrics metrics, FlareStrings strings) {
    final enabled = !widget.disabled && widget.onVoiceSend != null;
    final label = widget.voiceLabel ?? strings.composerVoice;
    void handsFree() => _beginVoice(null);
    Widget icon(bool down) => _tool(
      _cancelVoice && !_mouse ? 'close' : 'mic',
      label,
      enabled ? handsFree : null,
      compact: metrics.wide,
      active: down || _held != null,
      activeColor: _cancelVoice
          ? FlareColors.of(context).errorText
          : down && metrics.wide
          ? FlareColors.of(context).primaryText
          : down
          ? FlareColors.of(context).primary
          : null,
    );
    if (!enabled) return icon(false);
    // Only the press recognizer sees physical clicks. The button keeps its
    // keyboard focus and accessibility activation independent of the pointer.
    return OverlayPortal.overlayChildLayoutBuilder(
      // The compact and wide toolbars must move the portal with its trigger.
      key: GlobalObjectKey(_voicePortal),
      controller: _voicePortal,
      overlayChildBuilder: (_, info) => _voiceFeedback(info, metrics.wide),
      child: TapRegion(
        onTapInside: (_) => _hideVoiceTip(),
        onTapOutside: (_) => _hideVoiceTip(),
        child: VoicePress(
          key: _voicePress,
          onTap: _voiceTip,
          onStart: _beginVoice,
          onSlide: (cancel) {
            final voice = _held;
            if (voice != null) {
              _setState(() => _cancelLevels = cancel ? voice.levels : null);
            }
          },
          onEnd: (cancel) {
            final voice = _held;
            if (voice != null) _release(voice, cancel);
          },
          onInterrupt: () => _held?.interrupt(),
          builder: (down) => MergeSemantics(
            child: Semantics(
              hint: strings.voiceHoldButtonLabel,
              child: FlareHitSlop(
                minSize: metrics.tight ? 36 : _voiceTarget,
                child: icon(down),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _beginVoice(bool? mouse) async {
    if (_voice != null || widget.disabled || widget.onVoiceSend == null) return;
    if (_editingOrReplying) {
      _voiceTip(mouse ?? false);
      return;
    }
    _hideVoiceTip();
    final id = widget.conversationKey;
    final strings = FlareStrings.of(context);
    final media = FlareMediaScope.maybeOf(context);
    final hold = mouse != null;
    late final VoiceCapture voice;
    voice = VoiceCapture(
      onLimit: () => _release(voice, _cancelVoice),
      onInterrupt: () => _pauseVoice(voice, strings),
    );
    _setState(() {
      _closeTransientPanels();
      _voices[id] = voice;
      if (hold) {
        _mouse = mouse;
        _held = voice;
      }
    });
    await media?.stopVoice();
    if (!mounted || voice != _voice) return;
    final started = await voice.start(strings, hold: hold);
    if (!mounted || voice != _held) return;
    if (started) {
      _voicePortal.show();
    } else {
      _closeVoice(voice);
      _showTip(voice.error ?? FlareComposerStrings.of(context).tip(_mouse));
    }
  }

  void _endPress() {
    _voicePress.currentState?.reset();
    _held = null;
    _cancelLevels = null;
    _dismissFeedback();
  }

  void _pauseVoice(VoiceCapture voice, FlareStrings strings) {
    if (voice == _held) _endPress();
    if (voice.recording) {
      unawaited(voice.pause(strings));
    } else if (!voice.paused && voice.duration == 0 && !voice.sending) {
      _closeVoice(voice);
      return;
    }
    if (mounted) _setState(() {});
  }

  void _closeVoice(VoiceCapture voice) {
    if (!mounted || !_voices.containsValue(voice)) return;
    if (voice == _held) _endPress();
    _voices.removeWhere((_, current) => current == voice);
    voice.dispose();
    if (mounted) _setState(() {});
  }

  Future<void> _release(VoiceCapture voice, bool cancel) async {
    if (voice == _held) _endPress();
    final copy = FlareComposerStrings.of(context);
    if (!voice.recording) {
      // The press ended while permission or native capture was still pending.
      _closeVoice(voice);
      return;
    }
    if (cancel || voice.tooShort) {
      _closeVoice(voice);
      _showTip(cancel ? copy.cancelled : copy.tooShort);
      return;
    }
    final strings = FlareStrings.of(context);
    final online = !widget.sendBlocked;
    final ready = await voice.pause(strings);
    if (!mounted || voice != _voice) return;
    if (ready && online && !widget.sendBlocked && !_editingOrReplying) {
      final sent = await voice.submit(
        strings,
        (path, ms) => _sendVoice(voice, path, ms),
      );
      if (!mounted) return;
      if (sent) {
        _closeVoice(voice);
        return;
      }
    }
    if (voice == _voice) _setState(() {});
  }

  Future<bool> _sendVoice(VoiceCapture voice, String path, int ms) async {
    if (!mounted ||
        voice != _voice ||
        _editingOrReplying ||
        widget.disabled ||
        widget.sendBlocked ||
        widget.onVoiceSend == null) {
      return false;
    }
    return widget.onVoiceSend!(path, ms);
  }

  Widget _draftBar(VoiceCapture voice) => _VoiceEntry(
    key: ObjectKey(voice),
    effect: _VoiceEffect.draft,
    immediate: voice.duration == 0,
    child: voiceDraftBar(
      capture: voice,
      sendBlocked: widget.sendBlocked,
      onSend: (path, ms) => _sendVoice(voice, path, ms),
      onKeyboard: () {
        final active = mounted && voice == _voice;
        _closeVoice(voice);
        if (active) _focusInput();
      },
    ),
  );
}
