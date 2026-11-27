part of 'flare_account_view.dart';

extension _FlareAccountViewLedger on _FlareAccountViewState {
  Widget _flow(FlareColors colors) {
    final bound = _boundActions(const ['submit']);
    final submit = [
      ...bound,
      for (final action in _allActions)
        if (action.style == FlarePluginActionStyle.primary &&
            !bound.any((a) => a.id == action.id))
          action,
    ];
    final remaining = _allActions
        .where((a) => !submit.any((s) => s.id == a.id))
        .toList();
    final inlineAction = flarePluginInlineFormAction(
      _view,
      submit.length == 1 ? submit.single.id : null,
      interactive: widget.onAction != null,
    );
    String? copy(String key) {
      final value = _presentation[key];
      return value is String && value.trim().isNotEmpty ? value : null;
    }

    final resultLines = [
      if (copy('resultTitle') case final title?) title,
      if (copy('resultDescription') case final description?) description,
    ];
    final hasBlockingStatus = _view.blocks
        .whereType<FlarePluginStatusBlock>()
        .any(
          (block) =>
              block.text.trim().isNotEmpty &&
              (block.tone == FlarePluginTone.warning ||
                  block.tone == FlarePluginTone.danger),
        );
    final unavailable =
        submit.isEmpty &&
            copy('formTitle') != null &&
            resultLines.isEmpty &&
            !hasBlockingStatus
        ? copy('formUnavailableDescription')
        : null;
    return Column(
      key: const ValueKey('flare-account-flow'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasCopy('stepLabel') ||
            _hasCopy('summaryTitle') ||
            _hasCopy('description')) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hasCopy('stepLabel'))
                _copy('stepLabel', colors, emphasis: true),
              if (_hasCopy('summaryTitle')) ...[
                if (_hasCopy('stepLabel'))
                  const SizedBox(height: FlareSizes.spacingSm),
                Semantics(
                  header: true,
                  child: Text(
                    _presentation['summaryTitle'] as String,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: FlareSizes.fontSizeXl,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (_hasCopy('description')) ...[
                if (_hasCopy('stepLabel') || _hasCopy('summaryTitle'))
                  const SizedBox(height: FlareSizes.spacingSm),
                _copy('description', colors),
              ],
            ],
          ),
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        if (resultLines.isNotEmpty || unavailable != null) ...[
          Semantics(
            liveRegion: true,
            child: FlareStatusBanner(
              key: const ValueKey('flare-account-result'),
              text: unavailable ?? resultLines.join('\n'),
              tone: switch (unavailable == null
                  ? _presentation['resultTone']
                  : null) {
                'info' => FlareStatusTone.info,
                'success' => FlareStatusTone.success,
                'warning' => FlareStatusTone.warning,
                'danger' => FlareStatusTone.danger,
                _ => FlareStatusTone.neutral,
              },
            ),
          ),
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        _surface(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hasCopy('sectionTitle')) ...[
                Semantics(
                  header: true,
                  child: Text(
                    _presentation['sectionTitle'] as String,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: FlareSizes.fontSizeXl,
                    ),
                  ),
                ),
                const SizedBox(height: FlareSizes.spacingMd),
              ],
              _actions(
                _projection(
                  fields: _view.fields,
                  blocks: _view.blocks,
                  actions: submit,
                ),
                layout: FlarePluginActionLayout.compact,
                labelRows: true,
                inlineFormActionId: inlineAction?.id,
                inlineFormTitle: _hasCopy('formTitle')
                    ? _presentation['formTitle'] as String
                    : null,
                inlineFormDescription: _hasCopy('formDescription')
                    ? _presentation['formDescription'] as String
                    : null,
                showError: false,
              ),
            ],
          ),
          colors,
          key: const ValueKey('flare-account-receipt'),
        ),
        if (remaining.isNotEmpty) _services(remaining, colors),
        if (inlineAction == null && (widget.error?.isNotEmpty ?? false)) ...[
          const SizedBox(height: FlareSizes.spacingMd),
          FlareStatusBanner(text: widget.error!, tone: FlareStatusTone.danger),
        ],
      ],
    );
  }

  /// W-06: account information is a row of a list card ("账户信息 ›") that
  /// opens its details as a description list in a panel.
  List<Widget> _informationWidgets(
    List<FlarePluginField> fields,
    List<FlarePluginBlock> blocks,
    FlareColors colors,
    FlareStrings strings,
  ) {
    if (fields.isEmpty && blocks.isEmpty) return const [];
    final title = _hasCopy('informationTitle')
        ? _presentation['informationTitle'] as String
        : strings.accountInformation;
    return [
      const SizedBox(height: FlareSizes.spacingLg),
      Container(
        decoration: BoxDecoration(
          color: colors.bgPrimary,
          borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
          border: Border.all(color: colors.borderSecondary),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          child: InkWell(
            key: const ValueKey('flare-account-information'),
            onTap: () => _information(title, fields, blocks),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: FlareSizes.touchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingMd,
                  vertical: FlareSizes.spacingMd,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: FlareSizes.fontSizeLg,
                        ),
                      ),
                    ),
                    FlareIcon(
                      'chevron-right',
                      size: FlareSizes.iconSizeSm,
                      color: colors.textTertiary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Future<void> _information(
    String title,
    List<FlarePluginField> fields,
    List<FlarePluginBlock> blocks,
  ) => FlareBottomSheet.show<void>(
    context,
    title: title,
    showClose: true,
    listenable: _revision,
    builder: (inner) => SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(FlareSizes.spacingLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fields.isNotEmpty)
              FlareDescriptionRows(
                key: const ValueKey('flare-account-information-list'),
                fields: [
                  for (final field in fields)
                    FlarePluginField(
                      label: field.label,
                      value: _hidden ? flarePluginMaskedValue : field.value,
                      // R10: a derived hero or stat keeps its money format.
                      format: _hidden ? null : field.format,
                    ),
                ],
              ),
            if (fields.isNotEmpty && blocks.isNotEmpty)
              const SizedBox(height: FlareSizes.spacingLg),
            if (blocks.isNotEmpty)
              _actions(_projection(blocks: blocks), showError: false),
          ],
        ),
      ),
    ),
  );

  /// A cell as it is drawn (R3): a person as the name, a value outside its
  /// declared ones as the unknown status, never the raw value.
  String _cellText(FlarePluginRowCell cell, FlareStrings strings) =>
      switch (cell.userId) {
        final id? => _nameOf(id),
        null => flarePluginStatusText(
          cell.text,
          unmapped: cell.unmapped,
          strings: strings,
          where: 'account',
        ),
      };

  /// [entry] with its person cells named and its unmapped values read as
  /// the unknown status (R3).
  FlareAccountEntry _shown(FlareAccountEntry entry, FlareStrings strings) {
    final row = entry.row, badge = row.badge;
    return FlareAccountEntry(
      entry.id,
      entry.block,
      FlarePluginRow(
        key: row.key,
        actions: row.actions,
        badge: badge == null
            ? null
            : FlarePluginBadge(
                text: flarePluginStatusText(
                  badge.text,
                  unmapped: badge.unmapped,
                  strings: strings,
                  where: 'account',
                ),
                tone: badge.unmapped ? FlarePluginTone.neutral : badge.tone,
              ),
        cells: [
          for (final cell in row.cells)
            FlarePluginRowCell(
              text: _cellText(cell, strings),
              timeMs: cell.timeMs,
              tone: cell.unmapped ? FlarePluginTone.neutral : cell.tone,
            ),
        ],
      ),
      separateBadge: entry.separateBadge,
    );
  }

  String _day(FlareAccountEntry entry, FlareStrings strings) {
    final ms = entry.timeMs;
    if (ms == null) return strings.accountOtherEntries;
    final date = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.fromMillisecondsSinceEpoch(flarePluginNowMs());
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return strings.accountToday;
    if (day == today.subtract(const Duration(days: 1)))
      return strings.accountYesterday;
    return flarePluginRenderPattern(
      date.year == now.year
          ? strings.accountDayFormat
          : strings.accountDayYearFormat,
      date,
    );
  }

  String _time(FlareAccountEntry entry) {
    final ms = entry.timeMs;
    if (ms == null) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  ({FlarePluginAction action, Object? input})? _entryAction(
    FlareAccountEntry entry,
  ) {
    final requested = _presentation['rowEntryAction'];
    final binding = entry.row.actions
        .where((action) => action.id == requested)
        .firstOrNull;
    final action = entry.block.actions
        .where((action) => action.id == requested)
        .firstOrNull;
    if (_view.available &&
        !flarePluginReadOnly(_view) &&
        widget.onAction != null &&
        !widget.offline &&
        binding != null &&
        action != null &&
        action.form.isEmpty &&
        !(action.confirm?.isNotEmpty ?? false)) {
      return (action: action, input: binding.input);
    }
    return null;
  }

  Future<void> _activateEntry(String id) async {
    if (!mounted || widget.busyActionId != null) return;
    final entry = flareAccountEntries(
      _view,
    ).where((entry) => entry.id == id).firstOrNull;
    if (entry == null) return;
    final direct = _entryAction(entry);
    if (direct != null) {
      widget.onAction!(
        direct.action.id,
        FlarePluginActionPayload(
          row: (key: entry.row.key, input: direct.input),
        ),
      );
      return;
    }
    await _open(id);
  }

  Future<void> _open(String id) async {
    final strings = FlareStrings.of(context);
    _locked.value = widget.busyActionId != null;
    await FlareBottomSheet.show<void>(
      context,
      title:
          (_presentation["detailTitle"] as String? ??
          _presentation["sectionTitle"] as String? ??
          strings.accountEntryDetails),
      titleHidden: true,
      busy: _locked,
      listenable: _revision,
      builder: (inner) {
        final entry = flareAccountEntries(
          _view,
        ).where((e) => e.id == id).firstOrNull;
        final colors = FlareColors.of(inner);
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(FlareSizes.spacingLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (_presentation["detailTitle"] as String? ??
                            _presentation["sectionTitle"] as String? ??
                            strings.accountEntryDetails),
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    FlareIconButton(
                      icon: 'close',
                      semanticLabel: strings.close,
                      disabled: widget.busyActionId != null,
                      onPressed: () => Navigator.of(inner).pop(),
                    ),
                  ],
                ),
                if (entry == null)
                  Text(
                    strings.accountEmpty,
                    style: TextStyle(color: colors.textSecondary),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: FlareSizes.spacingLg,
                    ),
                    child: Column(
                      children: [
                        if (entry.block.columns.firstOrNull?.label.isNotEmpty ??
                            false)
                          Text(
                            entry.block.columns.first.label,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: FlareSizes.fontSizeSm,
                            ),
                          ),
                        Text(
                          _hidden && _presentation['maskRowAmounts'] == true
                              ? '••••'
                              : entry.amountText(strings),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: FlareSizes.fontSize5xl,
                            fontWeight: FontWeight.w600,
                            color: entry.amount.startsWith('+')
                                ? colors.successText
                                : colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (entry.row.badge != null)
                    _detailLine(
                      _presentation['rowBadgeLabel'] as String? ??
                          strings.accountType,
                      entry.row.badge!.text,
                      colors,
                    ),
                  for (var i = 1; i < entry.row.cells.length; i++)
                    _detailLine(
                      entry.block.columns.elementAtOrNull(i)?.label ?? '',
                      entry.block.columns.elementAtOrNull(i)?.format ==
                                  FlarePluginColumnFormat.time &&
                              entry.row.cells[i].timeMs != null
                          ? flarePluginDateTime(
                              entry.row.cells[i].timeMs!,
                              flarePluginNowMs(),
                              strings,
                            )
                          : entry.row.cells[i].text,
                      colors,
                    ),
                  _detailLine(
                    _presentation["rowKeyLabel"] as String? ??
                        strings.accountEntryId,
                    entry.row.key,
                    colors,
                  ),
                  _actions(
                    _projection(
                      actions: entry.block.actions
                          .where(
                            (a) => entry.row.actions.any((r) => r.id == a.id),
                          )
                          .toList(),
                    ),
                    entry: entry,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailLine(String label, String value, FlareColors colors) => Padding(
    padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingSm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: colors.textSecondary)),
        ),
        const SizedBox(width: FlareSizes.spacingMd),
        Expanded(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(color: colors.textPrimary),
          ),
        ),
      ],
    ),
  );

  /// A ledger line (§5.8): 64 high; the 36 circle by the sign (income
  /// arrow-down on the success tint, spending send, else wallet), the title
  /// 15 over time · details 12, the amount 16/600 tabular with a true minus,
  /// a separate status Tag only when it is not success.
  Widget _ledgerRow(
    FlareAccountEntry entry,
    FlareColors colors,
    FlareStrings strings,
  ) {
    final shown = _shown(entry, strings);
    final amount = entry.amountText(strings).trimLeft();
    final income = amount.startsWith('+');
    final spending = amount.startsWith('-') || amount.startsWith('−');
    final masked = _hidden && _presentation['maskRowAmounts'] == true;
    final badge = shown.row.badge;
    final line = [
      _time(entry),
      shown.subtitle,
    ].where((part) => part.isNotEmpty).join(' · ');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('account-entry:${entry.id}'),
        onTap: widget.busyActionId == null
            ? () => _activateEntry(entry.id)
            : null,
        // §5.8: at least component.recordRowHeight (64) high.
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: FlareSizes.componentRecordRowHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingSm),
            child: LayoutBuilder(
              builder: (context, bounds) => Row(
                children: [
                  Container(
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
                      income
                          ? 'arrow-down'
                          : spending
                          ? 'send'
                          : 'wallet',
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
                        Text(
                          shown.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: FlareSizes.fontSizeXl,
                          ),
                        ),
                        if (line.isNotEmpty)
                          Text(
                            line,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: FlareSizes.fontSizeSm,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: FlareSizes.spacingSm),
                  // A very long amount wraps inside its share, never overflows.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: bounds.maxWidth * 0.42,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          masked
                              ? flarePluginMaskedValue
                              : amount.replaceFirst(RegExp('^-'), '−'),
                          style: TextStyle(
                            color: income
                                ? colors.successText
                                : colors.textPrimary,
                            fontSize: FlareSizes.fontSize2xl,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (entry.separateBadge &&
                            badge != null &&
                            badge.tone != FlarePluginTone.success)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: FlareSizes.spacing2xs,
                            ),
                            child: FlareTag(
                              key: ValueKey('account-entry-badge:${entry.id}'),
                              label: badge.text,
                              tone: FlareStatusTone.values.byName(
                                badge.tone.name,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The ledger (§5.8): day headings 12/600 secondary that the page pins,
  /// the lines under them, the compact empty state.
  List<Widget> _ledger(FlareColors colors, FlareStrings strings) {
    final entries = flareAccountEntries(_view);
    if (entries.isEmpty) {
      return [
        FlareEmptyState(
          compact: true,
          title: _hasCopy('emptyTitle')
              ? _presentation['emptyTitle'] as String
              : strings.accountEmpty,
          description: _hasCopy('emptyDescription')
              ? _presentation['emptyDescription'] as String
              : strings.accountEmptyDescription,
          icon: 'clock',
        ),
      ];
    }
    final grouped = _presentation['groupByDate'] != false;
    final headings = FlarePluginDayHeadings.maybeOf(context);
    final keyed = <String>{};
    final out = <Widget>[];
    String? last;
    for (final entry in entries) {
      final day = _day(entry, strings);
      if (grouped && day != last) {
        out.add(
          Padding(
            padding: EdgeInsets.only(
              top: last == null ? 0 : FlareSizes.spacingMd,
              bottom: FlareSizes.spacingXs,
            ),
            // The page pins the heading it scrolled past (one key a day).
            child: KeyedSubtree(
              key: keyed.add(day) ? headings?.keyFor(day) : null,
              child: Semantics(
                header: true,
                child: Text(
                  day,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: FlareSizes.fontSizeSm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
        last = day;
      }
      out.add(_ledgerRow(entry, colors, strings));
    }
    return out;
  }
}
