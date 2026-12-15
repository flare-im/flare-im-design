part of 'flare_composer.dart';

// The emoji and "+" panels — below the tools on a phone, popovers at their
// keys on a desktop (P6-4) — and the field's focus edge (P6-2).

/// How the field got focus: none, a pointer (or the composer itself), or the
/// keyboard.
enum _FocusEdge { idle, pointer, keyboard }

extension _FlareComposerPanels on FlareComposerState {
  List<FlareComposerAction> get _resolvedActions {
    final actions = widget.actions;
    return resolveFlareComposerActions(
      actions:
          actions == null || widget.onBurnAfterRead == null || widget.editing
          ? actions
          : [
              ...actions,
              FlareComposerAction(
                id: 'burnAfterRead',
                label: FlareStrings.of(context).messageBurnText,
                icon: 'clock',
              ),
            ],
      capabilities: widget.capabilities,
    );
  }

  bool get _hasActionPanel =>
      _resolvedActions.isNotEmpty &&
      (widget.actions != null || widget.onAttach == null);

  /// "+" with nothing to open or attach is hidden, not drawn disabled.
  bool get _plusShown =>
      _allowsTool('attachments') &&
      (_hasActionPanel || widget.onAttach != null);

  FocusNode _triggerOf(_ComposerPanel panel) =>
      panel == _ComposerPanel.emoji ? _emojiTrigger : _moreTrigger;

  /// The emoji or "+" panel itself.
  Widget _panelBody(_ComposerPanel panel, {required bool mobile}) {
    final revision = _panelRevision;
    bool current() => mounted && revision == _panelRevision && _panel == panel;
    return panel == _ComposerPanel.emoji
        ? FlareEmojiStickerPicker(
            onInsertEmoji: (key) {
              if (current()) _insertEmoji(key);
            },
            onSendSticker: widget.disabled || widget.onSendSticker == null
                ? null
                : (package, sticker) {
                    if (current()) _sendSticker(package, sticker);
                  },
            stickerDisabledReason: _sendDisabledReason,
            recentEmoji: _recentEmoji,
            onClose: () {
              if (!current()) return;
              dismissPanel();
              _triggerOf(panel).requestFocus();
            },
          )
        : FlareComposerActionPanel(
            actions: _resolvedActions,
            disabledReason: _sendDisabledReason,
            onAction: (action) {
              if (current()) _activatePanelAction(action);
            },
            loading: widget.actionPanelLoading,
            formFactor: mobile
                ? FlareComposerPanelFormFactor.mobile
                : FlareComposerPanelFormFactor.desktop,
          );
  }

  /// A phone panel below the tools. Escape (an attached keyboard) closes it
  /// and puts focus back on its key.
  Widget _inlinePanel(_ComposerPanel panel) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () {
        dismissPanel();
        _triggerOf(panel).requestFocus();
      },
    },
    child: Focus(
      autofocus: true,
      skipTraversal: true,
      child: _panelBody(panel, mobile: true),
    ),
  );

  /// Opens [panel] as a popover at its key, upwards from it (P6-4). It floats
  /// over the timeline, so the list keeps its place. A tap outside or Escape
  /// closes it, and focus goes back to the key.
  Future<void> _openPopover(_ComposerPanel panel) async {
    final trigger = _triggerOf(panel);
    final anchor = trigger.context == null
        ? null
        : _aboveComposer(
            trigger.rect,
            composerEnd: panel == _ComposerPanel.more,
          );
    final scopes = flareOverlayScopes(context);
    final strings = FlareStrings.of(context);
    final emoji = panel == _ComposerPanel.emoji;
    _popoverTop = anchor?.top;
    _setState(() {
      _closeTransientPanels();
      _panel = panel;
    });
    await FlareActionMenu.showPanel<void>(
      context,
      anchor: anchor,
      builder: (routeContext) {
        _popoverRoute = ModalRoute.of(routeContext);
        return scopes(
          ValueListenableBuilder<int>(
            valueListenable: _popoverRevision,
            builder: (_, _, _) {
              // The route keeps its opening anchor. Leave room if a new
              // status line raises the composer while this panel is open.
              final rise = (anchor?.top ?? 0) - (_popoverTop ?? 0);
              return Padding(
                padding: EdgeInsets.only(bottom: rise > 0 ? rise : 0),
                child: _ComposerPopover(
                  width: emoji
                      ? FlareSizes.componentEmojiPanelWidth
                      : FlareSizes.componentComposerPanelWidth,
                  label: emoji ? strings.composerEmoji : strings.composerMore,
                  child: _panelBody(panel, mobile: false),
                ),
              );
            },
          ),
        );
      },
    );
    _popoverRoute = null;
    if (!mounted) return;
    if (_panel == panel) _setState(() => _panel = null);
    // Not when the panel's action opened a page: focus belongs to the page.
    if (ModalRoute.isCurrentOf(context) ?? true) trigger.requestFocus();
  }

  /// [key] raised 2 over the composer's top edge, so a popover opens 6 above
  /// the bar (the menu's 4 gap + 2) rather than over it (P1). The ＋ panel
  /// ([composerEnd]) ends 10 in from the composer's end (prototype `.kitPop`).
  Rect _aboveComposer(Rect key, {bool composerEnd = false}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return key;
    final origin = box.localToGlobal(Offset.zero);
    final top =
        (origin.dy < key.top ? origin.dy : key.top) - FlareSizes.spacing3xs;
    if (!composerEnd) {
      return Rect.fromLTRB(key.left, top, key.right, key.bottom);
    }
    const inset = FlareSizes.spacing2sm;
    return Directionality.of(context) == TextDirection.rtl
        ? Rect.fromLTRB(origin.dx + inset, top, key.right, key.bottom)
        : Rect.fromLTRB(
            key.left,
            top,
            origin.dx + box.size.width - inset,
            key.bottom,
          );
  }

  void _closePopover() {
    final route = _popoverRoute;
    if (route == null || !route.isActive) return;
    final navigator = route.navigator!;
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }

  /// Panels close inside builds and setState callbacks; the popover's route
  /// closes after the frame.
  void _schedulePopoverClose() {
    final route = _popoverRoute;
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(_popoverRoute, route)) _closePopover();
    });
  }

  /// The host changed the composer: an open popover draws it next frame.
  void _refreshPopover() {
    if (_popoverRoute == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _popoverRoute == null || _panel == null) return;
      final trigger = _triggerOf(_panel!);
      if (trigger.context != null) {
        _popoverTop = _aboveComposer(trigger.rect).top;
      }
      _popoverRevision.value++;
    });
  }

  void _sendSticker(String packageId, String stickerId) {
    // A popover can still hold the callback from the previous frame.
    if (!mounted || widget.disabled || widget.sendBlocked) return;
    widget.onSendSticker?.call(packageId, stickerId);
  }

  void _insertEmoji(String key) {
    _insert('[$key]');
    _recentEmoji = flareRecordEmojiUse(_recentEmoji, key);
    widget.onRecentEmojiChange?.call(_recentEmoji);
  }

  void _fieldPointerDown(PointerDownEvent _) {
    if (!_focusNode.hasFocus) {
      _pointerDown = true;
    } else if (_focusEdge != _FocusEdge.pointer) {
      _setState(() => _focusEdge = _FocusEdge.pointer);
    }
  }

  /// Focus that arrives while a key is down came by the keyboard (Tab).
  void _focusEdgeChanged() {
    if (_focusNode.hasFocus && _phone && _panel != null) {
      _resumeEditing();
    }
    final next = !_focusNode.hasFocus
        ? _FocusEdge.idle
        : _focusEdge != _FocusEdge.idle
        ? _focusEdge
        : !_pointerDown &&
              HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty
        ? _FocusEdge.keyboard
        : _FocusEdge.pointer;
    _pointerDown = false;
    if (next != _focusEdge && mounted) _setState(() => _focusEdge = next);
  }
}

/// A desktop popover's surface: an elevated panel, [width] wide at most, so a
/// narrow window shrinks it. The prototype's radius 14 and soft shadow (P1,
/// E1).
class _ComposerPopover extends StatelessWidget {
  const _ComposerPopover({
    required this.width,
    required this.label,
    required this.child,
  });

  final double width;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final radius = BorderRadius.circular(FlareSizes.radiusXl);
    final dark = flareThemeIsDark(
      FlareTheme.maybeOf(context)?.mode ?? FlareThemeMode.system,
      systemDark: flareSystemDark(context),
    );
    return Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: label,
      child: SizedBox(
        width: width,
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.bgElevated,
              border: Border.all(color: colors.borderPrimary),
              borderRadius: radius,
              boxShadow: FlareShadows.of(
                dark ? Brightness.dark : Brightness.light,
              ).md,
            ),
            child: ClipRRect(borderRadius: radius, child: child),
          ),
        ),
      ),
    );
  }
}
