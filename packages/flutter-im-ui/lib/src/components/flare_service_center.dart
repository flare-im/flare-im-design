import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/me_menu.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
import 'flare_content_transition.dart';
import 'flare_empty_state.dart';
import 'flare_filter_tabs.dart';
import 'flare_icon.dart';
import 'flare_quick_tiles.dart';
import 'flare_search_bar.dart';
import 'flare_section_title.dart';
import 'flare_settings_list.dart';

/// Search, shortcuts and the visible directory. The host supplies the
/// surrounding scroll view and page header, including the 管理 action.
class FlareServiceCenter extends StatefulWidget {
  const FlareServiceCenter({
    super.key,
    required this.services,
    required this.onOpen,
    this.onPermissions,
    this.recentIds = const [],
    this.onClearRecent,
    this.recentError,
    this.onRetryRecent,
  });

  final FlareMeServices services;
  final ValueChanged<FlareSettingsItem> onOpen;
  final VoidCallback? onPermissions;

  /// IDs in most-recent order. Only current, visible catalog entries open.
  final List<String> recentIds;
  final VoidCallback? onClearRecent;
  final String? recentError;
  final VoidCallback? onRetryRecent;

  @override
  State<FlareServiceCenter> createState() => _FlareServiceCenterState();
}

class _FlareServiceCenterState extends State<FlareServiceCenter> {
  static const _batch = 20;
  int _limit = _batch;
  String _query = '';
  String _category = '';

  void _select(String category) => setState(() {
    if (category != _category) _limit = _batch;
    _category = category;
  });

  @override
  Widget build(BuildContext context) {
    final copy = FlareAppStrings.of(context);
    final services = widget.services;
    final groups = <FlareServiceGroup, List<FlareSettingsItem>>{};
    for (final item in services.catalog) {
      if (_query.isNotEmpty && !item.label.toLowerCase().contains(_query))
        continue;
      // Search is flat and keeps the catalog's original order.
      final group = _query.isEmpty
          ? services.groupFor(item)
          : FlareServiceGroup.other;
      (groups[group] ??= []).add(item);
    }
    final selected =
        groups.length > 1 && groups.keys.any((g) => g.name == _category)
        ? _category
        : '';
    final visible = {for (final item in services.catalog) item.key: item};
    final recent = [for (final id in widget.recentIds.toSet()) ?visible[id]];
    final sections = <FlareSettingsSection>[];
    var remaining = _limit;
    for (final group in groups.entries) {
      if (selected.isNotEmpty && selected != group.key.name) continue;
      if (remaining > 0) {
        sections.add(
          FlareSettingsSection(
            title: _query.isEmpty ? group.key.label(copy) : null,
            items: group.value.take(remaining).toList(),
            separated: false,
          ),
        );
      }
      remaining -= group.value.length;
      if (remaining < 0) break;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            flarePageInset,
            FlareSizes.spacingMd,
            flarePageInset,
            FlareSizes.spacingSm,
          ),
          child: FlareSearchBar(
            placeholder: copy.meSearchServices,
            onChanged: (value) => setState(() {
              final query = value.trim().toLowerCase();
              if (query != _query) _limit = _batch;
              _query = query;
            }),
          ),
        ),
        if (_query.isEmpty) ...[
          if (selected.isEmpty && services.items.isNotEmpty) ...[
            FlareSectionTitle(copy.meFrequentServices),
            FlareQuickTiles(items: services.items, onSelect: widget.onOpen),
          ],
          if (selected.isEmpty && recent.isNotEmpty) ...[
            FlareSectionTitle(
              copy.meRecentServices,
              trailing: FlareButton(
                variant: FlareButtonVariant.text,
                maintainTouchTarget: true,
                label: FlareStrings.of(context).clear,
                onPressed: widget.onClearRecent,
              ),
            ),
            FlareSettingsList(
              shrinkWrap: true,
              onSelect: widget.onOpen,
              sections: [FlareSettingsSection(items: recent, separated: false)],
            ),
          ],
          if (selected.isEmpty && widget.recentError != null)
            FlareSectionTitle(
              widget.recentError!,
              trailing: FlareButton(
                variant: FlareButtonVariant.text,
                maintainTouchTarget: true,
                label: FlareStrings.of(context).retry,
                onPressed: widget.onRetryRecent,
              ),
            ),
          if (groups.length > 1) _tabs(copy, groups.keys, selected),
        ],
        _directory(copy, sections),
        if (remaining < 0)
          FlareButton(
            label: FlareStrings.of(context).loadMore,
            variant: FlareButtonVariant.text,
            maintainTouchTarget: true,
            onPressed: () => setState(() => _limit += _batch),
          ),
        if (widget.onPermissions case final open?) ...[
          const FlareSectionBand(),
          FlareSettingsRow(
            item: FlareSettingsItem(
              key: 'pluginConsents',
              label: copy.settingsServicePermissions,
              icon: 'key',
              detail: copy.settingsServicePermissionsScope,
              tile: true,
            ),
            onSelect: (_) => open(),
          ),
        ],
      ],
    );
  }

  Widget _directory(
    FlareAppStrings copy,
    List<FlareSettingsSection> sections,
  ) => FlareContentTransition(
    changeKey: _category,
    motion: FlareContentMotion.peer,
    child: sections.isEmpty
        ? FlareEmptyState(
            icon: 'search',
            title: _query.isEmpty
                ? copy.meServicesEmpty
                : copy.meServicesNoMatch,
            description: copy.meServicesNoMatchHint,
          )
        : FlareSettingsList(
            shrinkWrap: true,
            subtitles: widget.services.summaries,
            onSelect: widget.onOpen,
            sections: sections,
          ),
  );

  Widget _tabs(
    FlareAppStrings copy,
    Iterable<FlareServiceGroup> groups,
    String selected,
  ) {
    final options = [
      FlareFilterTabOption(value: '', label: copy.meServiceAll),
      for (final group in groups)
        FlareFilterTabOption(value: group.name, label: group.label(copy)),
    ];
    const shown = 4;
    final overflow = options
        .skip(shown)
        .where((o) => o.value == selected)
        .firstOrNull;
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: FlareFilterTabs(
            padding: const EdgeInsets.symmetric(horizontal: flarePageInset),
            options: options.take(shown).toList(),
            selected: selected,
            onSelect: _select,
          ),
        ),
        if (options.length > shown)
          Flexible(
            child: FlareButton(
              variant: FlareButtonVariant.text,
              appearance: FlareButtonAppearance.text,
              maintainTouchTarget: true,
              onPressed: () => _showCategories(copy, options, selected),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      overflow?.label ?? FlareStrings.of(context).more,
                      semanticsLabel: copy.meServiceAllCategories,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const FlareIcon('chevron-down', size: FlareSizes.iconSizeXs),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showCategories(
    FlareAppStrings copy,
    List<FlareFilterTabOption> options,
    String selected,
  ) async {
    final category = await FlareBottomSheet.show<String>(
      context,
      title: copy.meServiceCategories,
      builder: (context) => FlareSettingsList(
        sections: [
          FlareSettingsSection(
            items: [
              for (final option in options)
                FlareSettingsItem(
                  key: option.value,
                  label: option.label,
                  kind: FlareSettingKind.select,
                  value: option.value == selected,
                  current: option.value == selected,
                ),
            ],
          ),
        ],
        onSelect: (item) => Navigator.of(context).pop(item.key),
      ),
    );
    if (mounted && category != null) _select(category);
  }
}
