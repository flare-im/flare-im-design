import 'package:flutter/material.dart';

import '../models/plugin_layout.dart';
import '../models/plugin_view.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon_button.dart';
import 'flare_plugin_view.dart';

/// Native fallback for a packet ledger when the web bundle is unavailable.
/// The host still resolves all totals, row targets and page cursors.
class FlareRedPacketRecords extends StatefulWidget {
  const FlareRedPacketRecords({
    super.key,
    required this.view,
    required this.visible,
    this.resolveUser,
    this.onAction,
    this.busyActionId,
  });

  final FlarePluginPageViewModel view;
  final bool visible;
  final FlarePluginResolveUser? resolveUser;
  final FlarePluginActionCallback? onAction;
  final String? busyActionId;

  static bool draws(FlarePluginPageViewModel view) =>
      view.blocks.any(
        (b) => b is FlarePluginRowsBlock && b.icon == 'red-packet',
      ) &&
      view.blocks.any((b) => b is FlarePluginHeroBlock && b.amount);

  @override
  State<FlareRedPacketRecords> createState() => _FlareRedPacketRecordsState();
}

class _FlareRedPacketRecordsState extends State<FlareRedPacketRecords>
    with WidgetsBindingObserver {
  bool _shown = false;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _active = state == AppLifecycleState.resumed;
      if (!_active) _shown = false;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled ||
        ModalRoute.isCurrentOf(context) == false)
      _shown = false;
  }

  @override
  void didUpdateWidget(FlareRedPacketRecords old) {
    super.didUpdateWidget(old);
    if (!widget.visible) _shown = false;
  }

  FlarePluginRowsBlock _rows(FlarePluginRowsBlock block) {
    if (block.icon != 'red-packet') return block;
    return FlarePluginRowsBlock(
      icon: block.icon,
      source: block.source,
      groupByDay: block.groupByDay,
      filters: block.filters,
      columns: block.columns,
      actions: block.actions,
      emptyText: block.emptyText,
      rows: [
        for (final row in block.rows)
          FlarePluginRow(
            key: row.key,
            badge: row.badge,
            actions: row.actions,
            cells: [
              for (final (i, cell) in row.cells.indexed)
                if (i == 0 && !_shown)
                  const FlarePluginRowCell(text: flarePluginMaskedValue)
                else if (i > 1 && cell.tone != null && !cell.unmapped)
                  FlarePluginRowCell(
                    text: cell.text,
                    timeMs: cell.timeMs,
                    format: cell.format,
                  )
                else
                  cell,
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final strings = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    final hero = view.blocks.whereType<FlarePluginHeroBlock>().first;
    final count = view.blocks
        .whereType<FlarePluginFieldsBlock>()
        .firstOrNull
        ?.fields
        .firstOrNull;
    final sent = view.tabs.length == 2 && view.tabs.last.selected;
    final records = FlarePluginViewModel(
      available: view.available,
      title: '',
      blocks: [
        for (final b in view.blocks)
          if (b is FlarePluginRowsBlock)
            _rows(b)
          else if (b is! FlarePluginHeroBlock && b is! FlarePluginFieldsBlock)
            b,
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.bgPrimary,
            border: Border.all(color: colors.borderSecondary),
            borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
          ),
          padding: const EdgeInsets.all(FlareSizes.spacingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        ?hero.label,
                        if (count != null)
                          strings.packetRecordsCount.replaceAll(
                            '{count}',
                            count.value,
                          ),
                      ].join(' · '),
                    ),
                  ),
                  FlareIconButton(
                    icon: _shown ? 'eye' : 'eye-off',
                    semanticLabel: _shown
                        ? strings.packetRecordsHide
                        : strings.packetRecordsShow,
                    disabled: !widget.visible || !_active,
                    onPressed: () => setState(() => _shown = !_shown),
                  ),
                ],
              ),
              Text(
                _shown
                    ? flarePluginFormatText(hero.value, hero.format, strings)
                    : flarePluginMaskedValue,
                style: TextStyle(
                  fontSize: FlareSizes.componentAmountHeroFontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              if (sent)
                Text(
                  strings.packetRecordsOriginal,
                  style: TextStyle(color: colors.textSecondary),
                ),
            ],
          ),
        ),
        const SizedBox(height: FlareSizes.spacingLg),
        Text(
          strings.packetRecordsRecent,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: FlareSizes.fontSizeMd,
          ),
        ),
        const SizedBox(height: FlareSizes.spacingSm),
        FlarePluginView(
          view: records,
          archetype: FlarePluginPageArchetype.records,
          embedded: true,
          resolveUser: widget.resolveUser,
          busyActionId: widget.busyActionId,
          onAction: widget.onAction,
        ),
      ],
    );
  }
}
