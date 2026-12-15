import 'package:flutter/material.dart';

import '../models/conversation_row_data.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_conversation_row.dart';

/// The inbox — a virtualised list of [FlareConversationRow]s.
/// Spec: Conversation/ConversationList (`FlareConversationList`).
///
/// Uses [ListView.builder] so rendering is O(visible), never a full re-layout
/// on update (spec requirement). Behaviour/data come from the host, which feeds
/// [items] from `client.views.openConversationList()`.
class FlareConversationList extends StatelessWidget {
  const FlareConversationList({
    super.key,
    required this.items,
    this.restorationId,
    this.activeId,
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

  /// Id of the open conversation (highlighted).
  final String? activeId;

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
  Widget build(BuildContext context) {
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

    // Host order is the order: the core already lists pinned conversations first.
    final ordered = items;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (onLoadMore != null &&
            notification.metrics.pixels >=
                notification.metrics.maxScrollExtent - 240) {
          onLoadMore!();
        }
        return false;
      },
      child: ListView.builder(
        restorationId: restorationId,
        // Rows run edge to edge at every width (prototype `.session`).
        padding: EdgeInsets.zero,
        findChildIndexCallback: (key) {
          final index = ordered.indexWhere((item) => ValueKey(item.id) == key);
          return index < 0 ? null : index;
        },
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = ordered[index];
          return FlareConversationRow(
            key: ValueKey(item.id),
            item: item,
            active: item.id == activeId,
            onSelect: onSelect == null ? null : () => onSelect!(item),
            onLongPress: onLongPress == null ? null : () => onLongPress!(item),
            onContextMenu: onContextMenu == null
                ? null
                : (position) => onContextMenu!(item, position),
          );
        },
      ),
    );
  }
}

/// The inbox as a **sliver**, for hosts that drive their own [CustomScrollView]
/// and want per-row subscriptions: each [rowBuilder] child may be an independent
/// listenable widget, so a single conversation update rebuilds only its row, not
/// the whole list. Standardises the empty / loading sliver treatment; the host
/// keeps ownership of the scroll view, pull-to-refresh and pagination.
///
/// Complements [FlareConversationList] (the self-contained `ListView` variant):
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
