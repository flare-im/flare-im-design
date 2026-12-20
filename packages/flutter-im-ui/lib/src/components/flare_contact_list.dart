import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliverList;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../models/directory_data.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_contact_item.dart';
import 'flare_empty_state.dart';
import 'flare_overlay.dart';
import 'flare_section_title.dart';

/// Directory — contacts grouped A-Z with group headers and a side index bar for
/// quick jump. Spec: Contacts/ContactList (`FlareContactList`).
///
/// Letters come from [flareContactLetter]: a contact's `indexKey` when the host
/// passes one, otherwise its name — a Latin letter by that letter, a Chinese
/// name by the pinyin initial of its first character (GB2312 level 1). The
/// rest goes under "#", listed last. Within a letter, names follow
/// [flareCompareContactNames] (Chinese names in pinyin order).
///
/// [selectable] makes every row a checkbox for pickers: [selectedIds] are
/// checked and a tap calls [onToggleSelect] (never [onSelect]).
/// [trailingBuilder] adds content at the end of each row, such as an action.
/// [empty] replaces the kit's own empty state, for a directory that is empty for
/// a reason only the host knows (a filter, a permission, an invitation to add someone).
/// [activeId] is the contact a neighbouring pane is showing; its row is marked
/// current so a two-pane layout shows which row the detail belongs to.
///
/// The index bar gives every letter a target at least
/// [FlareSizes.touchTargetMin] square that grows with the text scale and reads
/// 跳到 {letter}. When the letters do not fit at that size, a target stands for
/// a run of letters (the rest of the run are its accessibility actions) and a
/// vertical drag over the bar reaches every letter.
class FlareContactList extends StatefulWidget {
  const FlareContactList({
    super.key,
    required this.items,
    this.restorationId,
    this.indexed = true,
    this.loading = false,
    this.onSelect,
    this.selectable = false,
    this.selectedIds = const {},
    this.onToggleSelect,
    this.trailingBuilder,
    this.empty,
    this.activeId,
    this.groupMatches = const [],
    this.onSelectGroup,
    this.groupTrailingBuilder,
  });

  final List<FlareContact> items;

  /// Restores the directory position independently of search results.
  final String? restorationId;
  final bool indexed;
  final bool loading;
  final ValueChanged<FlareContact>? onSelect;
  final bool selectable;
  final Set<String> selectedIds;
  final ValueChanged<FlareContact>? onToggleSelect;
  final Widget Function(BuildContext context, FlareContact contact)?
  trailingBuilder;
  final Widget? empty;
  final String? activeId;

  /// Joined groups matching the host's search, listed after the contacts
  /// under 群聊 (C1). The list is empty only when both are.
  final List<FlareGroupSummary> groupMatches;
  final ValueChanged<FlareGroupSummary>? onSelectGroup;

  /// Independent action at the end of each matching group, e.g. group info.
  final Widget Function(BuildContext context, FlareGroupSummary group)?
  groupTrailingBuilder;

  @override
  State<FlareContactList> createState() => _FlareContactListState();
}

class _FlareContactListState extends State<FlareContactList> {
  final Map<String, GlobalKey> _keys = {};

  final _lists = <String, GlobalKey>{};
  final _scroll = ScrollController();
  late var _sections = _groups;
  int _revision = 0;
  VoidCallback? _finishJump;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final finish = _finishJump;
    if (flareReduceMotion(context) && finish != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _finishJump == finish) finish();
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // Keep the first visible contact in place when another page, a rename or
  // a removal changes the order above it. Only visit laid-out rows.
  @override
  void didUpdateWidget(FlareContactList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.items, widget.items)) return;
    final previous = _sections;
    _sections = _groups;
    final revision = ++_revision;
    if (!_scroll.hasClients ||
        _scroll.offset <= 0 ||
        oldWidget.restorationId != widget.restorationId)
      return;
    final anchor = _visibleContact(previous);
    if (anchor == null) return;
    final offset = _scroll.offset;
    var index = 0;
    for (final (section, group) in _sections.indexed) {
      final row = group.value.indexWhere((item) => item.id == anchor.id);
      if (row >= 0) {
        final delta =
            (index + row - anchor.index) * anchor.height +
            (section - anchor.section) * FlareSectionTitle.minHeight;
        if (delta == 0) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              revision != _revision ||
              !_scroll.hasClients ||
              _scroll.position.isScrollingNotifier.value)
            return;
          _scroll.jumpTo(
            (offset + delta).clamp(0.0, _scroll.position.maxScrollExtent),
          );
        });
        return;
      }
      index += group.value.length;
    }
  }

  ({String id, int index, int section, double height})? _visibleContact(
    List<MapEntry<String, List<FlareContact>>> groups,
  ) {
    var index = 0;
    final viewport = context.findRenderObject();
    for (final (section, group) in groups.indexed) {
      final list = _lists[group.key]?.currentContext?.findRenderObject();
      if (list is RenderSliverList && list.geometry?.visible == true) {
        var child = list.firstChild;
        while (child != null && child.hasSize) {
          final y = child.localToGlobal(Offset.zero, ancestor: viewport).dy;
          if (y + child.size.height > FlareSectionTitle.minHeight) {
            final row = list.indexOf(child);
            if (row >= group.value.length) return null;
            return (
              id: group.value[row].id,
              index: index + row,
              section: section,
              height: child.size.height,
            );
          }
          child = list.childAfter(child);
        }
      }
      index += group.value.length;
    }
    return null;
  }

  List<MapEntry<String, List<FlareContact>>> get _groups {
    final map = <String, List<FlareContact>>{};
    for (final c in widget.items) {
      map.putIfAbsent(flareContactLetter(c), () => []).add(c);
    }
    // A to Z, then "#"; inside a letter, by name.
    final entries = map.entries.toList()
      ..sort((a, b) => flareCompareContactLetters(a.key, b.key));
    return [
      for (final entry in entries) MapEntry(entry.key, _byName(entry.value)),
    ];
  }

  /// [contacts] ordered by name; the same names keep the host's order, so
  /// rows do not swap places between builds.
  static List<FlareContact> _byName(List<FlareContact> contacts) {
    final indexed = [
      for (var i = 0; i < contacts.length; i++) (i, contacts[i]),
    ];
    indexed.sort((a, b) {
      final order = flareCompareContactNames(a.$2.name, b.$2.name);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
    return [for (final (_, contact) in indexed) contact];
  }

  void _jump(String letter, {bool dragging = false}) {
    final header = _keys[letter]?.currentContext?.findRenderObject();
    if (header == null || !_scroll.hasClients) return;
    ++_revision;
    // ensureVisible skips an already aligned target, even mid-flight.
    if (_finishJump != null) {
      _finishJump = null;
      _scroll.jumpTo(_scroll.offset);
    }
    if (dragging || flareReduceMotion(context)) {
      _scroll.position.ensureVisible(header);
      return;
    }
    void finish() => _jump(letter, dragging: true);
    _finishJump = finish;
    _scroll.position
        .ensureVisible(
          header,
          duration: FlareMotion.normal,
          curve: FlareMotion.normalCurve,
        )
        .whenComplete(() {
          if (_finishJump == finish) _finishJump = null;
        });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    if (widget.items.isEmpty && widget.groupMatches.isEmpty) {
      if (widget.loading)
        return const Center(child: CircularProgressIndicator());
      // Scrollable even with nothing in it, so a pull to refresh above still reaches the host:
      // an empty directory is exactly when someone pulls.
      return LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child:
                  widget.empty ??
                  Center(
                    child: FlareEmptyState(
                      title: FlareStrings.of(context).noContacts,
                    ),
                  ),
            ),
          ],
        ),
      );
    }
    final groups = _sections;

    return Stack(
      children: [
        // Letter headers stay pinned while their group scrolls under them —
        // same as iOS (pinnedViews) / Android (stickyHeader).
        CustomScrollView(
          controller: _scroll,
          restorationId: widget.restorationId,
          slivers: [
            for (final g in groups)
              SliverMainAxisGroup(
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _LetterHeaderDelegate(
                      child: ColoredBox(
                        key: _keys.putIfAbsent(g.key, () => GlobalKey()),
                        color: colors.bgPrimary,
                        child: FlareSectionTitle(g.key),
                      ),
                    ),
                  ),
                  SliverList.builder(
                    key: _lists.putIfAbsent(g.key, () => GlobalKey()),
                    itemCount: g.value.length,
                    itemBuilder: (context, index) {
                      final c = g.value[index];
                      return FlareContactItem(
                        key: ValueKey(c.id),
                        item: c,
                        onSelect: widget.onSelect == null
                            ? null
                            : () => widget.onSelect!(c),
                        selectable: widget.selectable,
                        selected: widget.selectedIds.contains(c.id),
                        onToggleSelect: widget.onToggleSelect == null
                            ? null
                            : () => widget.onToggleSelect!(c),
                        trailing: widget.trailingBuilder?.call(context, c),
                        current: widget.activeId == c.id,
                      );
                    },
                  ),
                ],
              ),
            if (widget.groupMatches.isNotEmpty)
              SliverList.builder(
                itemCount: widget.groupMatches.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0)
                    return FlareSectionTitle(
                      FlareAppStrings.of(context).searchGroups,
                    );
                  final g = widget.groupMatches[index - 1];
                  return FlareContactItem(
                    key: ValueKey(g.id),
                    item: FlareContact(
                      id: g.id,
                      name: g.name,
                      avatarUrl: g.avatarUrl,
                      avatarLocalPath: g.avatarLocalPath,
                    ),
                    group: true,
                    trailing: widget.groupTrailingBuilder?.call(context, g),
                    onSelect: widget.onSelectGroup == null
                        ? null
                        : () => widget.onSelectGroup!(g),
                  );
                },
              ),
          ],
        ),
        if (widget.indexed && groups.length > 1)
          Align(
            alignment: Alignment.centerRight,
            child: _ContactIndexBar(
              letters: [for (final g in groups) g.key],
              onJump: _jump,
            ),
          ),
      ],
    );
  }
}

/// The side index: [letters] spread over as many targets as fit, each at least
/// the touch target minimum (and as tall as the scaled letter), each a run of
/// letters labelled by its first, middle or last one.
class _ContactIndexBar extends StatefulWidget {
  const _ContactIndexBar({required this.letters, required this.onJump});

  final List<String> letters;
  final void Function(String letter, {bool dragging}) onJump;

  @override
  State<_ContactIndexBar> createState() => _ContactIndexBarState();
}

class _ContactIndexBarState extends State<_ContactIndexBar> {
  /// The letter the current drag is on, so a drag jumps once per letter.
  String? _dragged;

  static List<({List<String> run, String label})> _slots(
    List<String> letters,
    int count,
  ) => [
    for (var i = 0; i < count; i++)
      () {
        final run = letters.sublist(
          i * letters.length ~/ count,
          (i + 1) * letters.length ~/ count,
        );
        final label = i == 0
            ? run.first
            : i == count - 1
            ? run.last
            : run[(run.length - 1) ~/ 2];
        return (run: run, label: label);
      }(),
  ];

  void _dragTo(
    double y,
    List<({List<String> run, String label})> slots,
    double side,
  ) {
    final index = (y / side).floor().clamp(0, slots.length - 1);
    final run = slots[index].run;
    final letter =
        run[((y - index * side) * run.length / side).floor().clamp(
          0,
          run.length - 1,
        )];
    if (letter == _dragged) return;
    _dragged = letter;
    widget.onJump(letter, dragging: true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareAppStrings.of(context);
    final side = math.max(
      FlareSizes.touchTargetMin,
      MediaQuery.textScalerOf(context).scale(FlareSizes.fontSize2xs) *
          FlareSizes.lineHeightNormal,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = math.min(
          widget.letters.length,
          (constraints.maxHeight / side).floor(),
        );
        if (count <= 0) return const SizedBox.shrink();
        final slots = _slots(widget.letters, count);
        return GestureDetector(
          onVerticalDragStart: (d) {
            _dragged = null;
            _dragTo(d.localPosition.dy, slots, side);
          },
          onVerticalDragUpdate: (d) => _dragTo(d.localPosition.dy, slots, side),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final slot in slots)
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: strings.contactsIndexLetter(letter: slot.label),
                  onTap: () => widget.onJump(slot.label),
                  customSemanticsActions: {
                    for (final other in slot.run)
                      if (other != slot.label)
                        CustomSemanticsAction(
                          label: strings.contactsIndexLetter(letter: other),
                        ): () =>
                            widget.onJump(other),
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onJump(slot.label),
                    child: SizedBox.square(
                      dimension: side,
                      child: Center(
                        child: Text(
                          slot.label,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: FlareSizes.fontSize2xs,
                            fontWeight: FontWeight.w500,
                            height: FlareSizes.lineHeightNormal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Fixed-height pinned letter header ([FlareSectionTitle.minHeight]).
class _LetterHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _LetterHeaderDelegate({required this.child});

  final Widget child;

  static const double _height = FlareSectionTitle.minHeight;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox(height: _height, child: child);

  @override
  bool shouldRebuild(_LetterHeaderDelegate oldDelegate) =>
      oldDelegate.child != child;
}
