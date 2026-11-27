part of 'flare_plugin_view.dart';

FlareButtonVariant _variantOf(FlarePluginAction action) =>
    switch (action.style) {
      FlarePluginActionStyle.danger => FlareButtonVariant.danger,
      FlarePluginActionStyle.primary => FlareButtonVariant.primary,
      null => FlareButtonVariant.secondary,
    };

/// [key] with [action]'s disabled reason under it (R2.5), caption size.
Widget flarePluginDisabledReason(FlarePluginAction action, Widget key) {
  final reason = action.disabledReason;
  if (reason == null || reason.isEmpty) return key;
  return Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        key,
        Padding(
          padding: const EdgeInsets.only(top: FlareSizes.spacing2xs),
          child: Text(
            reason,
            key: ValueKey('flare-plugin-disabled-reason-${action.id}'),
            style: TextStyle(
              fontSize: FlareTextRoles.caption.fontSize,
              color: FlareColors.of(context).textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A task page's action row (R2.2): the primary and up to two secondary
/// keys. [pinned] is the phone's bottom bar — primary-surface ground, a
/// hairline on top, the safe area under it, quiet keys above a full-width 48
/// primary; otherwise the PC row after the body — the primary (≥
/// component.actionMinWidth, 40 high) then secondary keys. Offline adds
/// pluginView.availableOnline under the primary.
class FlarePluginTaskBar extends StatelessWidget {
  const FlarePluginTaskBar({
    super.key,
    this.primary,
    this.secondary = const [],
    required this.pinned,
    this.busyActionId,
    this.disabled = false,
    this.offline = false,
    required this.onRun,
  });
  final FlarePluginAction? primary;
  final List<FlarePluginAction> secondary;
  final bool pinned;
  final String? busyActionId;
  final bool disabled;
  final bool offline;
  final ValueChanged<FlarePluginAction> onRun;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final pc =
        !pinned &&
        (MediaQuery.maybeSizeOf(context)?.width ?? 0) >=
            FlareSizes.appShellCompactMinWidth;
    Widget key(
      FlarePluginAction action, {
      required FlareButtonVariant variant,
      FlareControlSize size = FlareControlSize.md,
      FlareButtonAppearance appearance = FlareButtonAppearance.standard,
      bool block = false,
    }) => flarePluginDisabledReason(
      action,
      FlareButton(
        key: ValueKey('flare-plugin-action-${action.id}'),
        label: action.label,
        variant: variant,
        size: size,
        appearance: appearance,
        block: block,
        maintainTouchTarget: true,
        loading: busyActionId == action.id,
        disabled: disabled || offline || action.disabledReason != null,
        onPressed: () => onRun(action),
      ),
    );
    final caption = offline && primary != null
        ? Padding(
            padding: const EdgeInsets.only(top: FlareSizes.spacingXs),
            child: Text(
              strings.pluginViewAvailableOnline,
              key: const ValueKey('flare-plugin-available-online'),
              textAlign: pc ? TextAlign.start : TextAlign.center,
              style: TextStyle(
                fontSize: FlareTextRoles.caption.fontSize,
                color: colors.textSecondary,
              ),
            ),
          )
        : null;
    if (pc) {
      return Padding(
        padding: const EdgeInsets.only(top: FlareSizes.spacingSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: FlareSizes.spacingSm,
              runSpacing: FlareSizes.spacingSm,
              children: [
                if (primary case final action?)
                  IntrinsicWidth(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: FlareSizes.componentActionMinWidth,
                      ),
                      child: key(
                        action,
                        variant: _variantOf(action),
                        block: true,
                      ),
                    ),
                  ),
                for (final action in secondary)
                  key(action, variant: FlareButtonVariant.secondary),
              ],
            ),
            ?caption,
          ],
        ),
      );
    }
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (secondary.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final action in secondary)
                Flexible(
                  child: key(
                    action,
                    variant: FlareButtonVariant.quiet,
                    appearance: FlareButtonAppearance.text,
                  ),
                ),
            ],
          ),
        if (primary case final action?)
          key(
            action,
            variant: _variantOf(action),
            size: FlareControlSize.lg,
            block: true,
          ),
        ?caption,
      ],
    );
    if (!pinned) return body;
    return FlarePluginPinnedBar(child: body);
  }
}

/// A phone page's bottom bar (R2.2, R6, R7): primary-surface ground, a
/// hairline on top, md / lg insets and the safe area under it.
class FlarePluginPinnedBar extends StatelessWidget {
  const FlarePluginPinnedBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bgPrimary,
        border: Border(top: BorderSide(color: colors.borderSecondary)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacingLg,
            vertical: FlareSizes.spacingMd,
          ),
          child: child,
        ),
      ),
    );
  }
}
