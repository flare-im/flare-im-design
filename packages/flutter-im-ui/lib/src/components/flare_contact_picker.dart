import 'package:flutter/material.dart';

import '../models/contact_picker.dart';
import '../models/directory_data.dart'
    show FlareControlSize, FlareForwardTarget;
import '../models/message_content.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_avatar.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_card_share_confirmation.dart';
import 'flare_empty_state.dart';
import 'flare_filter_tabs.dart';
import 'flare_icon.dart';
import 'flare_search_bar.dart';

/// Choose the person a contact card names: tabs for the groups the host
/// passes (friends, group members — one group shows no tabs), a search over
/// names and subtitles, and a lazily built list, so a long address book only
/// builds the rows on screen. Single mode previews a card when [shareTarget]
/// is set and otherwise answers on tap. [multiple] mode
/// toggles rows and answers from the confirm key. The signed-in user stays
/// selectable and reads "(me)". Present it with
/// `FlareBottomSheet.show(fill: true, ...)`: it brings its own header
/// ([FlareSheetOwnHeader]), so the sheet draws no second title.
///
/// While [sending], the tapped row or confirmation button shows progress.
/// A failed share stays on the review step for retry or reselection. Pass
/// a changing `sending` through `FlareBottomSheet.show(listenable:)`.
/// Spec: Composer/ContactPicker.
class FlareContactPicker extends StatefulWidget implements FlareSheetOwnHeader {
  const FlareContactPicker({
    super.key,
    required this.groups,
    this.searchable = true,
    this.multiple = false,
    this.maxSelected,
    this.title,
    this.shareTarget,
    this.shareBlockedReason,
    this.sending = false,
    this.loading = false,
    this.error,
    this.onSearch,
    this.onRetry,
    this.onSelect,
    this.onCancel,
    this.emptyTitle,
    this.emptyDescription,
  }) : assert(!multiple || shareTarget == null);

  final List<FlareContactPickerGroup> groups;

  /// What the empty list says while nothing is searched (a picker of friends
  /// for a new chat: "no friends yet", and where to add some); the kit's
  /// "no contacts" when null. A search with no match keeps the kit's words.
  final String? emptyTitle;
  final String? emptyDescription;
  final bool searchable;
  final bool multiple;
  final int? maxSelected;

  /// Header title; the kit's "Choose a contact" when null.
  final String? title;

  /// Review a personal card for this chat before reporting [onSelect].
  /// Reselecting keeps the current group and query.
  final FlareForwardTarget? shareTarget;
  final String? shareBlockedReason;

  /// Blocks changes to the selection while the host is sending.
  final bool sending;

  /// Host-owned server search. Results are already filtered when onSearch is set.
  final bool loading;
  final String? error;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onRetry;

  /// The chosen people, after confirmation when sharing or in [multiple] mode.
  final ValueChanged<List<FlareContactPickerEntry>>? onSelect;
  final VoidCallback? onCancel;

  @override
  State<FlareContactPicker> createState() => _FlareContactPickerState();
}

class _FlareContactPickerState extends State<FlareContactPicker> {
  final TextEditingController _query = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late String _groupId = widget.groups.isEmpty ? '' : widget.groups.first.id;
  final List<String> _chosen = <String>[];
  final _selectedEntries = <String, FlareContactPickerEntry>{};

  /// The row a single-mode tap answered with: it spins while the host sends,
  /// and is forgotten once the send settles.
  String? _pending;
  FlareContactPickerEntry? _preview;

  @override
  void didUpdateWidget(FlareContactPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.groups.any((group) => group.id == _groupId)) {
      _groupId = widget.groups.isEmpty ? '' : widget.groups.first.id;
    }
    if (_chosen.isNotEmpty && widget.onSearch == null) {
      final current = {
        for (final group in widget.groups)
          for (final entry in group.entries) entry.userId,
      };
      _chosen.removeWhere((id) => !current.contains(id));
    }
    if (widget.maxSelected != null && _chosen.length > widget.maxSelected!) {
      _chosen.removeRange(
        widget.maxSelected!.clamp(0, _chosen.length),
        _chosen.length,
      );
    }
    if (oldWidget.sending && !widget.sending) _pending = null;
    if (_preview != null &&
        !widget.sending &&
        (oldWidget.shareTarget?.id != widget.shareTarget?.id ||
            !(_group?.entries.contains(_preview) ?? false))) {
      _preview = null;
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _label(FlareContactPickerGroup group, FlareStrings strings) =>
      group.label ??
      switch (group.id) {
        flareContactPickerFriends => strings.contactPickerFriends,
        flareContactPickerGroupMembers => strings.contactPickerGroupMembers,
        _ => group.id,
      };

  FlareContactPickerGroup? get _group {
    for (final group in widget.groups) {
      if (group.id == _groupId) return group;
    }
    return widget.groups.isEmpty ? null : widget.groups.first;
  }

  List<FlareContactPickerEntry> get _filtered {
    final entries = _group?.entries ?? const <FlareContactPickerEntry>[];
    final query = _query.text;
    if (widget.onSearch != null || !widget.searchable || query.trim().isEmpty)
      return entries;
    return entries
        .where((entry) => entry.matches(query))
        .toList(growable: false);
  }

  void _resetScroll() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  bool _atLimit(FlareContactPickerEntry entry) =>
      widget.multiple &&
      widget.maxSelected != null &&
      _chosen.length >= widget.maxSelected! &&
      !_chosen.contains(entry.userId);
  void _tap(FlareContactPickerEntry entry) {
    if (widget.sending ||
        widget.loading ||
        (widget.error?.isNotEmpty ?? false) ||
        _atLimit(entry))
      return;
    if (!widget.multiple) {
      if (widget.shareTarget != null) {
        setState(() => _preview = entry);
        return;
      }
      setState(() => _pending = entry.userId);
      widget.onSelect?.call([entry]);
      return;
    }
    setState(() {
      if (!_chosen.remove(entry.userId)) {
        _chosen.add(entry.userId);
        _selectedEntries[entry.userId] = entry;
      } else {
        _selectedEntries.remove(entry.userId);
      }
    });
  }

  void _confirm() {
    if (widget.sending || widget.loading || (widget.error?.isNotEmpty ?? false))
      return;
    final current = {
      for (final group in widget.groups)
        for (final entry in group.entries) entry.userId: entry,
    };
    final picked = <FlareContactPickerEntry>[
      for (final id in _chosen)
        if ((current[id] ??
                (widget.onSearch == null ? null : _selectedEntries[id]))
            case final entry?)
          entry,
    ];
    if (picked.isNotEmpty) widget.onSelect?.call(picked);
  }

  @override
  Widget build(BuildContext context) {
    if ((_preview, widget.shareTarget) case (final entry?, final target?)) {
      return FlareCardShareConfirmation(
        items: [
          FlareCardContent(
            title: entry.name,
            userId: entry.userId,
            imageUrl: entry.avatarUrl,
          ),
        ],
        recipients: [target],
        busy: widget.sending,
        blockedReason: widget.shareBlockedReason,
        onSend:
            widget.loading ||
                (widget.error?.isNotEmpty ?? false) ||
                widget.onSelect == null
            ? null
            : () => widget.onSelect!([entry]),
        onReselect: () => setState(() => _preview = null),
        onCancel: widget.onCancel,
      );
    }
    return _picker(context);
  }

  Widget _header(FlareStrings strings, FlareColors colors, String title) {
    return SizedBox(
      height: FlareSizes.controlHeightLg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FlareSizes.spacingMd),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: widget.onCancel,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.textSecondary,
                    minimumSize: const Size(
                      FlareSizes.touchTargetMin,
                      FlareSizes.touchTargetMin,
                    ),
                    textStyle: const TextStyle(fontSize: FlareSizes.fontSizeXl),
                  ),
                  child: Text(strings.cancel),
                ),
              ),
            ),
            Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  fontSize: FlareSizes.fontSize2xl,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: widget.multiple
                    ? FlareButton(
                        key: const ValueKey('flare-contact-picker-confirm'),
                        size: FlareControlSize.sm,
                        label: _chosen.isEmpty
                            ? strings.confirm
                            : '${strings.confirm} (${_chosen.length}${widget.maxSelected == null ? '' : '/${widget.maxSelected}'})',
                        disabled:
                            _chosen.isEmpty ||
                            widget.loading ||
                            (widget.error?.isNotEmpty ?? false),
                        loading: widget.sending,
                        onPressed: _chosen.isEmpty ? null : _confirm,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picker(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final title = widget.title ?? strings.contactPickerTitle;
    final entries = _filtered;
    final group = _group;
    return Semantics(
      container: true,
      label: title,
      child: ColoredBox(
        color: colors.bgPrimary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(strings, colors, title),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingMd,
                  vertical: FlareSizes.spacingXs,
                ),
                child: FlareSearchBar(
                  controller: _query,
                  placeholder: strings.contactPickerSearch,
                  onChanged: (query) {
                    setState(() {});
                    widget.onSearch?.call(query);
                    _resetScroll();
                  },
                ),
              ),
            if (widget.groups.length > 1)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingMd,
                ),
                child: FlareFilterTabs(
                  appearance: FlareFilterTabsAppearance.quiet,
                  options: [
                    for (final group in widget.groups)
                      FlareFilterTabOption(
                        value: group.id,
                        label: _label(group, strings),
                      ),
                  ],
                  selected: group?.id ?? '',
                  onSelect: (id) {
                    setState(() => _groupId = id);
                    _resetScroll();
                  },
                ),
              ),
            Expanded(
              child: Semantics(
                container: true,
                label: group == null ? null : _label(group, strings),
                child: widget.loading
                    ? FlareEmptyState(title: strings.loading, loading: true)
                    : (widget.error?.isNotEmpty ?? false)
                    ? FlareEmptyState(
                        title: widget.error!,
                        tone: FlareEmptyStateTone.error,
                        actionText: widget.onRetry == null
                            ? null
                            : strings.retry,
                        onAction: widget.onRetry,
                      )
                    : entries.isEmpty
                    ? FlareEmptyState(
                        title: _query.text.trim().isEmpty
                            ? widget.emptyTitle ?? strings.contactPickerEmpty
                            : strings.contactPickerEmpty,
                        description: _query.text.trim().isEmpty
                            ? widget.emptyDescription
                            : null,
                        icon: _query.text.trim().isEmpty ? 'people' : 'search',
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: EdgeInsets.zero,
                        itemCount: entries.length,
                        itemExtent: _ContactRow.height,
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          return _ContactRow(
                            entry: entry,
                            multiple: widget.multiple,
                            chosen: _chosen.contains(entry.userId),
                            pending:
                                widget.sending &&
                                !widget.multiple &&
                                _pending == entry.userId,
                            selfSuffix: strings.contactPickerSelfSuffix,
                            onTap: widget.sending || _atLimit(entry)
                                ? null
                                : () => _tap(entry),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.entry,
    required this.multiple,
    required this.chosen,
    required this.pending,
    required this.selfSuffix,
    required this.onTap,
  });

  static const double height = 60;

  final FlareContactPickerEntry entry;
  final bool multiple;
  final bool chosen;

  /// The host is sending this row's card: highlighted, with a spinner.
  final bool pending;
  final String selfSuffix;

  /// Null while the host sends: the row takes no tap.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final subtitle = entry.subtitle?.trim() ?? '';
    return Semantics(
      key: ValueKey('flare-contact-picker-${entry.userId}'),
      button: !multiple,
      checked: multiple ? chosen : null,
      selected: pending ? true : null,
      enabled: onTap != null,
      child: Material(
        color: (multiple && chosen) || pending
            ? colors.bgSelected
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingLg,
            ),
            child: Row(
              children: [
                if (multiple) ...[
                  _Check(on: chosen),
                  const SizedBox(width: FlareSizes.spacingMd),
                ],
                FlareAvatar(
                  userId: entry.userId,
                  displayName: entry.name,
                  avatarUrl: entry.avatarUrl,
                  localPath: entry.avatarLocalPath,
                  size: FlareSizes.controlHeightMd,
                ),
                const SizedBox(width: FlareSizes.spacingMd),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: entry.name,
                          children: [
                            if (entry.isSelf)
                              TextSpan(
                                text: selfSuffix,
                                style: TextStyle(color: colors.textTertiary),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeXl,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSizeSm,
                            color: colors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (pending) ...[
                  const SizedBox(width: FlareSizes.spacingSm),
                  SizedBox(
                    key: const ValueKey('flare-contact-picker-sending'),
                    width: FlareSizes.iconSizeSm,
                    height: FlareSizes.iconSizeSm,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.primaryText,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Container(
      width: FlareSizes.iconSizeMd,
      height: FlareSizes.iconSizeMd,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? colors.primary : Colors.transparent,
        border: Border.all(
          color: on ? colors.primary : colors.borderHover,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: on ? FlareIcon('check', size: 12, color: colors.bgPrimary) : null,
    );
  }
}
