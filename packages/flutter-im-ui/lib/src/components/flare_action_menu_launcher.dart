part of 'flare_action_menu.dart';

/// An overlay keeps the pointer that began on the trigger. Pushing a route
/// here would cancel that pointer. Local history lets Back dismiss just this
/// overlay and keeps it out of the page stack.
class _MenuLauncher extends StatefulWidget {
  const _MenuLauncher({required this.menu});

  final FlareActionMenu menu;

  @override
  State<_MenuLauncher> createState() => _MenuLauncherState();
}

class _MenuLauncherState extends State<_MenuLauncher>
    with WidgetsBindingObserver {
  final _portal = OverlayPortalController();
  final _panel = GlobalKey<_ActionMenuPanelState>();
  final _focus = FocusNode(debugLabel: 'FlareActionMenu launcher');
  FocusNode get _trigger => widget.menu._triggerFocus ?? _focus;

  LocalHistoryEntry? _history;
  OverlayEntry? _menuSemantics;
  bool _sliding = false;
  bool _animate = false;
  bool _byKeyboard = false;
  bool _focusVisible = false;
  bool get _rail => widget.menu._rail;
  bool get _sourceVisible => TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Once settled, only a new opening can start another entrance.
    if (flareReduceMotion(context)) _animate = false;
    // A shell can retain the trigger in an inactive destination.
    if (!_sourceVisible && _portal.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_sourceVisible) _close();
      });
    }
  }

  @override
  void dispose() {
    final entry = _history;
    _history = null;
    entry?.remove();
    _removeMenuSemantics();
    WidgetsBinding.instance.removeObserver(this);
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _close();
  }

  // LocalHistoryEntry updates the route without notifying a nested
  // NavigatorPopHandler. Let the parent hand Back to this route while open.
  static void _reportHistory(ModalRoute<dynamic>? route) {
    if (route == null || !route.isCurrent) return;
    NavigationNotification(
      canHandlePop: route.popDisposition != RoutePopDisposition.bubble,
    ).dispatch(route.subtreeContext);
  }

  void _open({bool sliding = false}) {
    if (_portal.isShowing || !widget.menu.items.any((item) => item.visible)) {
      return;
    }
    _sliding = sliding;
    _animate = !sliding && !flareReduceMotion(context);
    _byKeyboard =
        !sliding && HardwareKeyboard.instance.logicalKeysPressed.isNotEmpty;
    final route = ModalRoute.of(context);
    _history = LocalHistoryEntry(
      impliesAppBarDismissal: false,
      onRemove: () {
        if (_history == null) {
          // Disposal can remove the trigger while the route itself survives.
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _reportHistory(route),
          );
        } else {
          _hide();
          _reportHistory(route);
        }
      },
    );
    route?.addLocalHistoryEntry(_history!);
    _reportHistory(route);
    WidgetsBinding.instance.addObserver(this);
    _portal.show();
    // The barrier hides the trigger, which would normally be the portal's
    // traversal parent. Give the same panel a parent above the barrier.
    final entry = OverlayEntry(
      builder: (_) => Semantics(
        container: true,
        traversalParentIdentifier: _portal,
        child: const SizedBox.expand(),
      ),
    );
    _menuSemantics = entry;
    Overlay.of(context).insert(entry);
    setState(() {});
  }

  void _removeMenuSemantics() {
    _menuSemantics?.remove();
    _menuSemantics?.dispose();
    _menuSemantics = null;
  }

  void _hide() {
    if (_history == null) return;
    _history = null;
    _sliding = false;
    WidgetsBinding.instance.removeObserver(this);
    _portal.hide();
    _removeMenuSemantics();
    if (_sourceVisible && ModalRoute.isCurrentOf(context) != false) {
      _trigger.requestFocus();
    }
    setState(() {});
  }

  void _close([String? id]) {
    if (!_portal.isShowing) return;
    _history?.remove();
    _hide();
    if (id != null &&
        _sourceVisible &&
        ModalRoute.isCurrentOf(context) != false &&
        widget.menu.items.any(
          (item) => item.id == id && item.visible && item.enabled,
        )) {
      widget.menu.onSelected(id);
    }
  }

  void _toggle() => _portal.isShowing ? _close() : _open();

  void _trace(Offset point, {bool release = false}) {
    if (!_sliding) return;
    final panel = _panel.currentState;
    if (panel == null) {
      // A single move may cross the threshold and land on a row before
      // Flutter has laid out the first frame. Preserve the release as well.
      final entry = _history;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _history == entry && _sliding) {
          if (_panel.currentState == null) return _close();
          _trace(point, release: release);
        }
      });
    } else if (release) {
      _close(panel.hitItem(point));
    } else {
      panel.aimAt(point);
    }
  }

  Widget _surface(BuildContext context) {
    final menu = widget.menu;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget panel = _ActionMenuPanel(
      key: _panel,
      items: menu.items.where((item) => item.visible).toList(),
      label: menu.label,
      sheet: false,
      touch: !_rail,
      byKeyboard: _byKeyboard,
      style: FlareActionMenuStyle.launcher,
      sliding: _sliding,
      width: _rail ? 206 : 168,
      onClose: _close,
    );
    if (_animate) {
      final scale = _rail
          ? FlareSizes.componentMenuScale
          : FlareSizes.componentLauncherScale;
      final opacity = _rail ? FlareOpacity.menu : 0.0;
      panel = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: _rail ? FlareMotion.fast : FlareMotion.launcher,
        curve: _rail ? FlareMotion.fastCurve : FlareMotion.launcherCurve,
        builder: (_, t, child) => Transform.scale(
          scale: scale + (1 - scale) * t,
          alignment: _rail == rtl ? Alignment.topRight : Alignment.topLeft,
          child: Opacity(opacity: opacity + (1 - opacity) * t, child: child),
        ),
        child: panel,
      );
    }
    return panel;
  }

  Widget _overlay(BuildContext context, OverlayChildLayoutInfo info) {
    final anchor = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final media = MediaQuery.of(context);
    // A SafeArea around the trigger may already have consumed the insets.
    // The portal itself spans the overlay, including those physical edges.
    final view = View.of(context);
    final insets = EdgeInsets.fromViewPadding(
      view.padding,
      view.devicePixelRatio,
    );
    final padding = media.padding;
    final layout = _AnchoredMenuLayout(
      anchor: anchor,
      safe: EdgeInsets.fromLTRB(
        math.max(insets.left, padding.left),
        math.max(insets.top, padding.top),
        math.max(insets.right, padding.right),
        math.max(
          math.max(insets.bottom, padding.bottom),
          media.viewInsets.bottom,
        ),
      ),
      textDirection: Directionality.of(context),
      rail: _rail,
    );
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        ModalBarrier(
          onDismiss: _close,
          semanticsLabel: FlareStrings.of(context).close,
          barrierSemanticsDismissible: true,
        ),
        FocusScope(
          autofocus: true,
          // Unhandled shortcuts must not reach the shell behind the menu.
          onKeyEvent: (_, event) {
            if (event.logicalKey == LogicalKeyboardKey.escape) {
              if (event is KeyDownEvent) _close();
              return KeyEventResult.handled;
            }
            return event.logicalKey == LogicalKeyboardKey.tab
                ? KeyEventResult.ignored
                : KeyEventResult.skipRemainingHandlers;
          },
          child: CustomSingleChildLayout(
            delegate: layout,
            child: AbsorbPointer(absorbing: _sliding, child: _surface(context)),
          ),
        ),
      ],
    );
    return BlockSemantics(
      child: Semantics(
        container: true,
        traversalChildIdentifier: _portal,
        child: stack,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _portal,
    overlayChildBuilder: _overlay,
    child: RawGestureDetector(
      gestures: {
        _LauncherSlide: GestureRecognizerFactoryWithHandlers<_LauncherSlide>(
          _LauncherSlide.new,
          (recognizer) {
            recognizer.side = _rail
                ? (Directionality.of(context) == TextDirection.rtl ? -1 : 1)
                : 0;
            recognizer.onStart = () => _open(sliding: true);
            recognizer.onMove = _trace;
            recognizer.onRelease = (point) => _trace(point, release: true);
            recognizer.onCancel = _close;
          },
        ),
      },
      child: FocusableActionDetector(
        focusNode: _trigger,
        onShowFocusHighlight: (visible) =>
            setState(() => _focusVisible = visible),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _toggle();
              return null;
            },
          ),
        },
        descendantsAreFocusable: false,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
            border: _focusVisible && !_portal.isShowing
                ? Border.all(
                    color: FlareColors.of(context).primaryText,
                    width: 2,
                  )
                : null,
          ),
          child: _ActionMenuOpen(
            open: _portal.isShowing,
            child: Builder(
              builder: (context) => widget.menu.builder(context, _toggle),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Claim the slide at 10 logical pixels and cancel the button's normal tap.
/// Smaller movements stay with the button. There is no long-press timer.
class _LauncherSlide extends PrimaryPointerGestureRecognizer {
  _LauncherSlide()
    : super(
        preAcceptSlopTolerance: null,
        postAcceptSlopTolerance: null,
        allowedButtonsFilter: (buttons) => buttons == kPrimaryButton,
      );

  late int side;
  late VoidCallback onStart, onCancel;
  late ValueChanged<Offset> onMove, onRelease;
  bool _tracking = false;

  @override
  String get debugDescription => 'launcher slide';

  @override
  void handlePrimaryPointer(PointerEvent event) {
    if (event is PointerMoveEvent) {
      if (!_tracking) {
        final delta = event.position - initialPosition!.global;
        if (delta.dy < 10 && delta.dx * side < 10) return;
        resolve(GestureDisposition.accepted);
        _tracking = true;
        onStart();
      }
      onMove(event.position);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (!_tracking) {
        resolve(GestureDisposition.rejected);
      } else {
        _tracking = false;
        event is PointerUpEvent ? onRelease(event.position) : onCancel();
      }
    }
  }
}
