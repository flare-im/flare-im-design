import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;

import '../models/conversation_row_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'conversation_list_scope.dart';
import 'flare_avatar.dart';
import 'flare_overlay.dart' show flareReduceMotion;
import 'flare_content_transition.dart';
import 'flare_conversation_row.dart';

/// The inbox — a virtualised list of [FlareConversationRow]s.
/// Spec: Conversation/ConversationList (`FlareConversationList`).
///
/// Uses [SliverList] so rendering is O(visible), never a full re-layout
/// on update (spec requirement). Behaviour and [items] come from the host.
class FlareConversationList extends StatelessWidget {
  const FlareConversationList({
    super.key,
    required this.items,
    this.restorationId,
    this.filterKey,
    this.activeId,
    this.avatarBuilder,
    this.avatarRetryGeneration = 0,
    this.loading = false,
    this.onSelect,
    this.onLongPress,
    this.onContextMenu,
    this.onLoadMore,
    this.emptyPlaceholder,
  });

  final List<ConversationRowData> items;

  /// Restores the list position within the host's window and account scope.
  final String? restorationId;

  /// Stable identity of the applied filter and scope. Counts are not filters.
  final String? filterKey;

  /// Id of the open conversation (highlighted).
  final String? activeId;

  /// Wraps each mounted row's canonical avatar with host-owned presentation.
  final Widget Function(FlareAvatar avatar)? avatarBuilder;

  /// Bumped by the host when connectivity recovers so failed row avatars retry.
  final int avatarRetryGeneration;

  /// Initial-load spinner (shown only when [items] is empty).
  final bool loading;

  final ValueChanged<ConversationRowData>? onSelect;
  final ValueChanged<ConversationRowData>? onLongPress;

  /// A row's secondary click at the pointer's global position
  /// ([FlareConversationRow.onContextMenu]).
  final void Function(ConversationRowData item, Offset position)? onContextMenu;

  /// Called once when the list is scrolled near the end (pagination).
  final VoidCallback? onLoadMore;

  /// Shown when there are no items and not loading.
  final Widget? emptyPlaceholder;

  @override
  Widget build(BuildContext context) => FlareContentTransition(
    changeKey: filterKey,
    retainChild: true,
    child: _body(context),
  );

  Widget _body(BuildContext context) {
    if (items.isEmpty) {
      if (loading) {
        return const Center(child: CircularProgressIndicator());
      }
      final empty = emptyPlaceholder ?? const _DefaultEmpty();
      // A list pane centres it; a phone list hangs it 12% of the screen down.
      if (FlareConversationRow.denseIn(context)) return Center(child: empty);
      return SingleChildScrollView(
        padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .12),
        child: Center(child: empty),
      );
    }

    return _ConversationRows(this);
  }
}

class _ConversationRows extends StatefulWidget {
  const _ConversationRows(this.list);
  final FlareConversationList list;

  @override
  State<_ConversationRows> createState() => _ConversationRowsState();
}

typedef _RowBounds = ({double top, double height});
typedef _RowAnchor = ({
  int index,
  double top,
  double estimate,
  bool outsideCache,
});

class _ConversationRowsState extends State<_ConversationRows>
    with SingleTickerProviderStateMixin {
  final _sliver = GlobalKey();
  final _pointers = <int>{};
  late final _progress = AnimationController(vsync: this, value: 1);
  late final _opacity = _progress.drive(
    Tween(begin: FlareOpacity.peer, end: 1.0),
  );
  late Map<String, int> _indices;

  @override
  void initState() {
    super.initState();
    _indices = _index(widget.list.items);
  }

  String? _entering, _badge;
  bool _enabled = false;
  _RenderRows? get _render =>
      _sliver.currentContext?.findRenderObject() as _RenderRows?;

  static Map<String, int> _index(List<ConversationRowData> items) => {
    for (var i = 0; i < items.length; i++) items[i].id: i,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled =
        !flareReduceMotion(context) && TickerMode.valuesOf(context).enabled;
    if (!_enabled) _finish();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _finish() {
    if (_progress.isAnimating) _progress.value = 1;
    _entering = _badge = null;
  }

  @override
  void didUpdateWidget(_ConversationRows oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.list.items;
    final items = widget.list.items;
    final old = _indices;
    if (!identical(items, previous)) _indices = _index(items);
    if (widget.list.filterKey != oldWidget.list.filterKey) {
      _finish();
      return;
    }
    if (identical(items, previous)) return;
    final render = _render;
    if (render == null || !render.hasSizeForRows) return;
    final position = Scrollable.of(_sliver.currentContext!).position;
    final resting = _pointers.isEmpty && !position.isScrollingNotifier.value;
    final visible = render.visible;
    if (!resting || position.pixels > 0) {
      _finish();
      render.remember(visible, previous, _indices);
      return;
    }
    if (!_enabled || position.pixels != 0 || visible.isEmpty) return;
    if (items.length == previous.length + 1) {
      _finish();
      final added = _singleInsertion(items, old);
      if (added == null || !visible.containsKey(added)) return;
      _entering = items[added].id;
      _fade();
    } else if (items.length == previous.length) {
      _updateAtTop(previous, items, old, visible, render);
    } else {
      _finish();
    }
  }

  int? _singleInsertion(List<ConversationRowData> items, Map<String, int> old) {
    int? added;
    for (var i = 0; i < items.length; i++) {
      final before = old[items[i].id];
      if (before == null && added == null) {
        added = i;
      } else if (before != i - (added == null ? 0 : 1)) {
        return null;
      }
    }
    return added;
  }

  void _updateAtTop(
    List<ConversationRowData> previous,
    List<ConversationRowData> items,
    Map<String, int> old,
    Map<int, _RowBounds> visible,
    _RenderRows render,
  ) {
    int? badge;
    final moves = <int, double>{};
    var pins = 0;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final from = old[item.id];
      if (from == null) return _finish();
      final prior = previous[from];
      if (prior.unreadCount != item.unreadCount) {
        if (badge != null || prior.hasUnread || !item.hasUnread)
          return _finish();
        badge = i;
      }
      if (item.pinned != prior.pinned) pins++;
      if (from == i) continue;
      final source = visible[from];
      final target = visible[i];
      if (source == null || target == null || source.height != target.height) {
        return _finish();
      }
      moves[i] = source.top - target.top;
    }
    if (moves.isNotEmpty) {
      _finish();
      if (pins != 1 || badge != null) return;
      render.moves = moves;
      _progress.value = 0;
      _progress.animateTo(
        1,
        duration: FlareMotion.normal,
        curve: FlareMotion.normalCurve,
      );
    } else if (badge != null && visible.containsKey(badge)) {
      _finish();
      _badge = items[badge].id;
      _fade();
    }
  }

  void _fade() {
    _progress.value = 0;
    _progress.animateTo(
      1,
      duration: FlareMotion.fast,
      curve: FlareMotion.fastCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.list;
    return Listener(
      onPointerDown: (event) {
        _pointers.add(event.pointer);
        _finish();
      },
      onPointerUp: (event) => _pointers.remove(event.pointer),
      onPointerCancel: (event) => _pointers.remove(event.pointer),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollStartNotification) _finish();
          if (list.onLoadMore != null &&
              notification.metrics.pixels >=
                  notification.metrics.maxScrollExtent - 240) {
            list.onLoadMore!();
          }
          return false;
        },
        child: ConversationRowMotion(
          row: _entering,
          badge: _badge,
          opacity: _opacity,
          child: CustomScrollView(
            restorationId: list.restorationId,
            semanticChildCount: list.items.length,
            slivers: [
              _RowsSliver(
                key: _sliver,
                pointers: _pointers,
                progress: _progress,
                paneHeight: ConversationListArea.heightOf(context),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = list.items[index];
                    return FlareConversationRow(
                      key: ValueKey(item.id),
                      item: item,
                      active: item.id == list.activeId,
                      avatarBuilder: list.avatarBuilder,
                      avatarRetryGeneration: list.avatarRetryGeneration,
                      onSelect: list.onSelect == null
                          ? null
                          : () => list.onSelect!(item),
                      onLongPress: list.onLongPress == null
                          ? null
                          : () => list.onLongPress!(item),
                      onContextMenu: list.onContextMenu == null
                          ? null
                          : (position) => list.onContextMenu!(item, position),
                    );
                  },
                  childCount: list.items.length,
                  findChildIndexCallback: (key) =>
                      key is ValueKey<String> ? _indices[key.value] : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowsSliver extends SliverList {
  const _RowsSliver({
    super.key,
    required this.paneHeight,
    required this.progress,
    required this.pointers,
    required super.delegate,
  });

  final double? paneHeight;
  final Animation<double> progress;
  final Set<int> pointers;

  @override
  _RenderRows createRenderObject(BuildContext context) => _RenderRows(
    childManager: context as SliverMultiBoxAdaptorElement,
    progress: progress,
    pointers: pointers,
  )..paneHeight = paneHeight;

  @override
  void updateRenderObject(BuildContext context, _RenderRows renderObject) {
    renderObject
      ..paneHeight = paneHeight
      ..markNeedsLayout();
  }
}

/// Sliver corrections happen before paint without cancelling a drag or
/// dispatching a scroll (which could otherwise trigger pagination).
class _RenderRows extends RenderSliverList {
  _RenderRows({
    required super.childManager,
    required this.progress,
    required this.pointers,
  });

  final Animation<double> progress;
  final Set<int> pointers;
  double? paneHeight, _headerHeight, _width;
  _RowAnchor? _anchor;
  Map<int, double> moves = const {};

  bool get hasSizeForRows => geometry != null && attached;

  Map<int, _RowBounds> get visible {
    final rows = <int, _RowBounds>{};
    final start = constraints.scrollOffset;
    for (var box = firstChild; box != null; box = childAfter(box)) {
      final top = childScrollOffset(box)!;
      if (top >= start + constraints.remainingPaintExtent) break;
      final height = paintExtentOf(box);
      if (top + height > start) rows[indexOf(box)] = (top: top, height: height);
    }
    return rows;
  }

  void remember(
    Map<int, _RowBounds> visible,
    List<ConversationRowData> previous,
    Map<String, int> indices,
  ) {
    _anchor = null;
    for (final entry in visible.entries) {
      final item = previous[entry.key];
      final index = indices[item.id];
      if (index == null) continue;
      _anchor = (
        index: index,
        top: entry.value.top,
        estimate: (index - entry.key) * entry.value.height,
        outsideCache:
            index < indexOf(firstChild!) || index > indexOf(lastChild!),
      );
      return;
    }
  }

  RenderBox? _boxAt(int index) {
    for (var box = firstChild; box != null; box = childAfter(box)) {
      if (indexOf(box) == index) return box;
    }
    return null;
  }

  // For a batch larger than the cache, start native dead reckoning at the
  // remapped live child. The estimate only seeds its absolute scroll extent.
  // Moving both the origin and scroll by that same amount keeps Y exact.
  double? _seed(_RowAnchor anchor) {
    final target = _boxAt(anchor.index);
    if (target == null) return null;
    for (var box = firstChild; box != target; box = childAfter(box)) {
      (box!.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = null;
    }
    final top = anchor.index == 0
        ? 0.0
        : (anchor.top + anchor.estimate).clamp(0.0, double.infinity);
    (target.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = top;
    return top - anchor.top;
  }

  @override
  void performLayout() {
    final viewport = constraints.viewportMainAxisExtent;
    final header = (paneHeight ?? viewport) - viewport;
    final sameWidth = _width == constraints.crossAxisExtent;
    final oldHeader = _headerHeight ?? header;
    _width = constraints.crossAxisExtent;
    final anchor = _anchor;
    final offset = constraints.scrollOffset;
    final preserve =
        sameWidth && (offset > 0 || pointers.isNotEmpty || anchor != null);
    final seeded = preserve && anchor != null && anchor.outsideCache
        ? _seed(anchor)
        : null;
    if (seeded == null) {
      super.performLayout();
      if (geometry!.scrollOffsetCorrection != null) return;
    }
    _anchor = null;
    _headerHeight = header;
    if (!preserve) return;
    final box = anchor == null ? null : _boxAt(anchor.index);
    final moved =
        seeded ??
        (anchor == null
            ? 0.0
            : box == null
            ? anchor.estimate
            : childScrollOffset(box)! - anchor.top);
    final adjustment = (header - oldHeader + moved).clamp(
      -offset,
      double.infinity,
    );
    if (adjustment.abs() > precisionErrorTolerance) {
      geometry = SliverGeometry(scrollOffsetCorrection: adjustment);
    } else if (seeded != null) {
      super.performLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    progress.addListener(_move);
  }

  @override
  void detach() {
    progress.removeListener(_move);
    super.detach();
  }

  void _move() {
    if (moves.isEmpty) return;
    if (progress.isCompleted) moves = const {};
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  // Painting, hit-testing and accessibility all use the same rendered position.
  @override
  double childMainAxisPosition(RenderBox child) =>
      super.childMainAxisPosition(child) +
      (moves[indexOf(child)] ?? 0) * (1 - progress.value);
}

/// The inbox as a **sliver**, for hosts that drive their own [CustomScrollView]
/// and want per-row subscriptions: each [rowBuilder] child may be an independent
/// listenable widget, so a single conversation update rebuilds only its row, not
/// the whole list. Standardises the empty / loading sliver treatment; the host
/// keeps ownership of the scroll view, pull-to-refresh and pagination.
///
/// Complements [FlareConversationList] (the self-contained variant):
/// reach for this when the surrounding screen is already a sliver scroll view or
/// when the host maps its own store into per-id row widgets for local refresh.
class FlareConversationSliverList extends StatelessWidget {
  const FlareConversationSliverList({
    super.key,
    required this.ids,
    required this.rowBuilder,
    this.loading = false,
    this.emptyPlaceholder,
    this.padding = const EdgeInsets.symmetric(
      horizontal: FlareSizes.spacingLg,
      vertical: FlareSizes.spacingSm,
    ),
  });

  /// Stable ids in display order; the host owns filtering / ordering / sectioning.
  final List<String> ids;

  /// Builds one row for [id]. Return a widget that subscribes to just that
  /// conversation to keep updates O(changed-row).
  final Widget Function(BuildContext context, String id) rowBuilder;

  /// Initial-load spinner (shown only when [ids] is empty).
  final bool loading;

  /// Shown (filling the viewport) when [ids] is empty and not loading. The host
  /// supplies its own layout/padding; falls back to a plain default.
  final Widget? emptyPlaceholder;

  /// Padding around the row list.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : (emptyPlaceholder ?? const Center(child: _DefaultEmpty())),
      );
    }
    return SliverPadding(
      padding: padding,
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => rowBuilder(context, ids[index]),
          childCount: ids.length,
        ),
      ),
    );
  }
}

class _DefaultEmpty extends StatelessWidget {
  const _DefaultEmpty();

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(FlareSizes.spacing2xl),
      child: Text(
        FlareStrings.of(context).noConversations,
        style: TextStyle(
          color: colors.textTertiary,
          fontSize: FlareSizes.fontSizeLg,
        ),
      ),
    );
  }
}
