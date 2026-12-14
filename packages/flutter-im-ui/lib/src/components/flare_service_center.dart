import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../models/me_menu.dart';
import '../tokens/flare_app_strings.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_bottom_sheet.dart';
import 'flare_button.dart';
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
  });

  final FlareMeServices services;
  final ValueChanged<FlareSettingsItem> onOpen;
  final VoidCallback? onPermissions;

  @override
  State<FlareServiceCenter> createState() => _FlareServiceCenterState();
}

class _FlareServiceCenterState extends State<FlareServiceCenter> {
  String _query = '';
  String _category = '';

  @override
  Widget build(BuildContext context) {
    final copy = FlareAppStrings.of(context);
    final services = widget.services;
    final groups = <FlareServiceGroup, List<FlareSettingsItem>>{};
    for (final item in services.catalog) {
      (groups[services.groupFor(item)] ??= []).add(item);
    }
    final selected =
        groups.length > 1 && groups.keys.any((g) => g.name == _category)
        ? _category
        : '';
    final matches = [
      if (_query.isNotEmpty)
        for (final item in services.catalog)
          if (item.label.toLowerCase().contains(_query)) item,
    ];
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
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
        ),
        if (_query.isEmpty) ...[
          if (selected.isEmpty && services.items.isNotEmpty) ...[
            FlareSectionTitle(copy.meFrequentServices),
            FlareQuickTiles(items: services.items, onSelect: widget.onOpen),
          ],
          if (groups.length > 1) _tabs(copy, groups.keys, selected),
        ],
        if (groups.isEmpty || (_query.isNotEmpty && matches.isEmpty))
          FlareEmptyState(
            icon: 'search',
            title: _query.isEmpty
                ? copy.meServicesEmpty
                : copy.meServicesNoMatch,
            description: copy.meServicesNoMatchHint,
          )
        else
          FlareSettingsList(
            shrinkWrap: true,
            onSelect: widget.onOpen,
            sections: [
              if (_query.isNotEmpty)
                FlareSettingsSection(items: matches)
              else
                for (final group in groups.entries)
                  if (selected.isEmpty || selected == group.key.name)
                    FlareSettingsSection(
                      title: group.key.label(copy),
                      items: group.value,
                      separated: false,
                    ),
            ],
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
            onSelect: (value) => setState(() => _category = value),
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
    if (mounted && category != null) setState(() => _category = category);
  }
}
