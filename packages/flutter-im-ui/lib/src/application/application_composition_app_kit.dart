part of 'application_composition.dart';

/// The application shell (FR-095). It measures its own box — not the window —
/// for the responsive mode and hands that mode down ([FlareShellScope]), draws
/// the navigation the mode calls for, and builds one destination per navigation
/// item with [destinationBuilder]. A destination arranges its own panes
/// ([FlareAppLayout], [FlareWorkspaceFrame], `FlareConversationWorkspace`).
///
/// Every destination opened so far stays built (off stage, without tickers,
/// focus or semantics while another is active), so coming back finds the list
/// scrolled where it was and the chat still open; the destinations survive a
/// change of mode too. The phone navigation steps aside while the active
/// destination shows a page beyond its root ([FlareDestinationDepth]).
///
/// Roots follow [resolveNavigationVisit]: when the active root's item goes
/// away the shell shows the latest visited root still present (else the
/// first) and asks the host to navigate there. Tapping the active root again
/// tells the host (which returns to the root page if it is beyond it); at the
/// root the destination's first scrollable vertical list returns to the top.
///
/// On wide layouts with a hardware keyboard, Primary+K invokes
/// [FlareIMAppConfiguration.searchAction], Primary+N opens the rail's ＋ menu,
/// and Primary+F and Primary+Comma go to [onShortcut]. None of them fire while
/// a modal is up or an input method is composing.
class FlareIMAppKit extends StatefulWidget {
  const FlareIMAppKit({
    super.key,
    required this.configuration,
    required this.activeNavigationId,
    required this.destinationBuilder,
    this.isDestinationNested,
    this.overlay,
    this.command,
    this.onNavigate,
    this.onNavigateWithMode,
    this.onIntent,
    this.onShortcut,
    this.label,
  });
  final FlareIMAppConfiguration configuration;
  final String activeNavigationId;

  /// Builds the destination for a navigation item id.
  final Widget Function(BuildContext context, String id) destinationBuilder;

  /// Reports a host-managed page beyond the root of each visited destination.
  /// Only the active destination can hide the phone navigation.
  final bool Function(String id)? isDestinationNested;
  final Widget? overlay, command;

  /// Navigation callback for hosts whose presentation depends on the mode
  /// already resolved by this shell. When supplied it replaces [onNavigate],
  /// so the host never needs to duplicate the responsive breakpoint logic.
  final void Function(String id, FlareApplicationResponsiveMode responsiveMode)?
  onNavigateWithMode;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<FlareNavigationIntent>? onIntent;

  /// The wide-layout shortcuts whose effect depends on the host's page:
  /// [FlareDesktopShortcutAction.search] (Primary+F, find in the open chat;
  /// nothing without one) and [FlareDesktopShortcutAction.openSettings]
  /// (Primary+Comma).
  final ValueChanged<FlareDesktopShortcutAction>? onShortcut;
  final String? label;

  @override
  State<FlareIMAppKit> createState() => _FlareIMAppKitState();
}

class _FlareIMAppKitState extends State<FlareIMAppKit> {
  List<String> _visited = const [];
  late String _active;
  String? _fallback;
  FlareApplicationResponsiveMode? _mode;
  final Map<String, ValueNotifier<int>> _depths = {};
  final Map<String, ValueNotifier<int>> _reselects = {};
  final FocusNode _newFocus = FocusNode(debugLabel: 'navigation new');
  // Keeps the destinations' state when a change of mode moves them to another
  // parent (the phone scaffold body or the row beside the rail).
  final GlobalKey _destinationsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _visit();
  }

  @override
  void didUpdateWidget(FlareIMAppKit oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visit();
  }

  // The depth counts are not disposed: a page leaving with the shell changes
  // its count after the frame (FlareDestinationDepth), when the shell is gone.
  @override
  void dispose() {
    for (final depth in _depths.values) {
      depth.removeListener(_onDepth);
    }
    _newFocus.dispose();
    super.dispose();
  }

  void _visit() {
    final visit = resolveNavigationVisit(
      [
        for (final group in widget.configuration.navigation)
          for (final item in group.items)
            if (item.visible) item.id,
      ],
      widget.activeNavigationId,
      _visited,
    );
    _active = visit.active;
    _visited = visit.visited;
    for (final id in _depths.keys.toList()) {
      if (_visited.contains(id)) continue;
      _depths.remove(id)!.removeListener(_onDepth);
      _reselects.remove(id);
    }
    for (final id in _visited) {
      _depths.putIfAbsent(
        id,
        () => ValueNotifier<int>(0)..addListener(_onDepth),
      );
      _reselects.putIfAbsent(id, () => ValueNotifier<int>(0));
    }
    // The host still names a root that is gone: tell it where the shell went.
    final target = visit.active;
    if (target == widget.activeNavigationId || target == _fallback) return;
    _fallback = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fallback = null;
      if (mounted && widget.activeNavigationId != target && _active == target) {
        _navigate(target);
      }
    });
  }

  void _onDepth() {
    if (mounted) setState(() {});
  }

  void _navigate(String id) {
    final contextual = widget.onNavigateWithMode;
    if (contextual != null) {
      contextual(id, _mode ?? FlareApplicationResponsiveMode.mobile);
    } else {
      widget.onNavigate?.call(id);
    }
  }

  void _onNavigate(String id) {
    // The active root again, at its root page: its list goes back to the top.
    if (id == _active && (_depths[id]?.value ?? 0) == 0) {
      _reselects[id]?.value++;
    }
    _navigate(id);
  }

  /// An input method is composing in the focused field.
  static bool _composing() {
    var composing = false;
    FocusManager.instance.primaryFocus?.context?.visitAncestorElements((
      element,
    ) {
      if (element is! StatefulElement) return true;
      final state = element.state;
      if (state is! TextInputClient) return true;
      final range =
          (state as TextInputClient).currentTextEditingValue?.composing;
      composing = range != null && range.isValid && !range.isCollapsed;
      return false;
    });
    return composing;
  }

  static bool _usable(FlareNavigationItem? item) =>
      item != null && item.visible && !item.disabled;

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final primary = flarePrimaryIsCommand()
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    if (!primary || keyboard.isAltPressed || keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final action = resolveDesktopShortcut(
      event.logicalKey.keyLabel,
      primary: true,
    );
    if (action == null ||
        ModalRoute.isCurrentOf(context) == false ||
        _composing()) {
      return KeyEventResult.ignored;
    }
    final configuration = widget.configuration;
    switch (action) {
      case FlareDesktopShortcutAction.commandPalette:
        final search = configuration.searchAction;
        if (!_usable(search)) return KeyEventResult.ignored;
        _navigate(search!.id);
      case FlareDesktopShortcutAction.newConversation:
        final key = _newFocus.context;
        if (!_usable(configuration.newAction) || key == null) {
          return KeyEventResult.ignored;
        }
        // Focus first, so Escape hands focus back to the ＋.
        _newFocus.requestFocus();
        Actions.maybeInvoke(key, const ActivateIntent());
      case FlareDesktopShortcutAction.search ||
          FlareDesktopShortcutAction.openSettings:
        final onShortcut = widget.onShortcut;
        if (onShortcut == null) return KeyEventResult.ignored;
        onShortcut(action);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final active = _active;
      final belowRoot = (_depths[active]?.value ?? 0) > 0;
      // A full-page drill-down also covers the rail when the list and
      // content cannot fit together. Measure with the rail reserved so
      // reclaiming its width cannot immediately reopen the split.
      final fullPage =
          belowRoot &&
          flarePaneModeForWidth(
                constraints.maxWidth - MediaQuery.paddingOf(context).horizontal,
                navigationWidth: FlareSizes.navigationRailWidth + 1,
                textScale: scale,
              ) ==
              FlareWorkspacePaneMode.singlePane;
      final mode = fullPage
          ? FlareApplicationResponsiveMode.mobile
          : flareApplicationResponsiveModeForWidth(
              constraints.maxWidth,
              textScale: scale,
            );
      _mode = mode;
      final mobile = mode == FlareApplicationResponsiveMode.mobile;
      final navigationHidden =
          mobile && (belowRoot || MediaQuery.viewInsetsOf(context).bottom > 0);
      final destinations = FlareContentTransition(
        key: _destinationsKey,
        changeKey: active,
        retainChild: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (final id in _visited)
              FlareDestinationScope(
                key: ValueKey(id),
                depth: _depths[id]!,
                reselect: _reselects[id],
                child: _Destination(
                  active: id == active,
                  child: _ScrollTopOnReselect(
                    child: Builder(
                      builder: (context) => FlareDestinationDepth(
                        active: widget.isDestinationNested?.call(id) ?? false,
                        child: widget.destinationBuilder(context, id),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
      final colors = FlareColors.of(context);
      final configuration = widget.configuration;
      final shell = Semantics(
        container: true,
        label: widget.label,
        child: Scaffold(
          backgroundColor: colors.bgPrimary,
          body: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                bottom: !mobile || navigationHidden,
                child: mobile
                    ? destinations
                    : Row(
                        children: [
                          FlareAdaptiveNavigation(
                            groups: configuration.navigation,
                            activeId: active,
                            responsiveMode: mode,
                            // One compact 72 rail at every non-phone width;
                            // pane density grows in the destination instead.
                            presentation: FlareNavigationPresentation.rail,
                            onNavigate: _onNavigate,
                            label: widget.label,
                            identity: configuration.identity,
                            newAction: configuration.newAction,
                            searchAction: configuration.searchAction,
                            newActionFocusNode: _newFocus,
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(child: destinations),
                        ],
                      ),
              ),
              if (widget.overlay != null) widget.overlay!,
              if (widget.command != null) widget.command!,
            ],
          ),
          bottomNavigationBar: mobile && !navigationHidden
              ? SafeArea(
                  top: false,
                  child: FlareAdaptiveNavigation(
                    groups: configuration.navigation,
                    activeId: active,
                    responsiveMode: mode,
                    onNavigate: _onNavigate,
                    label: widget.label,
                  ),
                )
              : null,
        ),
      );
      return FlareShellScope(
        responsiveMode: mode,
        child: Focus(
          autofocus: !mobile,
          includeSemantics: false,
          skipTraversal: true,
          onKeyEvent: mobile ? null : (_, event) => _onKey(event),
          child: shell,
        ),
      );
    },
  );
}
