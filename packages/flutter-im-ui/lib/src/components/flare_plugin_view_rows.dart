part of 'flare_plugin_view.dart';

/// A rows block on a plugin page (rules.pageRows): a list, one item per key
/// (the first kept) — the badge and the first cell, then the other cells
/// joined with " · ", and the row's action keys at the item's end. No rows:
/// the block's empty text, else pluginViewEmpty.
class _RowsBlock extends StatelessWidget {
  const _RowsBlock({
    required this.block,
    required this.labelRows,
    required this.readOnly,
    required this.locked,
    this.busyActionId,
    this.rowInFlight,
    required this.onAction,
    this.emptyAction,
    this.nameOf,
    this.onClearFilters,
  });
  final FlarePluginRowsBlock block;

  /// §5.8: the list is empty under a chosen filter.
  final VoidCallback? onClearFilters;

  /// A person cell's user as the host's directory names them.
  final String Function(String userId)? nameOf;

  /// The page's create action under an empty list (R8).
  final Widget? emptyAction;
  final bool labelRows;
  final bool readOnly;

  /// Busy, an action in flight, or no host for actions: the keys wait.
  final bool locked;
  final String? busyActionId;

  /// The row whose action ran last: its key spins while that action is in
  /// flight.
  final String? rowInFlight;
  final void Function(
    FlarePluginAction action,
    FlarePluginRow row,
    Object? input,
  )
  onAction;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final rows = flarePluginRowsOnce(block.rows);
    if (rows.isEmpty) {
      final clear = onClearFilters;
      // R8: the compact in-block empty state, with the create action; §5.8:
      // under a filter, say so and offer to clear it.
      return FlareEmptyState(
        key: FlarePluginView.rowsEmptyKey,
        compact: true,
        icon: block.icon ?? 'clock',
        title: clear != null
            ? strings.pluginViewFilterEmpty
            : block.emptyText ?? strings.pluginViewEmpty,
        actions: [
          if (clear != null)
            FlareButton(
              key: FlarePluginView.clearFiltersKey,
              label: strings.pluginViewClearFilter,
              variant: FlareButtonVariant.secondary,
              onPressed: clear,
            )
          else
            ?emptyAction,
        ],
      );
    }
    final nowMs = flarePluginNowMs();
    final days = flarePluginRowDayHeadings(
      FlarePluginRowsBlock(
        columns: block.columns,
        rows: rows,
        groupByDay: block.groupByDay,
      ),
      nowMs,
      strings,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rows.length; i += 1) ...[
          if (days[i] case final day?)
            Padding(
              key: ValueKey('flare-plugin-row-day-$i'),
              padding: EdgeInsets.only(
                top: i == 0 ? 0 : FlareSizes.spacingMd,
                bottom: FlareSizes.spacingXs,
              ),
              child: KeyedSubtree(
                // §5.8: the page pins the heading it scrolled past.
                key: FlarePluginDayHeadings.maybeOf(context)?.keyFor(day),
                child: Semantics(
                  header: true,
                  child: Text(
                    day,
                    style: TextStyle(
                      fontSize: FlareSizes.fontSizeSm,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
            )
          else if (i > 0)
            Divider(height: 1, thickness: 1, color: colors.borderSecondary),
          _item(
            colors,
            strings,
            rows[i],
            nowMs,
            first: i == 0,
            last: i == rows.length - 1,
          ),
        ],
      ],
    );
  }

  /// [row] with its person cells written as names.
  FlarePluginRow _named(FlarePluginRow row) =>
      row.cells.any((cell) => cell.userId != null)
      ? FlarePluginRow(
          key: row.key,
          actions: row.actions,
          badge: row.badge,
          cells: [
            for (final cell in row.cells)
              if (cell.userId case final id?)
                FlarePluginRowCell(
                  text: (nameOf ?? flarePluginFallbackName)(id),
                  timeMs: cell.timeMs,
                  tone: cell.tone,
                  unmapped: cell.unmapped,
                )
              else
                cell,
          ],
        )
      : row;

  /// The row's action keys at its end.
  List<(FlarePluginAction, Object?)> _keysOf(FlarePluginRow row) => readOnly
      ? const []
      : [
          for (final offered in row.actions)
            for (final action
                in block.actions.where((a) => a.id == offered.id).take(1))
              (action, offered.input),
        ];

  /// rules.rowTap: the row's only key, when the whole row runs it instead.
  (FlarePluginAction, Object?)? _tapOf(
    FlarePluginRow row,
    List<(FlarePluginAction, Object?)> keys,
  ) =>
      row.actions.length == 1 &&
          keys.length == 1 &&
          flarePluginRowTaps(keys.single.$1)
      ? keys.single
      : null;

  /// rules.rowTap: [child] as one control (a button for screen readers) that
  /// runs [tap] and ends with chevron-right 16 — the spinner in its place
  /// while this row's action runs, as its key would; [child] itself without
  /// one.
  Widget _tappable(
    FlareColors colors,
    FlarePluginRow row,
    (FlarePluginAction, Object?)? tap,
    Widget child,
  ) => tap == null
      ? child
      : MergeSemantics(
          child: Semantics(
            button: true,
            enabled: !locked,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: locked ? null : () => onAction(tap.$1, row, tap.$2),
                child: Row(
                  children: [
                    Expanded(child: child),
                    const SizedBox(width: FlareSizes.spacingSm),
                    if (busyActionId == tap.$1.id && rowInFlight == row.key)
                      SizedBox.square(
                        key: ValueKey('flare-plugin-row-spinner:${row.key}'),
                        dimension: FlareSizes.iconSizeSm,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.textTertiary,
                        ),
                      )
                    else
                      FlareIcon(
                        'chevron-right',
                        key: ValueKey('flare-plugin-row-chevron:${row.key}'),
                        size: FlareSizes.iconSizeSm,
                        color: colors.textTertiary,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

  Widget _actionKeys(
    FlarePluginRow row,
    List<(FlarePluginAction, Object?)> keys,
  ) => Wrap(
    spacing: FlareSizes.spacingXs,
    runSpacing: FlareSizes.spacingXs,
    children: [
      for (final (action, input) in keys)
        FlareButton(
          key: FlarePluginView.rowActionKey(row.key, action.id),
          label: action.label,
          size: FlareControlSize.sm,
          variant: _variantOf(action),
          loading: busyActionId == action.id && rowInFlight == row.key,
          disabled: locked,
          onPressed: () => onAction(action, row, input),
        ),
    ],
  );

  /// A record (5.8, rules.rowsIcon): the icon circle, the title with its
  /// badge and the line under it, the value with its Tags at the end.
  Widget _record(
    FlareColors colors,
    FlareStrings strings,
    FlarePluginRow row,
    int nowMs, {
    required bool first,
    required bool last,
  }) {
    final record = flarePluginRecordLine(
      block,
      row,
      nowMs,
      strings,
      nameOf: nameOf,
    );
    final income = record.value.trimLeft().startsWith('+');
    final keys = _keysOf(row);
    final tap = _tapOf(row, keys);
    // §5.8: a record row is at least component.recordRowHeight (64) high.
    return ConstrainedBox(
      key: FlarePluginView.rowKey(row.key),
      constraints: const BoxConstraints(
        minHeight: FlareSizes.componentRecordRowHeight,
      ),
      child: _tappable(
        colors,
        row,
        tap,
        Semantics(
          container: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingSm),
            child: Row(
              children: [
                Container(
                  key: ValueKey('flare-plugin-row-icon:${row.key}'),
                  width: FlareSizes.componentRecordIconSize,
                  height: FlareSizes.componentRecordIconSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: income
                        ? colors.success.withValues(
                            alpha: FlareOpacity.tintWeak,
                          )
                        : colors.bgTertiary,
                  ),
                  child: FlareIcon(
                    block.icon!,
                    size: FlareSizes.iconSizeMd,
                    color: income ? colors.successText : colors.textSecondary,
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              record.title,
                              key: ValueKey(
                                'flare-plugin-row-title:${row.key}',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: FlareSizes.fontSizeXl,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          if (row.badge case final badge?) ...[
                            const SizedBox(width: FlareSizes.spacingXs),
                            _ToneTag(
                              key: ValueKey(
                                'flare-plugin-row-badge:${row.key}',
                              ),
                              text: badge.text,
                              tone: badge.tone,
                              unmapped: badge.unmapped,
                              maxWidth:
                                  FlareSizes.componentRichCardCompactWidth / 2,
                            ),
                          ],
                        ],
                      ),
                      if (record.line case final line?) ...[
                        const SizedBox(height: FlareSizes.spacing2xs),
                        Text(
                          line,
                          key: ValueKey('flare-plugin-row-line:${row.key}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSizeSm,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingSm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      // R10: a true minus at display time only.
                      record.value.replaceFirst(RegExp('^-'), '\u2212'),
                      key: ValueKey('flare-plugin-row-value:${row.key}'),
                      style: TextStyle(
                        fontSize: FlareSizes.fontSize2xl,
                        fontWeight: FontWeight.w600,
                        color: income ? colors.successText : colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    for (final (index, cell) in record.tags.indexed)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: FlareSizes.spacing2xs,
                        ),
                        child: _ToneTag(
                          key: ValueKey(
                            'flare-plugin-row-status:${row.key}:$index',
                          ),
                          text: cell.text,
                          tone: cell.tone ?? FlarePluginTone.neutral,
                          unmapped: cell.unmapped,
                        ),
                      ),
                  ],
                ),
                if (tap == null && keys.isNotEmpty) ...[
                  const SizedBox(width: FlareSizes.spacingSm),
                  _actionKeys(row, keys),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    FlareColors colors,
    FlareStrings strings,
    FlarePluginRow original,
    int nowMs, {
    required bool first,
    required bool last,
  }) {
    if (block.icon != null && !labelRows) {
      return _record(
        colors,
        strings,
        original,
        nowMs,
        first: first,
        last: last,
      );
    }
    final row = _named(original);
    // R3: a status cell is a tag under the amount, not words in the line;
    // a completed (success) one says nothing (§5.8).
    final statusCells = [
      for (final cell in row.cells)
        if (cell.tone != null || cell.unmapped) cell,
    ];
    final tags = [
      for (final cell in statusCells)
        if (cell.unmapped || cell.tone != FlarePluginTone.success) cell,
    ];
    final lines = flarePluginRowLines(
      block,
      statusCells.isEmpty
          ? row
          : FlarePluginRow(
              key: row.key,
              cells: [
                for (final cell in row.cells)
                  statusCells.contains(cell)
                      ? const FlarePluginRowCell(text: '')
                      : cell,
              ],
            ),
      nowMs,
      strings,
    );
    final keys = _keysOf(row);
    final tap = labelRows ? null : _tapOf(row, keys);
    final badge = row.badge;
    final secondary = lines.secondary;
    // R10: a signed first line reads as an amount — income in success ink
    // with "+", spending with a true minus (U+2212, display only). Records
    // (the icon circle) are only a block that declares `icon` (§12.24).
    final sign = RegExp(r'^\s*([+\-\u2212])').firstMatch(lines.primary)?[1];
    final income = sign == '+';
    final amount = sign == null
        ? lines.primary
        : lines.primary.replaceFirst('-', '\u2212');
    final heading = Row(
      children: [
        if (badge != null) ...[
          _ToneTag(
            key: ValueKey('flare-plugin-row-badge:${row.key}'),
            text: badge.text,
            tone: badge.tone,
            unmapped: badge.unmapped,
            maxWidth: FlareSizes.componentRichCardCompactWidth / 2,
          ),
          const SizedBox(width: FlareSizes.spacingXs),
        ],
        Flexible(
          child: Text(
            amount,
            key: ValueKey('flare-plugin-row-primary:${row.key}'),
            style: TextStyle(
              fontSize: sign == null
                  ? FlareSizes.fontSizeMd
                  : FlareSizes.fontSize2xl,
              fontWeight: sign == null ? null : FontWeight.w600,
              color: income ? colors.successText : colors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (labelRows &&
            (block.columns.firstOrNull?.label.isNotEmpty ?? false)) ...[
          Text(
            block.columns.first.label,
            key: ValueKey('flare-plugin-row-caption:${row.key}'),
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
          const SizedBox(height: FlareSizes.spacing2xs),
        ],
        heading,
        if (labelRows)
          Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
            child: _FieldsList(
              fields: [
                for (final (index, column) in block.columns.indexed.skip(1))
                  if (row.cells.elementAtOrNull(index) case final cell?
                      when cell.text.isNotEmpty || cell.timeMs != null)
                    FlarePluginField(
                      label: column.label,
                      value:
                          column.format == FlarePluginColumnFormat.time &&
                              cell.timeMs != null
                          ? flarePluginDateTime(cell.timeMs!, nowMs, strings)
                          : cell.text,
                      format: cell.format,
                    ),
              ],
            ),
          )
        else if (secondary != null)
          Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacing2xs),
            child: Text(
              secondary,
              key: ValueKey('flare-plugin-row-secondary:${row.key}'),
              style: TextStyle(
                fontSize: FlareSizes.fontSizeSm,
                color: colors.textSecondary,
              ),
            ),
          ),
      ],
    );
    final actionKeys = _actionKeys(row, keys);
    return Padding(
      key: FlarePluginView.rowKey(row.key),
      padding: EdgeInsets.only(
        top: first ? 0 : FlareSizes.spacingSm,
        bottom: last ? 0 : FlareSizes.spacingSm,
      ),
      child: _tappable(
        colors,
        row,
        tap,
        Semantics(
          container: true,
          child: labelRows
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    content,
                    if (keys.isNotEmpty) ...[
                      const SizedBox(height: FlareSizes.spacingSm),
                      actionKeys,
                    ],
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: content),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(width: FlareSizes.spacingSm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final (index, cell) in tags.indexed)
                            _ToneTag(
                              key: ValueKey(
                                'flare-plugin-row-status:${row.key}:$index',
                              ),
                              text: cell.text,
                              tone: cell.tone ?? FlarePluginTone.neutral,
                              unmapped: cell.unmapped,
                            ),
                        ],
                      ),
                    ],
                    if (tap == null && keys.isNotEmpty) ...[
                      const SizedBox(width: FlareSizes.spacingSm),
                      actionKeys,
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Where a plugin page keeps its records' day headings (§5.8): a rows block
/// keys each heading here so the page can pin the one scrolled past.
class FlarePluginDayHeadings extends InheritedWidget {
  const FlarePluginDayHeadings({
    super.key,
    required this.keys,
    required super.child,
  });

  /// The headings drawn, by their words; the page owns the map so the keys
  /// stay across builds.
  final Map<String, GlobalKey> keys;

  /// A stable key for the heading [day].
  GlobalKey keyFor(String day) =>
      keys[day] ??= GlobalKey(debugLabel: 'flare-plugin-day:$day');

  static FlarePluginDayHeadings? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FlarePluginDayHeadings>();

  @override
  bool updateShouldNotify(FlarePluginDayHeadings old) => false;
}
