part of 'flare_plugin_view.dart';

class _PendingChoice {
  const _PendingChoice(this.block, this.actionId, this.selection);
  final int block;
  final String actionId;
  final List<int> selection;
}

extension _ChoiceInteraction on FlarePluginChoicesBlock {
  bool get _oneTapReply => !multiple && action?.id == 'rsvp';
}

/// The choices state [FlarePluginViewState] reads.
extension _FlarePluginViewChoices on FlarePluginViewState {
  List<int> _viewSelection(FlarePluginChoicesBlock block) => [
    for (final option in block.options)
      if (option.selected) option.index,
  ];

  bool _sameSet(List<int> a, List<int> b) =>
      a.length == b.length &&
      (List.of(a)..sort()).join(',') == (List.of(b)..sort()).join(',');

  bool _interactive(FlarePluginChoicesBlock block, int index) =>
      !flarePluginReadOnly(widget.view) &&
      block.action != null &&
      block.action!.disabledReason == null &&
      !block.closed &&
      !(block._oneTapReply && _replyEnded) &&
      !_keysOff &&
      _pending?.block != index;

  List<int> _shown(FlarePluginChoicesBlock block, int index) {
    final pending = _pending;
    if (pending != null && pending.block == index) return pending.selection;
    if (block.action != null && !block.closed) return _draft(block, index);
    return _viewSelection(block);
  }

  List<int> _draft(FlarePluginChoicesBlock block, int index) =>
      _drafts[index] ?? _viewSelection(block);

  bool _submitEnabled(FlarePluginChoicesBlock block, int index) {
    final draft = _drafts[index];
    return draft != null &&
        draft.isNotEmpty &&
        !_sameSet(draft, _viewSelection(block)) &&
        flarePluginWithinCap(block, draft);
  }

  /// The options the cap holds back while the block can be chosen.
  Set<int> _capped(FlarePluginChoicesBlock block, int index) {
    if (!_interactive(block, index)) return const {};
    final draft = _draft(block, index);
    return {
      for (final option in block.options)
        if (flarePluginChoiceCapped(block, draft, option.index)) option.index,
    };
  }
}

class _ChoicesBlock extends StatelessWidget {
  const _ChoicesBlock({
    required this.block,
    required this.selected,
    required this.interactive,
    required this.offline,
    this.capped = const {},
    required this.submitEnabled,
    required this.submitLoading,
    required this.onPick,
    required this.onCancel,
    required this.onSubmit,
    required this.onExpand,
  });
  final FlarePluginChoicesBlock block;
  final List<int> selected;
  final bool interactive;
  final bool offline;

  /// Options the cap holds back: listed, dimmed and not tappable.
  final Set<int> capped;
  final bool submitEnabled;
  final bool submitLoading;
  final ValueChanged<int> onPick;
  final VoidCallback? onCancel;
  final VoidCallback onSubmit;
  final VoidCallback? onExpand;

  // Reserve slots for the viewer first, then fill in source order. Keep the
  // original indices so expanding or voting never renumbers a choice.
  Iterable<FlarePluginChoice> _preview(Set<int> chosen) {
    final options = block.options;
    if (onExpand == null) return options;
    final visible = {
      ...chosen.take(3),
      for (final option in options.take(3)) option.index,
    }.take(3).toSet();
    return options.where((option) => visible.contains(option.index));
  }

  Widget _controls(FlareStrings strings) {
    final action = block.action!;
    final confirm = FlareButton(
      key: const ValueKey('flare-plugin-choices-submit'),
      label: block.multiple ? action.label : strings.confirmAction,
      variant: action.style == FlarePluginActionStyle.danger
          ? FlareButtonVariant.danger
          : FlareButtonVariant.primary,
      block: true,
      maintainTouchTarget: true,
      loading: submitLoading,
      disabled: !interactive || !submitEnabled,
      onPressed: onSubmit,
    );
    if (block.multiple) return confirm;
    return Row(
      children: [
        Expanded(
          child: FlareButton(
            key: const ValueKey('flare-plugin-choices-cancel'),
            label: strings.cancel,
            variant: FlareButtonVariant.secondary,
            block: true,
            maintainTouchTarget: true,
            disabled: onCancel == null,
            onPressed: onCancel,
          ),
        ),
        const SizedBox(width: FlareSizes.spacingSm),
        Expanded(child: confirm),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final chosen = selected.toSet();
    // The block's total is only the denominator of the shares (a voter count
    // or the sum of the counts): the kit cannot tell people from votes, so it
    // never draws it. How many took part is the plugin's to say.
    final footer = [
      ?flarePluginChoiceCapHint(block, strings),
      if (block.closed) strings.pluginViewEnded,
    ].join(' · ');
    final disconnected = offline && block.action != null && !block.closed;
    final boxes = block.multiple && (interactive || disconnected);
    final showControls = block.multiple
        ? boxes
        : !block._oneTapReply && (submitEnabled || submitLoading);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final option in _preview(chosen)) ...[
          _ChoiceRow(
            key: ValueKey('flare-plugin-option-${option.index}'),
            option: option,
            showResults: block.showResults,
            selected: chosen.contains(option.index),
            box: boxes,
            disabled:
                disconnected || (interactive && capped.contains(option.index)),
            onTap: interactive && !capped.contains(option.index)
                ? () => onPick(option.index)
                : null,
          ),
          const SizedBox(height: FlareSizes.spacingXs),
        ],
        if (onExpand != null)
          _TextKey(
            label:
                (chosen.length > 3
                        ? strings.pluginViewSeeAllSelected
                        : strings.pluginViewSeeAll)
                    .replaceAll('{count}', '${block.options.length}')
                    .replaceAll('{selected}', '${chosen.length}'),
            expanded: false,
            onTap: onExpand,
          ),
        if (showControls)
          Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
            child: _controls(strings),
          ),
        if (footer.isNotEmpty)
          Text(
            footer,
            key: const ValueKey('flare-plugin-choices-footer'),
            style: TextStyle(
              fontSize: FlareSizes.fontSizeSm,
              color: colors.textTertiary,
            ),
          ),
      ],
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.option,
    required this.showResults,
    required this.selected,
    required this.box,
    this.disabled = false,
    this.onTap,
  });
  final FlarePluginChoice option;
  final bool showResults;
  final bool selected;
  final bool box;

  /// Held back by the cap or the connection.
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final percent = (option.percent ?? 0).clamp(0, 100);
    final votes = strings.pluginViewVotesCount(
      option.count ?? 0,
      flareCopyLocaleOf(context),
    );
    final radius = BorderRadius.circular(FlareSizes.radiusMd);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FlareSizes.touchTarget),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bgPrimary,
          borderRadius: radius,
          border: Border.all(
            color: selected ? colors.borderSelected : colors.borderSecondary,
          ),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            // The row is at least a touch target tall; keep the label centred in it.
            alignment: AlignmentDirectional.centerStart,
            children: [
              if (showResults)
                Positioned.fill(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      key: const ValueKey('flare-plugin-option-bar'),
                      widthFactor: percent / 100,
                      heightFactor: 1,
                      child: ColoredBox(
                        color: Color.lerp(
                          colors.bgPrimary,
                          colors.primary,
                          0.14,
                        )!,
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacing2sm,
                  vertical: FlareSizes.spacingSm,
                ),
                child: Row(
                  children: [
                    if (box) ...[
                      Container(
                        width: FlareSizes.iconSizeSm,
                        height: FlareSizes.iconSizeSm,
                        decoration: BoxDecoration(
                          color: selected ? colors.primary : null,
                          borderRadius: BorderRadius.circular(
                            FlareSizes.radiusXs,
                          ),
                          border: Border.all(
                            color: selected
                                ? colors.primary
                                : colors.borderPrimary,
                            width: 1.5,
                          ),
                        ),
                        child: selected
                            ? FlareIcon(
                                'check',
                                size: FlareSizes.fontSizeSm,
                                color: colors.bgPrimary,
                              )
                            : null,
                      ),
                      const SizedBox(width: FlareSizes.spacingSm),
                    ],
                    Expanded(
                      child: Text(
                        option.label,
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeMd,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (selected && !box) ...[
                      const SizedBox(width: FlareSizes.spacingXs),
                      FlareIcon(
                        'check',
                        key: const ValueKey('flare-plugin-option-check'),
                        size: FlareSizes.iconSizeSm,
                        color: colors.primaryText,
                      ),
                    ],
                    if (showResults) ...[
                      const SizedBox(width: FlareSizes.spacingSm),
                      Text(
                        '$percent%',
                        key: const ValueKey('flare-plugin-option-percent'),
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeSm,
                          color: colors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: FlareSizes.spacingXs),
                      Text(
                        votes,
                        key: const ValueKey('flare-plugin-option-votes'),
                        style: TextStyle(
                          fontSize: FlareSizes.fontSizeSm,
                          color: colors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final value = showResults ? '$percent%, $votes' : null;
    return Semantics(
      button: onTap != null && !box,
      checked: box ? selected : null,
      selected: selected,
      enabled: disabled ? false : null,
      value: value,
      child: onTap == null
          ? (disabled
                ? Opacity(opacity: FlareOpacity.disabled, child: row)
                : row)
          : Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, borderRadius: radius, child: row),
            ),
    );
  }
}
