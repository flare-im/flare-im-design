part of 'application_composition.dart';

/// One host state per pane, plus the cross-pane banner. Contacts, settings,
/// search and media all come through here, so the fallback text stays generic
/// and the panes resolve through the same [FlareWorkspacePaneView] the inbox
/// uses. `offline` is not a pane status: a connection condition belongs to the
/// banner, above panes that may still read fine from cache.
class FlareWorkspaceState {
  const FlareWorkspaceState({
    this.activePane = FlareWorkspacePane.content,
    this.primary = const FlareWorkspacePaneState(),
    this.content = const FlareWorkspacePaneState(),
    this.detail = const FlareWorkspacePaneState(),
    this.banner,
  });
  final FlareWorkspacePane activePane;
  final FlareWorkspacePaneState primary, content, detail;
  final FlareWorkspaceBanner? banner;
}

class FlareWorkspaceFrame extends StatelessWidget {
  const FlareWorkspaceFrame({
    super.key,
    required this.content,
    this.primary,
    this.detail,
    this.state = const FlareWorkspaceState(),
    this.hasDetail = false,
    this.onRetry,
    this.onEmptyAction,
    this.onBannerAction,
    this.onLayoutChange,
    this.label,
    this.loadingText,
    this.emptyText,
    this.failureText,
  });
  final Widget content;
  final Widget? primary, detail;
  final FlareWorkspaceState state;
  final bool hasDetail;
  final ValueChanged<FlareWorkspacePane>? onRetry;
  final ValueChanged<FlareWorkspacePane>? onEmptyAction;
  final VoidCallback? onBannerAction;

  /// See [FlareAppLayout.onLayoutChange].
  final ValueChanged<FlareWorkspacePresentation>? onLayoutChange;
  final String? label;

  /// Generic fallbacks: this frame carries contacts, settings, search and media,
  /// so its default text cannot talk about conversations. Null takes the value
  /// from the strings provider.
  final String? loadingText, emptyText, failureText;

  static FlareSkeletonVariant _skeleton(FlareWorkspacePane pane) =>
      switch (pane) {
        FlareWorkspacePane.primary => FlareSkeletonVariant.conversation,
        FlareWorkspacePane.content => FlareSkeletonVariant.message,
        FlareWorkspacePane.detail => FlareSkeletonVariant.profile,
      };

  static int _rows(FlareWorkspacePane pane) => switch (pane) {
    FlareWorkspacePane.primary => 6,
    FlareWorkspacePane.content => 5,
    FlareWorkspacePane.detail => 1,
  };

  static String _icon(FlareWorkspacePane pane) => switch (pane) {
    FlareWorkspacePane.primary => 'folder',
    FlareWorkspacePane.content => 'chats',
    FlareWorkspacePane.detail => 'info',
  };

  Widget _pane(
    BuildContext context,
    Widget? child,
    FlareWorkspacePaneState paneState,
    FlareWorkspacePane pane,
  ) {
    final strings = FlareStrings.of(context);
    return FlareWorkspacePaneView(
      state: paneState,
      skeleton: _skeleton(pane),
      skeletonRows: _rows(pane),
      emptyIcon: _icon(pane),
      emptyText: emptyText ?? strings.workspaceFrameEmpty,
      failureText: failureText ?? strings.workspaceFrameFailure,
      loadingText: loadingText ?? strings.workspaceFrameLoading,
      onRetry: onRetry == null ? null : () => onRetry!.call(pane),
      onEmptyAction: onEmptyAction == null
          ? null
          : () => onEmptyAction!.call(pane),
      child: child ?? const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final banner = state.banner;
    final bannerAction = workspaceBannerActionVisible(
      banner,
      onBannerAction != null,
    );
    return Column(
      children: [
        if (banner != null && workspaceBannerVisible(banner))
          Padding(
            padding: const EdgeInsets.all(FlareSizes.spacingSm),
            child: FlareStatusBanner(
              text: banner.message,
              tone: workspaceBannerTone(banner.tone),
              actionText: bannerAction ? banner.actionLabel : null,
              onAction: bannerAction ? onBannerAction : null,
            ),
          ),
        Expanded(
          child: FlareAppLayout(
            activePane: state.activePane,
            hasDetail: hasDetail,
            primary: _pane(
              context,
              primary,
              state.primary,
              FlareWorkspacePane.primary,
            ),
            content: _pane(
              context,
              content,
              state.content,
              FlareWorkspacePane.content,
            ),
            detail: _pane(
              context,
              detail,
              state.detail,
              FlareWorkspacePane.detail,
            ),
            onLayoutChange: onLayoutChange,
            label: label,
          ),
        ),
      ],
    );
  }
}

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
class FlareIMAppKit extends StatefulWidget {
  const FlareIMAppKit({
    super.key,
    required this.configuration,
    required this.activeNavigationId,
    required this.destinationBuilder,
    this.overlay,
    this.command,
    this.onNavigate,
    this.onNavigateWithMode,
    this.onIntent,
    this.searchAction,
    this.label,
  });
  final FlareIMAppConfiguration configuration;
  final String activeNavigationId;

  /// Builds the destination for a navigation item id.
  final Widget Function(BuildContext context, String id) destinationBuilder;
  final Widget? overlay, command;

  /// Navigation callback for hosts whose presentation depends on the mode
  /// already resolved by this shell. When supplied it replaces [onNavigate],
  /// so the host never needs to duplicate the responsive breakpoint logic.
  final void Function(String id, FlareApplicationResponsiveMode responsiveMode)?
  onNavigateWithMode;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<FlareNavigationIntent>? onIntent;

  /// The rail action invoked by Command/Control+K on wide layouts.
  final String? searchAction;
  final String? label;

  @override
  State<FlareIMAppKit> createState() => _FlareIMAppKitState();
}

class _FlareIMAppKitState extends State<FlareIMAppKit> {
  static const _searchShortcuts = [
    SingleActivator(LogicalKeyboardKey.keyK, meta: true, includeRepeats: false),
    SingleActivator(LogicalKeyboardKey.keyK, control: true, includeRepeats: false),
  ];

  final List<String> _visited = [];
  final Map<String, ValueNotifier<int>> _depths = {};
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

  @override
  void dispose() {
    for (final depth in _depths.values) {
      depth.removeListener(_onDepth);
    }
    super.dispose();
  }

  void _visit() {
    final known = {
      for (final group in widget.configuration.navigation)
        for (final item in group.items) item.id,
    };
    final active = widget.activeNavigationId;
    _visited.removeWhere((id) => id != active && !known.contains(id));
    if (!_visited.contains(active)) _visited.add(active);
    for (final id in _depths.keys.toList()) {
      if (_visited.contains(id)) continue;
      _depths.remove(id)!.removeListener(_onDepth);
    }
    for (final id in _visited) {
      _depths.putIfAbsent(
        id,
        () => ValueNotifier<int>(0)..addListener(_onDepth),
      );
    }
  }

  void _onDepth() {
    if (mounted) setState(() {});
  }

  KeyEventResult _onSearchShortcut(
    KeyEvent event,
    String action,
    ValueChanged<String> navigate,
  ) {
    if (!_searchShortcuts.any(
          (shortcut) => shortcut.accepts(event, HardwareKeyboard.instance),
        ) ||
        ModalRoute.isCurrentOf(context) == false) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    navigate(action);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final mode = flareApplicationResponsiveModeForWidth(
        constraints.maxWidth,
        textScale: MediaQuery.textScalerOf(context).scale(1),
      );
      final mobile = mode == FlareApplicationResponsiveMode.mobile;
      final active = widget.activeNavigationId;
      final navigationHidden = mobile &&
          ((_depths[active]?.value ?? 0) > 0 || MediaQuery.viewInsetsOf(context).bottom > 0);
      void navigate(String id) {
        final contextual = widget.onNavigateWithMode;
        if (contextual != null) {
          contextual(id, mode);
        } else {
          widget.onNavigate?.call(id);
        }
      }

      final searchAction = widget.searchAction;
      final searchAvailable = !mobile &&
          searchAction != null &&
          widget.configuration.navigationActions.any(
            (action) => action.id == searchAction && action.visible && !action.disabled,
          );
      final destinations = Stack(
        key: _destinationsKey,
        fit: StackFit.expand,
        children: [
          for (final id in _visited)
            FlareDestinationScope(
              key: ValueKey(id),
              depth: _depths[id]!,
              child: _Destination(
                active: id == active,
                child: Builder(
                  builder: (context) => widget.destinationBuilder(context, id),
                ),
              ),
            ),
        ],
      );
      final colors = FlareColors.of(context);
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
                            groups: widget.configuration.navigation,
                            activeId: active,
                            responsiveMode: mode,
                            // The Web app uses the compact 72px rail at every
                            // non-mobile width; pane density grows in the
                            // destination instead of widening app chrome.
                            presentation: FlareNavigationPresentation.rail,
                            onNavigate: navigate,
                            label: widget.label,
                            identity: widget.configuration.identity,
                            actions: widget.configuration.navigationActions,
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
                    groups: widget.configuration.navigation,
                    activeId: active,
                    responsiveMode: mode,
                    onNavigate: navigate,
                    label: widget.label,
                  ),
                )
              : null,
        ),
      );
      return FlareShellScope(
        responsiveMode: mode,
        child: Focus(
          autofocus: searchAvailable,
          includeSemantics: false,
          skipTraversal: true,
          onKeyEvent: searchAvailable
              ? (_, event) => _onSearchShortcut(event, searchAction, navigate)
              : null,
          child: shell,
        ),
      );
    },
  );
}

/// One destination, kept built while another is active: off stage (laid out,
/// so scroll positions survive, but not painted or hit), with its tickers
/// paused and its focus excluded.
class _Destination extends StatelessWidget {
  const _Destination({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !active,
    child: TickerMode(
      enabled: active,
      child: ExcludeFocus(excluding: !active, child: child),
    ),
  );
}

class FlareConversationListContainer extends StatelessWidget {
  const FlareConversationListContainer({
    super.key,
    required this.child,
    this.state = const FlareViewState(status: FlareViewStatus.ready),
    this.header,
    this.search,
    this.filters,
    this.pinned,
    this.archived,
    this.footer,
    this.loadingMore = false,
    this.onRetry,
    this.onLoadMore,
    this.onRefresh,
    this.refreshLabel,
    this.status,
    this.emptyTitle,
    this.label,
  });
  final Widget child;
  final FlareViewState<List<Object?>> state;
  final Widget? header, search, filters, pinned, archived, footer;

  /// Between the header and the filters (a permission prompt, say), as in Vue.
  final Widget? status;
  final bool loadingMore;
  final VoidCallback? onRetry, onLoadMore;

  /// Pull the ready list down to ask the host for fresh data; the gesture ends when the
  /// future completes. Without it the list does not take the gesture at all.
  final Future<void> Function()? onRefresh;

  /// With [onRefresh], a fine pointer (mouse, trackpad) also gets a refresh key named
  /// this at the end of the filters row, disabled while it runs (Vue `listRefresh.refresh`).
  final String? refreshLabel;

  /// The container's own words for an empty list; `state.emptyTitle` overrides it per state.
  final String? emptyTitle;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final presentation = flareViewPresentation(state.status, state.stale);
    final content = onRefresh == null
        ? child
        : RefreshIndicator(onRefresh: onRefresh!, child: child);
    Widget body = switch (presentation) {
      FlareViewPresentation.content => content,
      // A failed refresh over rows worth keeping: the failure is a banner, the rows stay readable.
      FlareViewPresentation.contentWithNotice => Column(
        children: [
          FlareStatusBanner(
            text: state.error ?? '',
            tone: state.status == FlareViewStatus.error
                ? FlareStatusTone.danger
                : FlareStatusTone.neutral,
            actionText: onRetry == null ? null : FlareStrings.of(context).retry,
            onAction: onRetry,
          ),
          Expanded(child: content),
        ],
      ),
      FlareViewPresentation.state => switch (state.status) {
        FlareViewStatus.empty => Center(
          child: Text(
            state.emptyTitle ?? emptyTitle ?? '',
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        FlareViewStatus.error || FlareViewStatus.offline => Center(
          child: FlareEmptyState(
            icon: 'warning',
            tone: FlareEmptyStateTone.error,
            title: state.error ?? '',
            actionText: onRetry == null ? null : FlareStrings.of(context).retry,
            onAction: onRetry,
          ),
        ),
        // Eight rows may be taller than the box: clipped, never an overflow.
        _ => const SingleChildScrollView(
          physics: NeverScrollableScrollPhysics(),
          child: FlareSkeleton(rows: 8),
        ),
      },
    };
    final refreshKey =
        refreshLabel != null &&
        onRefresh != null &&
        presentation != FlareViewPresentation.state &&
        flareCapabilitiesOf(context).pointer == FlarePointerKind.fine;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        children: [
          if (header != null) header!,
          if (search != null) search!,
          if (status != null) status!,
          if (refreshKey)
            Row(
              children: [
                Expanded(child: filters ?? const SizedBox.shrink()),
                _ListRefreshKey(label: refreshLabel!, onRefresh: onRefresh!),
              ],
            )
          else if (filters != null)
            filters!,
          if (pinned != null && state.status == FlareViewStatus.ready) pinned!,
          Expanded(child: body),
          if (archived != null && state.status == FlareViewStatus.ready)
            archived!,
          if (state.hasMore && !loadingMore && onLoadMore != null)
            IconButton(
              onPressed: onLoadMore,
              icon: const Icon(Icons.expand_more),
            ),
          if (loadingMore) const LinearProgressIndicator(),
          if (footer != null) footer!,
        ],
      ),
    );
  }
}

class FlareFriendListContainer extends FlareConversationListContainer {
  const FlareFriendListContainer({
    super.key,
    required super.child,
    super.state,
    super.header,
    super.search,
    super.filters,
    super.pinned,
    super.archived,
    super.footer,
    super.loadingMore,
    super.onRetry,
    super.onLoadMore,
    super.onRefresh,
    super.refreshLabel,
    super.status,
    super.emptyTitle,
    super.label,
  });
}

/// The list's refresh key for a fine pointer: off while the refresh it started runs.
class _ListRefreshKey extends StatefulWidget {
  const _ListRefreshKey({required this.label, required this.onRefresh});
  final String label;
  final Future<void> Function() onRefresh;
  @override
  State<_ListRefreshKey> createState() => _ListRefreshKeyState();
}

class _ListRefreshKeyState extends State<_ListRefreshKey> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => FlareIconButton(
    icon: 'refresh',
    semanticLabel: widget.label,
    disabled: _busy,
    onPressed: () async {
      setState(() => _busy = true);
      try {
        await widget.onRefresh();
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    },
  );
}
