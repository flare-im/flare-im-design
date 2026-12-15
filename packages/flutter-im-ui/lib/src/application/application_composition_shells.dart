part of 'application_composition.dart';

class FlareAdaptiveNavigation extends StatefulWidget {
  const FlareAdaptiveNavigation({
    super.key,
    required this.groups,
    required this.activeId,
    required this.responsiveMode,
    this.presentation,
    this.onNavigate,
    this.label,
    this.identity,
    this.newAction,
    this.searchAction,
    this.newActionFocusNode,
  });
  final List<FlareNavigationGroup> groups;
  final String activeId;
  final FlareApplicationResponsiveMode responsiveMode;
  final FlareNavigationPresentation? presentation;
  final ValueChanged<String>? onNavigate;
  final String? label;

  /// The rail's header (see [FlareIMAppConfiguration]); the bottom bar and the
  /// sidebars leave it out.
  final FlareNavigationIdentity? identity;
  final FlareNavigationItem? newAction, searchAction;

  /// Focus of the rail's ＋, for a shell that opens its menu from the keyboard.
  final FocusNode? newActionFocusNode;

  List<FlareNavigationItem> get _items => groups
      .expand((group) => group.items)
      .where((item) => item.visible)
      .toList(growable: false);
  int get _selectedIndex {
    final index = _items.indexWhere((item) => item.id == activeId);
    return index < 0 ? 0 : index;
  }

  Widget _icon(FlareNavigationItem item) {
    final badge = item.badge;
    final icon = FlareIcon.themed(
      item.icon,
      semanticLabel: item.accessibilityLabel ?? item.label,
    );
    if (badge == null) return icon;
    final text = badge.kind == FlareNavigationBadgeKind.dot
        ? null
        : badge.kind == FlareNavigationBadgeKind.mention
        ? (badge.label ?? '@')
        : flareCountBadgeText(badge.count, more: badge.more);
    return Badge(label: text == null ? null : Text(text), child: icon);
  }

  @override
  State<FlareAdaptiveNavigation> createState() => _NavigationState();

  Widget _build(BuildContext context, _NavigationState targets) {
    final items = _items;
    final mode = presentation ?? flareNavigationPresentation(responsiveMode);
    if (mode == FlareNavigationPresentation.bottom) {
      return _BottomBar(
        targets: targets,
        items: items,
        selectedIndex: _selectedIndex,
        onNavigate: onNavigate,
        label: label,
      );
    }
    if (mode == FlareNavigationPresentation.rail) {
      return _NavigationRail(
        targets: targets,
        groups: groups,
        activeId: activeId,
        onNavigate: onNavigate,
        label: label,
        identity: identity,
        newAction: newAction,
        searchAction: searchAction,
        newActionFocusNode: newActionFocusNode,
      );
    }
    final colors = FlareColors.of(context);
    // Material, not ColoredBox: ListTile paints its selection and ink on the
    // nearest Material, so a plain colored box would swallow both.
    return Semantics(
      container: true,
      label: label,
      child: Material(
        color: colors.bgSecondary,
        child: SizedBox(
          width: mode == FlareNavigationPresentation.expandedSidebar
              ? FlareSizes.primaryPaneDefaultWidth
              : FlareSizes.primaryPaneMinWidth,
          child: ListView(
            padding: const EdgeInsets.all(FlareSizes.spacingSm),
            children: [
              for (final group in groups) ...[
                if (group.label != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      FlareSizes.spacingSm,
                      FlareSizes.spacingLg,
                      FlareSizes.spacingSm,
                      FlareSizes.spacingXs,
                    ),
                    child: Text(
                      group.label!,
                      style: TextStyle(
                        color: colors.textTertiary,
                        fontSize: FlareSizes.fontSizeSm,
                      ),
                    ),
                  ),
                for (final item in group.items)
                  ListTile(
                    key: ValueKey(item.id),
                    minTileHeight: FlareSizes.touchTarget,
                    leading: _icon(item),
                    title: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: item.id == activeId,
                    enabled: !item.disabled,
                    onTap: item.disabled
                        ? null
                        : () => onNavigate?.call(item.id),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A new selection replaces the old subtree in the same region immediately.
class FlarePeerTransition extends FlareContentTransition {
  const FlarePeerTransition({
    super.key,
    required super.changeKey,
    required super.child,
  }) : super(motion: FlareContentMotion.peer);
}

class _DrillDown extends StatefulWidget {
  const _DrillDown({required this.list, this.detail});

  final Widget list;
  final Widget? detail;

  @override
  State<_DrillDown> createState() => _DrillDownState();
}

class _DrillDownState extends State<_DrillDown>
    with SingleTickerProviderStateMixin {
  double get _target => widget.detail == null ? 0 : 1;
  late final _progress = AnimationController(vsync: this, value: _target);
  bool get _enabled =>
      !flareReduceMotion(context) && TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_enabled) _progress.value = _target;
  }

  @override
  void didUpdateWidget(_DrillDown oldWidget) {
    super.didUpdateWidget(oldWidget);
    final detail = widget.detail;
    if (!_enabled ||
        (detail != null &&
            oldWidget.detail != null &&
            !Widget.canUpdate(oldWidget.detail!, detail))) {
      _progress.value = _target;
    } else if ((oldWidget.detail == null) != (detail == null)) {
      final closing = detail == null;
      final duration = closing ? FlareMotion.fast : FlareMotion.normal;
      _progress.animateTo(
        _target,
        curve: closing
            ? FlareMotion.fastCurve.flipped
            : FlareMotion.normalCurve,
        duration: duration * (_progress.value - _target).abs(),
      );
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final sign = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        _Destination(active: detail == null, child: widget.list),
        AnimatedBuilder(
          animation: _progress,
          child: detail == null
              ? null
              : FlarePeerTransition(
                  changeKey: detail.key ?? detail.runtimeType,
                  child: detail,
                ),
          builder: (context, child) {
            final t = _progress.value;
            if (child == null && t == 0) return const SizedBox.shrink();
            // Only the empty surface exits. The old route, focus and actions
            // must be gone even when a new selection interrupts closing.
            final from = child == null ? 0.0 : FlareOpacity.inspector;
            return Transform.translate(
              offset: Offset(
                sign * FlareSizes.componentInspectorOffset * (1 - t),
                0,
              ),
              child: Opacity(
                opacity: from + (1 - from) * t,
                child:
                    child ??
                    ColoredBox(color: FlareColors.of(context).bgPrimary),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// The application frame: navigation beside (or under) the panes the host supplies.
///
/// Inside a shell it takes the shell's responsive mode ([FlareShellScope]); on its own it resolves the
/// mode from its own box. It measures **its own box**, not the window, and decides from that width
/// how many panes fit ([flareWorkspacePresentation]): below navigation + list + a usable chat
/// ([flarePaneModeMinWidth], 752 with the tablet rail and the default list) it shows **one
/// pane at a time** — the host's [activePane] — and keeps the navigation rail; a detail is then a
/// page the host routes to, not an overlay over a screen-wide pane. A phone always shows one pane.
/// With no selection, [content] is the root and [primary] can be a wide-only sidebar.
/// Selecting content from a primary list or opening a detail reports a page beyond the root
/// ([FlareDestinationDepth]).
///
/// [onLayoutChange] hands the host the presentation actually in use (pane mode + detail mode) on
/// the first resolution and whenever it changes, so a host never has to guess it back from a width.
class FlareAppLayout extends StatelessWidget {
  const FlareAppLayout({
    super.key,
    required this.content,
    this.navigation,
    this.primary,
    this.detail,
    this.overlay,
    this.floating,
    this.command,
    FlareWorkspacePane? activePane,
    this.hasDetail = false,
    this.primaryWidth = FlareSizes.primaryPaneDefaultWidth,
    this.detailWidth = FlareSizes.detailPaneDefaultWidth,
    this.onPaneBack,
    this.onLayoutChange,
    this.label,
  }) : _selectedPane = activePane;
  final Widget content;
  final Widget? navigation, primary, detail, overlay, floating, command;
  final FlareWorkspacePane? _selectedPane;
  FlareWorkspacePane get activePane =>
      _selectedPane ?? FlareWorkspacePane.content;

  bool get _beyondRoot => switch (_selectedPane) {
    FlareWorkspacePane.content => primary != null,
    FlareWorkspacePane.detail => detail != null,
    FlareWorkspacePane.primary || null => false,
  };

  final bool hasDetail;
  final double primaryWidth, detailWidth;

  /// Collapse the selected panes into a page stack at compact widths. Back
  /// or an edge swipe reports the dismissed pane. The host owns selection
  /// and supplies stable keys to move live content between layouts.
  final ValueChanged<FlareWorkspacePane>? onPaneBack;

  /// The presentation this frame settled on, reported after the first layout
  /// and on every change.
  final ValueChanged<FlareWorkspacePresentation>? onLayoutChange;
  final String? label;

  /// Keep a list's state while a detail replaces it within the same pane.
  static Widget drillDown({required Widget list, Widget? detail}) =>
      _DrillDown(list: list, detail: detail);

  @override
  Widget build(BuildContext context) {
    Widget active() =>
        onPaneBack != null &&
            primary != null &&
            (_beyondRoot || _selectedPane == FlareWorkspacePane.primary)
        ? _CompactPanes(layout: this)
        : switch (activePane) {
            FlareWorkspacePane.primary => primary ?? content,
            FlareWorkspacePane.detail => detail ?? content,
            FlareWorkspacePane.content => content,
          };
    final body = LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : null;
        // Inside a shell the mode is the shell's: it measured the box the whole
        // app lives in. On its own the frame resolves the mode from its box.
        final mode =
            FlareShellScope.responsiveModeOf(context) ??
            (width == null
                ? FlareApplicationResponsiveMode.desktop
                : flareApplicationResponsiveModeForWidth(
                    width,
                    textScale: textScale,
                  ));
        final mobile = mode == FlareApplicationResponsiveMode.mobile;
        final presentation = flareWorkspacePresentation(
          mode,
          hasDetail: hasDetail && detail != null,
          width: width,
          textScale: textScale,
          navigationWidth: navigation == null ? 0 : null,
          primaryWidth: primaryWidth,
          detailWidth: detailWidth,
        );
        final onePane =
            presentation.paneMode == FlareWorkspacePaneMode.singlePane;
        Widget row;
        if (mobile) {
          // A phone shows the host's active pane; its navigation is the shell's.
          row = active();
        } else {
          row = Row(
            children: [
              if (navigation != null) ...[
                navigation!,
                const VerticalDivider(width: 1),
              ],
              // One pane: the host's active pane fills what is left of the rail.
              if (onePane)
                Expanded(child: active())
              else ...[
                if (primary != null) ...[
                  SizedBox(width: primaryWidth, child: primary),
                  const VerticalDivider(width: 1),
                ],
                Expanded(child: FlareThreadScope(child: content)),
                if (presentation.detail ==
                    FlareWorkspaceDetailPresentation.inline) ...[
                  const VerticalDivider(width: 1),
                  SizedBox(width: detailWidth),
                ],
              ],
            ],
          );
          if (!onePane) {
            final overlay =
                presentation.detail == FlareWorkspaceDetailPresentation.overlay;
            final visible =
                presentation.detail ==
                    FlareWorkspaceDetailPresentation.inline ||
                (overlay && activePane == FlareWorkspacePane.detail);
            row = Stack(
              fit: StackFit.expand,
              children: [
                row,
                PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  end: 0,
                  child: _WorkspaceInspector(
                    key: ValueKey(content.key),
                    panel: visible ? detail : null,
                    width: detailWidth,
                    overlay: overlay,
                    availableWidth: width,
                  ),
                ),
              ],
            );
          }
        }
        return FlareDestinationDepth(
          active: onePane && _beyondRoot,
          child: FlareWorkspacePresentationReport(
            presentation: presentation,
            onLayoutChange: onLayoutChange,
            child: row,
          ),
        );
      },
    );
    return Semantics(
      container: true,
      label: label,
      child: Stack(
        fit: StackFit.expand,
        children: [
          body,
          if (overlay != null) overlay!,
          if (floating != null) floating!,
          if (command != null) command!,
        ],
      ),
    );
  }
}

class _CompactPanes extends StatefulWidget {
  const _CompactPanes({required this.layout});
  final FlareAppLayout layout;

  @override
  State<_CompactPanes> createState() => _CompactPanesState();
}

class _CompactPanesState extends State<_CompactPanes> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final enabled = TickerMode.valuesOf(context).enabled;
    return NavigatorPopHandler(
      enabled: enabled,
      // A failed parent pop also notifies disabled sibling handlers.
      onPopWithResult: enabled
          ? (_) => _navigator.currentState?.maybePop()
          : null,
      child: HeroControllerScope.none(
        child: Navigator(
          key: _navigator,
          pages: [
            MaterialPage<void>(
              key: const ValueKey(FlareWorkspacePane.primary),
              child: layout.primary!,
            ),
            if (layout.activePane != FlareWorkspacePane.primary)
              MaterialPage<void>(
                key: const ValueKey(FlareWorkspacePane.content),
                child: layout.content,
              ),
            if (layout.activePane == FlareWorkspacePane.detail)
              MaterialPage<void>(
                key: const ValueKey(FlareWorkspacePane.detail),
                child: layout.detail!,
              ),
          ],
          onDidRemovePage: (page) {
            if (mounted && page.key == ValueKey(widget.layout.activePane)) {
              widget.layout.onPaneBack?.call(widget.layout.activePane);
            }
          },
        ),
      ),
    );
  }
}

class FlareMobileAppShell extends StatelessWidget {
  const FlareMobileAppShell({
    super.key,
    required this.navigation,
    required this.activeNavigationId,
    required this.child,
    this.appBar,
    this.overlay,
    this.floating,
    this.toast,
    this.hideNavigation = false,
    this.onNavigate,
    this.label,
  });
  final List<FlareNavigationGroup> navigation;
  final String activeNavigationId;
  final Widget child;
  final PreferredSizeWidget? appBar;
  final Widget? overlay, floating, toast;
  final bool hideNavigation;
  final ValueChanged<String>? onNavigate;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: Scaffold(
      appBar: appBar,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(bottom: hideNavigation, child: child),
          if (overlay != null) overlay!,
          if (floating != null) floating!,
          if (toast != null) toast!,
        ],
      ),
      bottomNavigationBar: hideNavigation
          ? null
          : SafeArea(
              top: false,
              child: FlareAdaptiveNavigation(
                groups: navigation,
                activeId: activeNavigationId,
                responsiveMode: FlareApplicationResponsiveMode.mobile,
                onNavigate: onNavigate,
              ),
            ),
    ),
  );
}

/// Spec: Layout/DesktopAppShell (`FlareDesktopAppShell`). Adaptive navigation
/// plus the AppLayout pane regions, with the desktop keyboard commands (Escape,
/// ⌘/Ctrl+K, ⌘/Ctrl+F, ⌘/Ctrl+N, ⌘/Ctrl+Shift+D, ⌘/Ctrl+, and Alt+/) emitted as
/// one [onCommand] callback. The shell never decides what a command does.
class FlareDesktopAppShell extends StatelessWidget {
  const FlareDesktopAppShell({
    super.key,
    required this.navigation,
    required this.activeNavigationId,
    required this.content,
    this.primary,
    this.detail,
    this.overlay,
    this.floating,
    this.command,
    this.responsiveMode = FlareApplicationResponsiveMode.desktop,
    this.hasDetail = false,
    this.activePane = FlareWorkspacePane.content,
    this.onNavigate,
    this.onCommand,
    this.onLayoutChange,
    this.label,
  });
  final List<FlareNavigationGroup> navigation;
  final String activeNavigationId;
  final Widget content;
  final Widget? primary, detail, overlay, floating, command;
  final FlareApplicationResponsiveMode responsiveMode;
  final bool hasDetail;

  /// The pane the frame shows when it fits only one (see [FlareAppLayout]).
  final FlareWorkspacePane activePane;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<FlareDesktopShellCommand>? onCommand;

  /// See [FlareAppLayout.onLayoutChange].
  final ValueChanged<FlareWorkspacePresentation>? onLayoutChange;
  final String? label;

  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
    SingleActivator(LogicalKeyboardKey.keyK, control: true):
        FlareOpenCommandPaletteIntent(),
    SingleActivator(LogicalKeyboardKey.keyK, meta: true):
        FlareOpenCommandPaletteIntent(),
    SingleActivator(LogicalKeyboardKey.keyF, control: true):
        FlareOpenSearchIntent(),
    SingleActivator(LogicalKeyboardKey.keyF, meta: true):
        FlareOpenSearchIntent(),
    SingleActivator(LogicalKeyboardKey.keyN, control: true):
        FlareNewConversationIntent(),
    SingleActivator(LogicalKeyboardKey.keyN, meta: true):
        FlareNewConversationIntent(),
    SingleActivator(LogicalKeyboardKey.keyD, control: true, shift: true):
        FlareToggleDetailsIntent(),
    SingleActivator(LogicalKeyboardKey.keyD, meta: true, shift: true):
        FlareToggleDetailsIntent(),
    SingleActivator(LogicalKeyboardKey.comma, control: true):
        FlareOpenSettingsIntent(),
    SingleActivator(LogicalKeyboardKey.comma, meta: true):
        FlareOpenSettingsIntent(),
    SingleActivator(LogicalKeyboardKey.slash, alt: true):
        FlareOpenMoreActionsIntent(),
  };

  CallbackAction<T> _emit<T extends Intent>(FlareDesktopShellCommand value) =>
      CallbackAction<T>(
        onInvoke: (_) {
          onCommand?.call(value);
          return null;
        },
      );

  @override
  Widget build(BuildContext context) {
    // A desktop shell is told its presentation rather than measuring for it;
    // the layout inside reads it from the scope.
    final layout = FlareShellScope(
      responsiveMode: responsiveMode,
      child: FlareAppLayout(
        navigation: FlareAdaptiveNavigation(
          groups: navigation,
          activeId: activeNavigationId,
          responsiveMode: responsiveMode,
          onNavigate: onNavigate,
        ),
        primary: primary,
        content: content,
        detail: detail,
        hasDetail: hasDetail,
        activePane: activePane,
        overlay: overlay,
        floating: floating,
        command: command,
        onLayoutChange: onLayoutChange,
        label: label,
      ),
    );
    if (onCommand == null) return layout;
    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Shortcuts(
        shortcuts: _shortcuts,
        child: Actions(
          actions: {
            DismissIntent: _emit<DismissIntent>(
              FlareDesktopShellCommand.closeOverlay,
            ),
            FlareOpenCommandPaletteIntent: _emit<FlareOpenCommandPaletteIntent>(
              FlareDesktopShellCommand.openCommandPalette,
            ),
            FlareOpenSearchIntent: _emit<FlareOpenSearchIntent>(
              FlareDesktopShellCommand.openSearch,
            ),
            FlareNewConversationIntent: _emit<FlareNewConversationIntent>(
              FlareDesktopShellCommand.newConversation,
            ),
            FlareToggleDetailsIntent: _emit<FlareToggleDetailsIntent>(
              FlareDesktopShellCommand.toggleDetails,
            ),
            FlareOpenSettingsIntent: _emit<FlareOpenSettingsIntent>(
              FlareDesktopShellCommand.openSettings,
            ),
            FlareOpenMoreActionsIntent: _emit<FlareOpenMoreActionsIntent>(
              FlareDesktopShellCommand.moreActions,
            ),
          },
          child: Focus(autofocus: true, child: layout),
        ),
      ),
    );
  }
}

/// The phone's bottom bar (prototype `.phone .nav`): one row of tabs under a
/// hairline, the selected one told by colour alone (no pill). 11/500 labels
/// and 24 glyphs with the rail's badges.
class _BottomBar extends StatelessWidget {
  final _NavigationState targets;
  const _BottomBar({
    required this.targets,
    required this.items,
    required this.selectedIndex,
    required this.onNavigate,
    required this.label,
  });

  final List<FlareNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<String>? onNavigate;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Semantics(
      container: true,
      label: label,
      child: Material(
        color: colors.bgPrimary,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.borderPrimary)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                FlareSizes.spacingSm,
                FlareSizes.spacing2xs,
                FlareSizes.spacingSm,
                0,
              ),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: FlareSizes.spacingXs),
                    Expanded(
                      key: ValueKey(items[i].id),
                      child: targets.entry(
                        items[i],
                        i == selectedIndex,
                        (t) => _tab(colors, items[i], i == selectedIndex, t),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
    FlareColors colors,
    FlareNavigationItem item,
    bool active,
    double t,
  ) {
    final foreground = Color.lerp(colors.textSecondary, colors.primaryText, t)!;
    return Semantics(
      button: true,
      selected: active,
      enabled: !item.disabled,
      label: _navigationLabel(item),
      onTap: item.disabled ? null : () => onNavigate?.call(item.id),
      excludeSemantics: true,
      // Prototype `.nav button`: 4/2 padding round a 29-high icon box, a 2 gap
      // and the 11/1.25 label, 52.8 high in all; radius md.
      child: InkWell(
        focusNode: targets.focus[item.id],
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        onTap: item.disabled ? null : () => onNavigate?.call(item.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: FlareSizes.spacingXs,
            horizontal: FlareSizes.spacing3xs,
          ),
          child: Builder(
            builder: (context) => Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 29,
                  child: Center(
                    child: IconTheme(
                      data: IconThemeData(color: foreground),
                      child: _NavigationRail.flareBadged(
                        context,
                        item,
                        FlareSizes.iconSizeLg,
                        ring: colors.bgPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: FlareSizes.spacing3xs),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: FlareSizes.fontSizeXs,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
