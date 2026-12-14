part of 'flare_plugin_view.dart';

/// Where [FlarePluginViewState] draws its top-level actions (R2).
extension _FlarePluginViewPlacements on FlarePluginViewState {
  // ── R2 placements ─────────────────────────────────────────────────────
  /// A kit key for a top-level action (R2): primary solid, danger, else
  /// secondary unless [variant] says otherwise.
  Widget _key(
    FlarePluginAction action, {
    FlareButtonVariant? variant,
    FlareControlSize size = FlareControlSize.md,
    bool block = false,
  }) => flarePluginDisabledReason(
    action,
    FlareButton(
      key: ValueKey('flare-plugin-action-${action.id}'),
      label: action.label,
      variant: variant ?? _variantOf(action),
      size: size,
      block: block,
      maintainTouchTarget: true,
      loading: widget.busyActionId == action.id,
      disabled: _keysOff || action.disabledReason != null,
      onPressed: () => runAction(action.id),
    ),
  );

  bool get _pc =>
      (MediaQuery.maybeSizeOf(context)?.width ?? 0) >=
      FlareSizes.appShellCompactMinWidth;

  bool _hasOnlineAction(FlarePluginBlock block) => switch (block) {
    FlarePluginChoicesBlock() => block.action != null && !block.closed,
    FlarePluginRowsBlock() => block.actions.isNotEmpty,
    FlarePluginHeroBlock() => block.actions.isNotEmpty,
    FlarePluginBannerBlock() => block.action != null,
    FlarePluginQrBlock() => block.refreshOperation != null,
    _ => false,
  };

  Widget _offlineCaption(FlareStrings strings) => Padding(
    key: const ValueKey('flare-plugin-available-online'),
    padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
    child: Text(
      strings.pluginViewAvailableOnline,
      style: TextStyle(
        fontSize: FlareTextRoles.caption.fontSize,
        color: FlareColors.of(context).textSecondary,
      ),
    ),
  );

  /// Overview quick keys (R2.1): phone equal widths 48 high, PC natural
  /// width ≥ component.actionMinWidth, 40 high.
  Widget _quickRow(List<FlarePluginAction> actions, FlareStrings strings) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final row = _pc
        ? Wrap(
            spacing: FlareSizes.spacingSm,
            runSpacing: FlareSizes.spacingSm,
            children: [
              for (final action in actions)
                // The key itself is ≥ 120 (its touch slop centres a
                // narrower one in the box).
                IntrinsicWidth(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: FlareSizes.componentActionMinWidth,
                    ),
                    child: _key(action, block: true),
                  ),
                ),
            ],
          )
        : Row(
            children: [
              for (final (index, action) in actions.indexed) ...[
                if (index > 0) const SizedBox(width: FlareSizes.spacingSm),
                Expanded(
                  child: _key(action, size: FlareControlSize.lg, block: true),
                ),
              ],
            ],
          );
    return Column(
      key: const ValueKey('flare-plugin-quick'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      // R2.1: 16 above the row, which the card or the view's gap gives.
      children: [row, if (widget.offline) _offlineCaption(strings)],
    );
  }

  /// List rows of the kit settings list (R2.1): the label in primary text
  /// whatever the role, the action's icon when it has one, a chevron only on
  /// a destination; danger rows in the error colour, always confirmed.
  List<Widget> _listRows(
    List<FlarePluginAction> actions, {
    bool danger = false,
  }) {
    final colors = FlareColors.of(context);
    return [
      for (final (index, action) in actions.indexed) ...[
        if (index > 0)
          Divider(
            height: 1,
            indent: FlareSizes.spacingMd,
            color: colors.borderSecondary,
          ),
        KeyedSubtree(
          key: ValueKey('flare-plugin-action-${action.id}'),
          child: FlareSettingsRow(
            item: FlareSettingsItem(
              key: action.id,
              label: action.label,
              icon: action.icon,
              kind:
                  flarePluginActionRole(action) ==
                      FlarePluginActionRole.destination
                  ? FlareSettingKind.navigation
                  : FlareSettingKind.action,
              danger: danger || action.style == FlarePluginActionStyle.danger,
              disabled: _keysOff || action.disabledReason != null,
              detail: action.disabledReason,
              // R2.1: the danger card's rows stand alone, centred.
              centered: danger,
              busy: widget.busyActionId == action.id,
            ),
            onSelect: (_) => _run(
              action,
              const FlarePluginActionPayload(),
              confirmDanger:
                  danger || action.style == FlarePluginActionStyle.danger,
            ),
          ),
        ),
      ],
    ];
  }

  /// The account layout's service list (R2.1): list cards by `group`, the
  /// danger rows in a card of their own, last; 16 between cards.
  List<Widget> _listGroups(
    List<FlarePluginAction> actions,
    FlareStrings strings,
  ) {
    final danger = [
      for (final action in actions)
        if (action.style == FlarePluginActionStyle.danger) action,
    ];
    final groups = flarePluginListGroups([
      for (final action in actions)
        if (!danger.contains(action)) action,
    ]);
    String? titleOf(String? group) => switch (group) {
      'common' => strings.pluginViewGroupCommon,
      'records' => strings.pluginViewGroupRecords,
      _ => null,
    };
    final lead = widget.listLead;
    final leadsFirst =
        lead != null &&
        groups.isNotEmpty &&
        titleOf(groups.first.group) == null;
    final cards = [
      if (lead != null && !leadsFirst)
        _listCard(
          const [],
          key: const ValueKey('flare-plugin-list-lead'),
          lead: lead,
        ),
      for (final (index, group) in groups.indexed)
        _listCard(
          group.actions,
          key: ValueKey('flare-plugin-list-${group.group ?? 'all'}'),
          title: titleOf(group.group),
          lead: index == 0 && leadsFirst ? lead : null,
        ),
      if (danger.isNotEmpty)
        _listCard(
          danger,
          key: const ValueKey('flare-plugin-list-danger'),
          danger: true,
        ),
    ];
    return [
      for (final (index, card) in cards.indexed) ...[
        if (index > 0) const SizedBox(height: FlareSizes.spacingLg),
        card,
      ],
    ];
  }

  /// A titled list card of actions (R2.1–R2.3), after an optional [lead] row.
  Widget _listCard(
    List<FlarePluginAction> actions, {
    Key? key,
    String? title,
    bool danger = false,
    Widget? lead,
  }) {
    final colors = FlareColors.of(context);
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: FlareSizes.spacingSm),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  fontSize: FlareTextRoles.section.fontSize,
                  fontWeight: FontWeight.w500,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: colors.bgPrimary,
            borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
            border: Border.all(color: colors.borderSecondary),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ?lead,
              if (lead != null && actions.isNotEmpty)
                Divider(
                  height: 1,
                  indent: FlareSizes.spacingMd,
                  color: colors.borderSecondary,
                ),
              ..._listRows(actions, danger: danger),
            ],
          ),
        ),
      ],
    );
  }

  /// Everything a page draws after its body (R2): the overview's list
  /// cards, a task's action row, a records page's command keys, the "more
  /// actions" card, the danger card.
  List<Widget> _placed(
    FlarePluginActionPlaces places,
    bool Function(FlarePluginAction) drawn,
    FlareStrings strings, {
    required int quickAt,
    FlarePluginAction? inline,
  }) {
    final out = <Widget>[];
    switch (places.archetype) {
      case FlarePluginPageArchetype.overview:
        if (quickAt == -1) {
          out.add(_quickRow(places.quick.where(drawn).toList(), strings));
        }
        for (final group in places.list) {
          final actions = group.actions.where(drawn).toList();
          if (actions.isEmpty) continue;
          out.add(
            _listCard(
              actions,
              key: ValueKey('flare-plugin-list-${group.group ?? 'all'}'),
              title: switch (group.group) {
                'common' => strings.pluginViewGroupCommon,
                'records' => strings.pluginViewGroupRecords,
                _ => null,
              },
            ),
          );
        }
      case FlarePluginPageArchetype.task:
        // The inline form keeps its own submit (its checks and uploads
        // stay with it); the page pins the rest on a phone.
        // shortcut: a phone's inline-form submit is not pinned; pin it once
        // FlarePluginForm exposes its submit state to the page.
        if (!widget.pinBar || inline != null) {
          final bar = [
            for (final action in places.bar)
              if (drawn(action) && action.id != inline?.id) action,
          ];
          final secondary = places.barSecondary.where(drawn).toList();
          if (bar.isNotEmpty || secondary.isNotEmpty) {
            out.add(
              FlarePluginTaskBar(
                key: const ValueKey('flare-plugin-task-bar'),
                primary: bar.firstOrNull,
                secondary: secondary,
                pinned: false,
                busyActionId: widget.busyActionId,
                disabled: _keysOff,
                offline: widget.offline,
                onRun: (action) => runAction(action.id),
              ),
            );
          }
        }
      case FlarePluginPageArchetype.records:
        final commands = places.commands.where(drawn).toList();
        if (commands.isNotEmpty) {
          out.add(
            Wrap(
              key: const ValueKey('flare-plugin-commands'),
              spacing: FlareSizes.spacingSm,
              runSpacing: FlareSizes.spacingSm,
              children: [
                for (final action in commands)
                  _key(action, variant: FlareButtonVariant.secondary),
              ],
            ),
          );
        }
        if (widget.offline &&
            (commands.isNotEmpty || places.header.isNotEmpty)) {
          out.add(_offlineCaption(strings));
        }
      case FlarePluginPageArchetype.card:
        break;
    }
    final more = places.more.where(drawn).toList();
    if (more.isNotEmpty) {
      out.add(
        _listCard(
          more,
          key: const ValueKey('flare-plugin-list-more'),
          title: strings.pluginViewMore,
        ),
      );
    }
    final danger = places.danger.where(drawn).toList();
    if (danger.isNotEmpty) {
      out.add(
        _listCard(
          danger,
          key: const ValueKey('flare-plugin-list-danger'),
          danger: true,
        ),
      );
    }
    return out;
  }

  /// The reason line: secondary under the title of an unavailable view,
  /// tertiary closing a read-only copy.
  Widget _reasonLine(
    FlareColors colors,
    String text, {
    required bool secondary,
  }) => Text(
    text,
    key: FlarePluginView.reasonKey,
    style: TextStyle(
      fontSize: FlareSizes.fontSizeMd,
      color: secondary ? colors.textSecondary : colors.textTertiary,
    ),
  );

  /// The card's ⋯ menu: one item per menu action, danger tone for a danger
  /// action; the chosen one runs like a button.
  Future<void> _openMenu(
    BuildContext anchor,
    List<FlarePluginAction> actions,
  ) async {
    if (_keysOff) return;
    final strings = FlareStrings.of(context);
    final box = anchor.findRenderObject();
    final picked = await FlareActionMenu.show(
      anchor,
      label: strings.pluginViewMore,
      anchor: box is RenderBox && box.hasSize
          ? box.localToGlobal(Offset.zero) & box.size
          : null,
      items: [
        for (final action in actions)
          FlareActionItem(
            id: action.id,
            label: action.label,
            danger: action.style == FlarePluginActionStyle.danger,
          ),
      ],
    );
    if (picked == null || !mounted) return;
    for (final action in actions) {
      if (action.id == picked) {
        await _run(action, const FlarePluginActionPayload());
        return;
      }
    }
  }

  /// [FlarePluginView.inset] around what the view draws (none adds nothing).
  Widget _inset(Widget child) {
    final inset = widget.inset;
    if (inset == FlarePluginViewInset.none) return child;
    return Padding(
      key: ValueKey('flare-plugin-inset-${inset.name}'),
      padding: flarePluginViewInsetPadding(inset),
      child: child,
    );
  }
}

/// The padding of [FlarePluginView.inset] (spec rules.inset): sheet is the
/// kit sheet's (md / lg / xl, as [FlarePluginForm]); sheetTop drops the
/// bottom one; none is zero.
EdgeInsets flarePluginViewInsetPadding(FlarePluginViewInset inset) =>
    switch (inset) {
      FlarePluginViewInset.none => EdgeInsets.zero,
      FlarePluginViewInset.sheet => const EdgeInsets.fromLTRB(
        FlareSizes.spacingLg,
        FlareSizes.spacingMd,
        FlareSizes.spacingLg,
        FlareSizes.spacingXl,
      ),
      FlarePluginViewInset.sheetTop => const EdgeInsets.fromLTRB(
        FlareSizes.spacingLg,
        FlareSizes.spacingMd,
        FlareSizes.spacingLg,
        0,
      ),
    };
