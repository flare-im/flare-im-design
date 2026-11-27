part of 'flare_account_view.dart';

extension _FlareAccountViewWallet on _FlareAccountViewState {
  /// The overview card of a fields account and the ledger (R2.1): the first
  /// field as the lead amount (32/700, tabular) with the eye, the other
  /// fields under it, the quick keys at its foot.
  Widget _walletSummary(
    List<FlarePluginAction> actions,
    FlareColors colors,
    FlareStrings strings, {
    bool titled = true,
  }) {
    final fields = _view.fields;
    return _surface(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (titled)
            Semantics(
              header: true,
              child: Text(
                _hasCopy('summaryTitle')
                    ? _presentation['summaryTitle'] as String
                    : _view.title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: FlareSizes.fontSizeXl,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (fields.isNotEmpty) ...[
            if (titled) const SizedBox(height: FlareSizes.spacingMd),
            Row(
              children: [
                Expanded(
                  child: Text(
                    fields.first.label,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: FlareSizes.fontSizeMd,
                    ),
                  ),
                ),
                _eye(strings),
              ],
            ),
            Semantics(
              label: _hidden
                  ? strings.accountBalanceHidden
                  : fields.first.value,
              excludeSemantics: true,
              child: Text(
                _hidden ? flarePluginMaskedValue : fields.first.value,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: FlareSizes.componentAmountHeroFontSize,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (fields.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: FlareSizes.spacingMd),
                child: Wrap(
                  spacing: FlareSizes.spacingXl,
                  runSpacing: FlareSizes.spacingMd,
                  children: [
                    for (final field in fields.skip(1))
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            field.label,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: FlareSizes.fontSizeSm,
                            ),
                          ),
                          Text(
                            _hidden ? flarePluginMaskedValue : field.value,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: FlareSizes.fontSize3xl,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: FlareSizes.spacingLg),
            _quick(actions),
          ],
        ],
      ),
      colors,
      key: const ValueKey('flare-account-summary'),
    );
  }

  /// A wallet card (§5.1). [pc] (§12.23): the wallet and its name, the
  /// balance and one foot line「状态 Tag · 查看明细 ›」— no balance label and
  /// no plain details.
  Widget _walletCard(
    FlareAccountEntry entry,
    FlareColors colors,
    FlareStrings strings, {
    Widget? footer,
    bool pc = false,
  }) {
    final shown = _shown(entry, strings);
    final title = shown.row.cells.elementAtOrNull(1)?.text ?? shown.title;
    final entryAction = _entryAction(entry);
    final metadata = [
      for (var i = 2; i < entry.row.cells.length; i++)
        if (entry.row.cells[i].text.isNotEmpty ||
            entry.row.cells[i].timeMs != null ||
            entry.row.cells[i].unmapped)
          i,
    ];
    Widget value(int i) {
      final cell = shown.row.cells[i];
      // R3 (W-04): a toned value (正常 / 冻结) is a status Tag.
      if (cell.tone != null || entry.row.cells[i].unmapped) {
        return FlareTag(
          label: cell.text,
          tone: FlareStatusTone.values.byName(
            (cell.tone ?? FlarePluginTone.neutral).name,
          ),
        );
      }
      return Text(
        _hidden
            ? flarePluginMaskedValue
            : entry.block.columns.elementAtOrNull(i)?.format ==
                      FlarePluginColumnFormat.time &&
                  cell.timeMs != null
            ? flarePluginDateTime(cell.timeMs!, flarePluginNowMs(), strings)
            : cell.text,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: FlareSizes.fontSizeLg,
          fontWeight: FontWeight.w500,
        ),
      );
    }

    // R3: the toned (or unmapped) cells, the statuses a PC card's foot shows.
    final statuses = [
      for (final i in metadata)
        if (shown.row.cells[i].tone != null || entry.row.cells[i].unmapped) i,
    ];
    Widget link(String label) => Text(
      label,
      style: TextStyle(
        color: colors.primaryText,
        fontSize: FlareSizes.fontSizeSm,
        fontWeight: FontWeight.w500,
      ),
    );
    final dot = Text('·', style: TextStyle(color: colors.textTertiary));

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            FlareIcon('wallet', color: colors.primaryText),
            const SizedBox(width: FlareSizes.spacingSm),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: FlareSizes.fontSize4xl,
                ),
              ),
            ),
            if (entryAction == null)
              FlareIcon(
                'chevron-right',
                size: FlareSizes.iconSizeSm,
                color: colors.textTertiary,
              ),
          ],
        ),
        const SizedBox(height: FlareSizes.spacingSm),
        if (!pc) ...[
          Text(
            entry.block.columns.firstOrNull?.label ?? '',
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeSm,
            ),
          ),
          const SizedBox(height: FlareSizes.spacingXs),
        ],
        Semantics(
          excludeSemantics: true,
          label: _hidden
              ? strings.accountBalanceHidden
              : entry.amountText(strings),
          child: Text(
            _hidden ? flarePluginMaskedValue : entry.amountText(strings),
            // R10: the lead amount, 32/700, tabular.
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareSizes.componentAmountHeroFontSize,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (pc && (statuses.isNotEmpty || entryAction != null)) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          Wrap(
            key: ValueKey('account-entry-foot:${entry.id}'),
            spacing: FlareSizes.spacingXs,
            runSpacing: FlareSizes.spacingXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (index, i) in statuses.indexed) ...[
                if (index > 0) dot,
                value(i),
              ],
              if (entryAction != null) ...[
                if (statuses.isNotEmpty) dot,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    link(entryAction.action.label),
                    FlareIcon(
                      'chevron-right',
                      size: FlareSizes.iconSizeSm,
                      color: colors.primaryText,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
        if (!pc && metadata.isNotEmpty) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          LayoutBuilder(
            builder: (context, bounds) {
              final columns = metadata.length > 1 ? 2 : 1;
              final width =
                  (bounds.maxWidth - FlareSizes.spacingMd * (columns - 1)) /
                  columns;
              return Wrap(
                spacing: FlareSizes.spacingMd,
                runSpacing: FlareSizes.spacingSm,
                children: [
                  for (final i in metadata)
                    SizedBox(
                      width: width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.block.columns.elementAtOrNull(i)?.label ?? '',
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: FlareSizes.fontSizeSm,
                            ),
                          ),
                          const SizedBox(height: FlareSizes.spacingXs),
                          value(i),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        if (!pc && entryAction != null) ...[
          const SizedBox(height: FlareSizes.spacingSm),
          Divider(height: 1, color: colors.borderSecondary),
          Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
            child: Row(
              children: [
                Expanded(child: link(entryAction.action.label)),
                const SizedBox(width: FlareSizes.spacingSm),
                FlareIcon(
                  'chevron-right',
                  size: FlareSizes.iconSizeSm,
                  color: colors.primaryText,
                ),
              ],
            ),
          ),
        ],
      ],
    );
    // The card opens the wallet; its quick keys (the overview's, §5.1) sit
    // under the tappable part, never inside it.
    return Container(
      key: ValueKey('account-entry:${entry.id}'),
      decoration: BoxDecoration(
        color: colors.bgPrimary,
        borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
        border: Border.all(color: colors.borderSecondary),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.busyActionId == null
                  ? () => _activateEntry(entry.id)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(FlareSizes.spacingLg),
                child: body,
              ),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FlareSizes.spacingLg,
                0,
                FlareSizes.spacingLg,
                FlareSizes.spacingLg,
              ),
              child: footer,
            ),
        ],
      ),
    );
  }

  /// §5.1: a wallet under "其他钱包" — its name 15 over its currency 12, the
  /// balance 16/600 tabular, a chevron.
  Widget _otherWallet(
    FlareAccountEntry entry,
    FlareColors colors,
    FlareStrings strings,
  ) {
    final shown = _shown(entry, strings);
    final name = shown.row.cells.elementAtOrNull(1)?.text ?? shown.title;
    final currency = [
      for (var i = 2; i < shown.row.cells.length; i++)
        if (shown.row.cells[i].tone == null &&
            shown.row.cells[i].timeMs == null &&
            shown.row.cells[i].text.isNotEmpty)
          shown.row.cells[i].text,
    ].firstOrNull;
    final enabled = widget.busyActionId == null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(
        key: ValueKey('account-entry:${entry.id}'),
        onTap: enabled ? () => _activateEntry(entry.id) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingMd,
              vertical: FlareSizes.spacingSm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: FlareSizes.fontSizeXl,
                        ),
                      ),
                      if (currency != null)
                        Text(
                          currency,
                          maxLines: 1,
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
                Semantics(
                  label: _hidden ? strings.accountBalanceHidden : null,
                  excludeSemantics: _hidden,
                  child: Text(
                    _hidden
                        ? flarePluginMaskedValue
                        : entry.amountText(strings),
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: FlareSizes.fontSize2xl,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: FlareSizes.spacingSm),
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
    );
  }

  /// §5.2: no account yet — no balance and no top-up or withdrawal (W-01):
  /// the wallet in its tone circle, 开通钱包 20/700, the body, the opening key
  /// (a phone's full width 48, a PC's component.accountSetupActionWidth) and
  /// the opening requests' key under it.
  Widget _setup(
    FlareColors colors,
    FlareStrings strings,
    ({FlarePluginAction? create, FlarePluginAction? progress}) keys,
  ) {
    final pc =
        (MediaQuery.maybeSizeOf(context)?.width ?? 0) >=
        FlareSizes.appShellCompactMinWidth;
    final locked =
        widget.busyActionId != null ||
        widget.offline ||
        widget.onAction == null;
    Widget key(FlarePluginAction action, {required bool primary}) {
      final button = FlareButton(
        key: ValueKey('flare-account-setup-${action.id}'),
        label: action.label,
        variant: primary
            ? FlareButtonVariant.primary
            : FlareButtonVariant.secondary,
        size: primary ? FlareControlSize.lg : FlareControlSize.md,
        block: !pc,
        maintainTouchTarget: true,
        loading: widget.busyActionId == action.id,
        disabled: locked,
        onPressed: () => _runner.currentState?.runAction(action.id),
      );
      return pc
          ? SizedBox(
              width: FlareSizes.componentAccountSetupActionWidth,
              child: button,
            )
          : button;
    }

    return Padding(
      key: const ValueKey('flare-account-setup'),
      padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacing2xl),
      child: Column(
        crossAxisAlignment: pc
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.all(FlareSizes.spacingMd),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.bgSelected,
                ),
                child: FlareIcon(
                  'wallet',
                  size: FlareSizes.iconSizeLg,
                  color: colors.primaryText,
                ),
              ),
            ),
          ),
          const SizedBox(height: FlareSizes.spacingLg),
          Semantics(
            header: true,
            child: Text(
              strings.walletSetupTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: FlareTextRoles.title.fontSize,
                height: FlareTextRoles.title.lineHeight,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: FlareSizes.spacingSm),
          Text(
            strings.walletSetupBody,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeMd,
            ),
          ),
          if (keys.create case final create?) ...[
            const SizedBox(height: FlareSizes.spacingXl),
            // The keys run through a view that holds them (forms,
            // confirmations, settles), drawn here at their own sizes.
            Offstage(
              child: _actions(
                _projection(actions: [create, ?keys.progress]),
                key: _runner,
                showError: false,
              ),
            ),
            key(create, primary: true),
            if (keys.progress case final progress?) ...[
              const SizedBox(height: FlareSizes.spacingSm),
              key(progress, primary: false),
            ],
            if (widget.offline)
              Padding(
                padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
                child: Text(
                  strings.pluginViewAvailableOnline,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: FlareTextRoles.caption.fontSize,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _wallet(FlareColors colors, FlareStrings strings) {
    final entries = flareAccountEntries(_view);
    final slots = _boundActions(const ['primary', 'secondary', 'tertiary']);
    // §5.1: a phone's overview card keeps the keys; a page link among them
    // (收款方式) goes to the list.
    final phone =
        (MediaQuery.maybeSizeOf(context)?.width ?? 0) <
        FlareSizes.appShellCompactMinWidth;
    final moved = [
      for (final action in slots)
        if (phone &&
            flarePluginActionRole(action) == FlarePluginActionRole.destination)
          action,
    ];
    final primary = [
      for (final action in slots)
        if (!moved.contains(action)) action,
    ];
    final shortcuts = _boundActions(const [
      'shortcutPrimary',
      'shortcutSecondary',
      'shortcutTertiary',
    ]).where((action) => !primary.any((p) => p.id == action.id)).toList();
    final setup = entries.isEmpty
        ? flareAccountSetupActions(_view)
        : (create: null, progress: null);
    final services = [
      ...moved,
      ..._allActions.where(
        (a) =>
            !slots.any((p) => p.id == a.id) &&
            !shortcuts.any((s) => s.id == a.id) &&
            a.id != setup.create?.id &&
            a.id != setup.progress?.id,
      ),
    ];
    final urgent = _view.blocks.where(_urgent).toList();
    final information = _view.blocks
        .where((b) => b is! FlarePluginRowsBlock && !urgent.contains(b))
        .toList();
    final title = _hasCopy('sectionTitle')
        ? _presentation['sectionTitle'] as String
        : _hasCopy('summaryTitle')
        ? _presentation['summaryTitle'] as String
        : _view.title;
    // Two equal columns when two cards of layout.primaryPaneMinWidth fit.
    int columnsOf(double width) =>
        entries.length > 1 &&
            width >= FlareSizes.primaryPaneMinWidth * 2 + FlareSizes.spacingMd
        ? 2
        : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._errorBanner(),
        if (urgent.isNotEmpty) ...[
          _actions(_projection(blocks: urgent), showError: false),
          const SizedBox(height: FlareSizes.spacingMd),
        ],
        if (entries.isEmpty)
          _setup(colors, strings, setup)
        else if (!phone)
          // §12.23: a PC has no title row (the page header names the page;
          // the section keeps it for the reader): the cards in two equal
          // columns, then the quick keys with the eye at the row's end.
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: title,
            child: Column(
              key: const ValueKey('flare-account-summary'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, bounds) {
                    final columns = columnsOf(bounds.maxWidth);
                    final width =
                        (bounds.maxWidth -
                            FlareSizes.spacingMd * (columns - 1)) /
                        columns;
                    return Wrap(
                      spacing: FlareSizes.spacingMd,
                      runSpacing: FlareSizes.spacingMd,
                      children: [
                        for (final entry in entries)
                          SizedBox(
                            width: width,
                            child: _walletCard(
                              entry,
                              colors,
                              strings,
                              pc: true,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: FlareSizes.spacingLg),
                Row(
                  key: const ValueKey('flare-account-quick-row'),
                  children: [
                    Expanded(
                      child: primary.isEmpty
                          ? const SizedBox.shrink()
                          : _quick(primary),
                    ),
                    _eye(strings),
                  ],
                ),
              ],
            ),
          )
        else ...[
          Row(
            key: const ValueKey('flare-account-summary'),
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: FlareSizes.fontSizeXl,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              _eye(strings),
            ],
          ),
          const SizedBox(height: FlareSizes.spacingMd),
          LayoutBuilder(
            builder: (context, bounds) {
              final columns = columnsOf(bounds.maxWidth);
              final width =
                  (bounds.maxWidth - FlareSizes.spacingMd * (columns - 1)) /
                  columns;
              // §5.1: one column keeps the first wallet as the overview card
              // with the quick keys inside and lists the others under
              // "其他钱包"; the PC grid has its quick keys under it.
              if (columns == 1) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _walletCard(
                      entries.first,
                      colors,
                      strings,
                      footer: primary.isEmpty ? null : _quick(primary),
                    ),
                    if (entries.length > 1) ...[
                      const SizedBox(height: FlareSizes.spacingLg),
                      Semantics(
                        header: true,
                        child: Text(
                          strings.accountOtherWallets,
                          style: TextStyle(
                            fontSize: FlareTextRoles.section.fontSize,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: FlareSizes.spacingSm),
                      Container(
                        key: const ValueKey('flare-account-other-wallets'),
                        decoration: BoxDecoration(
                          color: colors.bgPrimary,
                          borderRadius: BorderRadius.circular(
                            FlareSizes.radiusCard,
                          ),
                          border: Border.all(color: colors.borderSecondary),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (final (index, entry)
                                in entries.skip(1).indexed) ...[
                              if (index > 0)
                                Divider(
                                  height: 1,
                                  indent: FlareSizes.spacingMd,
                                  color: colors.borderSecondary,
                                ),
                              _otherWallet(entry, colors, strings),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: FlareSizes.spacingMd,
                    runSpacing: FlareSizes.spacingMd,
                    children: [
                      for (final entry in entries)
                        SizedBox(
                          width: width,
                          child: _walletCard(entry, colors, strings),
                        ),
                    ],
                  ),
                  if (primary.isNotEmpty) ...[
                    const SizedBox(height: FlareSizes.spacingLg),
                    _quick(primary),
                  ],
                ],
              );
            },
          ),
        ],
        if (shortcuts.isNotEmpty) _shortcuts(shortcuts, colors),
        ..._informationWidgets(
          entries.isEmpty ? const [] : _view.fields,
          information,
          colors,
          strings,
        ),
        if (services.isNotEmpty) _services(services, colors),
      ],
    );
  }
}
