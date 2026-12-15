part of 'application_composition.dart';

/// One host state per pane, plus the cross-pane banner. Contacts, settings,
/// search and media all come through here, so the fallback text stays generic
/// and the panes resolve through the same [FlareWorkspacePaneView] the inbox
/// uses. `offline` is not a pane status: a connection condition belongs to the
/// banner, above panes that may still read fine from cache.
class FlareWorkspaceState {
  const FlareWorkspaceState({
    FlareWorkspacePane? activePane,
    this.primary = const FlareWorkspacePaneState(),
    this.content = const FlareWorkspacePaneState(),
    this.detail = const FlareWorkspacePaneState(),
    this.banner,
  }) : _selectedPane = activePane;

  // Preserve the absence of a selection through to FlareAppLayout. A sidebar
  // beside the default content on wide screens need not be a phone menu.
  final FlareWorkspacePane? _selectedPane;

  /// The visible pane. Omit the selection for a content root, or select
  /// primary → content when navigating from a list to a page.
  FlareWorkspacePane get activePane =>
      _selectedPane ?? FlareWorkspacePane.content;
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
    Widget child,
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
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    // A wrapper around a missing list would make the layout count content
    // as a page reached from that list. Keep state-only panes while loading,
    // empty or failed.
    Widget? optionalPane(
      Widget? child,
      FlareWorkspacePaneState paneState,
      FlareWorkspacePane pane,
    ) {
      if (child == null && paneState.status == FlareWorkspacePaneStatus.ready) {
        return null;
      }
      return _pane(context, child ?? const SizedBox.shrink(), paneState, pane);
    }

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
            activePane: state._selectedPane,
            hasDetail: hasDetail,
            primary: optionalPane(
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
            detail: optionalPane(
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

class _InboxBody extends StatefulWidget {
  const _InboxBody({required this.ready, required this.child});
  final bool ready;
  final Widget child;

  @override
  State<_InboxBody> createState() => _InboxBodyState();
}

class _InboxBodyState extends State<_InboxBody> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    _shown |= widget.ready;
    return FlareContentTransition(changeKey: _shown, child: widget.child);
  }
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
    this.status,
    this.emptyTitle,
    this.errorDescription,
    this.retryText,
    this.label,
  });
  final Widget child;
  final FlareViewState<List<Object?>> state;
  final Widget? header, search, filters, pinned, archived, footer;

  /// Under the filters (a connection notice, a sync row), as in Vue and the
  /// prototype: header, search, filters, status.
  final Widget? status;

  /// The failure state's line under its title ([FlareViewState.error]).
  final String? errorDescription;

  /// The failure state's primary button; the kit's retry word when null.
  final String? retryText;
  final bool loadingMore;
  final VoidCallback? onRetry, onLoadMore;

  /// Pull the ready list down to ask the host for fresh data; the gesture ends when the
  /// future completes. Without it the list does not take the gesture at all.
  final Future<void> Function()? onRefresh;

  /// The container's own words for an empty list; `state.emptyTitle` overrides it per state.
  final String? emptyTitle;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final presentation = flareViewPresentation(state.status, state.stale);
    final content = onRefresh == null
        ? child
        : FlareRefreshIndicator(onRefresh: onRefresh!, child: child);
    final stale = presentation == FlareViewPresentation.contentWithNotice;
    final body = switch (presentation) {
      FlareViewPresentation.content ||
      FlareViewPresentation.contentWithNotice => content,
      FlareViewPresentation.state => switch (state.status) {
        FlareViewStatus.empty => Center(
          child: Text(
            state.emptyTitle ?? emptyTitle ?? '',
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        // A list that did not load is not an alarm: a neutral cloud, the
        // reason and one primary way back (prototype `#start-error-error`).
        FlareViewStatus.error || FlareViewStatus.offline => Center(
          child: SingleChildScrollView(
            child: FlareEmptyState(
              icon: 'cloud-off',
              title: state.error ?? '',
              description: errorDescription,
              actions: [
                if (onRetry != null)
                  FlareButton(
                    label: retryText ?? FlareStrings.of(context).retry,
                    size: FlareControlSize.lg,
                    onPressed: onRetry,
                  ),
              ],
            ),
          ),
        ),
        _ => const FlareInboxPlaceholder(),
      },
    };
    return Semantics(
      container: true,
      label: label,
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, available) => Column(
                children: [
                  if (header != null) header!,
                  if (search != null) search!,
                  if (filters != null) filters!,
                  if (status != null) status!,
                  if (pinned != null && state.status == FlareViewStatus.ready)
                    pinned!,
                  if (stale)
                    FlareContentTransition(
                      enter: true,
                      changeKey: state.status,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          FlareSizes.spacingMd,
                          FlareSizes.spacingSm,
                          FlareSizes.spacingMd,
                          0,
                        ),
                        child: FlareStatusBanner(
                          text: state.error ?? '',
                          tone: state.status == FlareViewStatus.error
                              ? FlareStatusTone.danger
                              : FlareStatusTone.neutral,
                          actionText: onRetry == null
                              ? null
                              : FlareStrings.of(context).retry,
                          onAction: onRetry,
                        ),
                      ),
                    ),
                  Expanded(
                    child: ConversationListArea(
                      height: available.maxHeight,
                      child: _InboxBody(
                        ready: presentation != FlareViewPresentation.state,
                        child: body,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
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

/// Keeps the platform pull gesture and its pending future across a live
/// preference change. Only the visual feedback differs in reduced motion.
class FlareRefreshIndicator extends StatefulWidget {
  const FlareRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  State<FlareRefreshIndicator> createState() => _FlareRefreshIndicatorState();
}

class _FlareRefreshIndicatorState extends State<FlareRefreshIndicator> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = flareReduceMotion(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (reduced)
          RefreshIndicator.noSpinner(onRefresh: _refresh, child: widget.child)
        else
          RefreshIndicator(onRefresh: _refresh, child: widget.child),
        if (reduced && _refreshing)
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            child: IgnorePointer(
              child: FlareStatusBanner(
                text: FlareStrings.of(context).loading,
                tone: FlareStatusTone.neutral,
              ),
            ),
          ),
      ],
    );
  }
}

/// Keeps a keyed post at its reading position when rows above it change.
class FlareFeedSliver extends SliverList {
  FlareFeedSliver({
    super.key,
    required super.itemBuilder,
    required super.itemCount,
    required super.findChildIndexCallback,
  }) : super.builder();

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _FeedRows(childManager: context as SliverMultiBoxAdaptorElement);
}

class _FeedRows extends RenderSliverList {
  _FeedRows({required super.childManager});

  ({RenderBox row, double offset, double scroll})? _anchor;

  // A large image can evict the anchor during super.performLayout. Measure
  // only the mounted prefix first. Clean children reuse their existing layout.
  double? _mountedOffset(RenderBox anchor) {
    final first = firstChild;
    if (first == null) return null;
    final start = childScrollOffset(first);
    if (start == null) return null;
    final boxes = constraints.asBoxConstraints();
    var offset = start;
    var index = indexOf(first);
    for (var row = firstChild; row != null; row = childAfter(row)) {
      if (indexOf(row) != index++) return null;
      if (row == anchor) return offset;
      row.layout(boxes, parentUsesSize: true);
      offset += paintExtentOf(row);
    }
    return null;
  }

  @override
  void performLayout() {
    final anchor = _anchor;
    _anchor = null;
    final scroll = constraints.scrollOffset;
    if (anchor != null &&
        anchor.scroll == scroll &&
        anchor.row.parent == this) {
      final offset = _mountedOffset(anchor.row);
      if (offset != null && offset != anchor.offset) {
        // Let the viewport correct before painting, without a synthetic scroll
        // that would trigger pagination or compete with a user gesture.
        geometry = SliverGeometry(
          scrollOffsetCorrection: offset - anchor.offset,
        );
        return;
      }
    }
    super.performLayout();
    if (geometry?.scrollOffsetCorrection != null || scroll <= 0) return;
    for (var row = firstChild; row != null; row = childAfter(row)) {
      if (childMainAxisPosition(row) + row.size.height > 0) {
        _anchor = (row: row, offset: childScrollOffset(row)!, scroll: scroll);
        break;
      }
    }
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
    super.status,
    super.emptyTitle,
    super.errorDescription,
    super.retryText,
    super.label,
  });
}

/// Scrolls the list under [child] back to the top when the person taps the
/// destination's navigation item again at its root ([FlareDestinationScope]).
class _ScrollTopOnReselect extends StatefulWidget {
  const _ScrollTopOnReselect({required this.child});
  final Widget child;
  @override
  State<_ScrollTopOnReselect> createState() => _ScrollTopOnReselectState();
}

class _ScrollTopOnReselectState extends State<_ScrollTopOnReselect> {
  Listenable? _reselect;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reselect = FlareDestinationScope.reselectOf(context);
    if (reselect == _reselect) return;
    _reselect?.removeListener(_toTop);
    _reselect = reselect?..addListener(_toTop);
  }

  @override
  void dispose() {
    _reselect?.removeListener(_toTop);
    super.dispose();
  }

  void _toTop() {
    ScrollPosition? position;
    void visit(Element element) {
      if (position != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final scroll = (element.state as ScrollableState).position;
        if (scroll.axis == Axis.vertical &&
            scroll.hasContentDimensions &&
            scroll.maxScrollExtent > scroll.minScrollExtent) {
          position = scroll;
          return;
        }
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    final list = position;
    if (list == null || list.pixels <= list.minScrollExtent) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      list.jumpTo(list.minScrollExtent);
    } else {
      list.animateTo(
        list.minScrollExtent,
        duration: FlareMotion.fast,
        curve: FlareMotion.fastCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
