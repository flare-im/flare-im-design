part of 'application_composition.dart';

/// The 72-wide rail of every non-phone width. Top to bottom: the signed-in
/// person's avatar (opens `profile`), the ＋ whose menu opens beside it, the
/// global search key, a short divider, then the roots with their labels and
/// badges. The four kits draw the same column.
class _NavigationRail extends StatelessWidget {
  const _NavigationRail({
    required this.groups,
    required this.activeId,
    required this.onNavigate,
    required this.label,
    required this.identity,
    required this.newAction,
    required this.searchAction,
    required this.newActionFocusNode,
  });

  final List<FlareNavigationGroup> groups;
  final String activeId;
  final ValueChanged<String>? onNavigate;
  final String? label;
  final FlareNavigationIdentity? identity;
  final FlareNavigationItem? newAction, searchAction;
  final FocusNode? newActionFocusNode;

  static Widget _badged(
    BuildContext context,
    FlareNavigationItem item,
    double size,
  ) {
    final colors = FlareColors.of(context);
    final badge = item.badge;
    final badgeText = switch (badge?.kind) {
      FlareNavigationBadgeKind.count => flareCountBadgeText(
        badge?.count,
        more: badge?.more ?? false,
      ),
      FlareNavigationBadgeKind.mention => badge?.label ?? '@',
      _ => null,
    };
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(child: Icon(flareIconGlyph(item.icon), size: size)),
          if (badge != null)
            PositionedDirectional(
              top: badge.kind == FlareNavigationBadgeKind.dot ? -2 : -7,
              end: badge.kind == FlareNavigationBadgeKind.dot ? -4 : -11,
              child: Container(
                constraints: BoxConstraints(
                  minWidth: badge.kind == FlareNavigationBadgeKind.dot ? 8 : 16,
                ),
                height: badge.kind == FlareNavigationBadgeKind.dot ? 8 : 16,
                padding: badge.kind == FlareNavigationBadgeKind.dot
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badge.kind == FlareNavigationBadgeKind.mention
                      ? colors.important
                      : colors.errorText,
                  borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
                ),
                child: badgeText == null
                    ? null
                    : Text(
                        badgeText,
                        style: TextStyle(
                          color: colors.messageOutgoingForeground,
                          fontSize: FlareSizes.fontSize2xs,
                          height: 1,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _destination(BuildContext context, FlareNavigationItem item) {
    final colors = FlareColors.of(context);
    final active = item.id == activeId;
    final foreground = active ? colors.primaryText : colors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
      child: Semantics(
        selected: active,
        button: true,
        label: item.accessibilityLabel ?? item.label,
        child: _RailTip(
          message: item.label,
          child: Material(
            color: active ? colors.bgSelected : Colors.transparent,
            borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
              onTap: item.disabled ? null : () => onNavigate?.call(item.id),
              child: SizedBox(
                width: FlareSizes.navigationRailWidth - FlareSizes.spacingSm,
                height: 60,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconTheme(
                      data: IconThemeData(color: foreground),
                      child: _badged(context, item, FlareSizes.iconSizeLg),
                    ),
                    const SizedBox(height: FlareSizes.spacingXs),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: FlareSizes.fontSizeSm,
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w400,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A 48 key: the ＋ (a brand circle) or the search glyph.
  Widget _key(
    BuildContext context,
    FlareNavigationItem item, {
    required Widget glyph,
    required VoidCallback onPressed,
    FocusNode? focusNode,
  }) => Semantics(
    button: true,
    label: item.accessibilityLabel ?? item.label,
    child: _RailTip(
      message: item.label,
      child: InkWell(
        focusNode: focusNode,
        borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
        onTap: item.disabled ? null : onPressed,
        child: SizedBox.square(
          dimension: FlareSizes.touchTarget,
          child: Center(child: glyph),
        ),
      ),
    ),
  );

  Widget _new(BuildContext context, FlareNavigationItem item) {
    final colors = FlareColors.of(context);
    final menu = [
      for (final entry in item.menu ?? const <FlareActionItem>[])
        if (entry.visible) entry,
    ];
    return Builder(
      builder: (keyContext) => _key(
        keyContext,
        item,
        focusNode: newActionFocusNode,
        glyph: Container(
          width: FlareSizes.navigationRailNewSize,
          height: FlareSizes.navigationRailNewSize,
          decoration: BoxDecoration(
            color: colors.primary,
            shape: BoxShape.circle,
          ),
          child: Icon(
            flareIconGlyph(item.icon),
            size: FlareSizes.iconSizeSm,
            color: Colors.white,
          ),
        ),
        onPressed: menu.isEmpty
            ? () => onNavigate?.call(item.id)
            : () => _openMenu(keyContext, item, menu),
      ),
    );
  }

  /// The ＋ menu opens beside the key, from its top end corner.
  Future<void> _openMenu(
    BuildContext keyContext,
    FlareNavigationItem item,
    List<FlareActionItem> menu,
  ) async {
    final box = keyContext.findRenderObject();
    Rect? anchor;
    if (box is RenderBox && box.attached && box.hasSize) {
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final rtl = Directionality.of(keyContext) == TextDirection.rtl;
      anchor = Rect.fromLTWH(rtl ? rect.left : rect.right, rect.top, 0, 0);
    }
    final id = await FlareActionMenu.show(
      keyContext,
      items: menu,
      label: item.label,
      anchor: anchor,
      presentation: FlareActionMenuPresentation.anchored,
    );
    if (id != null) onNavigate?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final newAction = this.newAction?.visible == true ? this.newAction : null;
    final searchAction = this.searchAction?.visible == true
        ? this.searchAction
        : null;
    final header =
        identity != null || newAction != null || searchAction != null;
    return Semantics(
      container: true,
      label: label,
      child: Material(
        color: colors.bgSecondary,
        child: SizedBox(
          width: FlareSizes.navigationRailWidth,
          // A rail inside a Row otherwise shrink-wraps its scroll content and the Row
          // vertically centres that shorter box. Fill the shell height so the avatar
          // starts at the same top edge as Web.
          height: double.infinity,
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              FlareSizes.spacingXs,
              FlareSizes.spacingLg,
              FlareSizes.spacingXs,
              FlareSizes.spacingMd,
            ),
            child: Column(
              children: [
                if (header) ...[
                  if (identity case final identity?)
                    _RailIdentity(
                      identity: identity,
                      onTap: () => onNavigate?.call('profile'),
                    ),
                  if (newAction != null) ...[
                    const SizedBox(height: FlareSizes.spacingSm),
                    _new(context, newAction),
                  ],
                  if (searchAction != null) ...[
                    const SizedBox(height: FlareSizes.spacingSm),
                    _key(
                      context,
                      searchAction,
                      glyph: Icon(
                        flareIconGlyph(searchAction.icon),
                        size: FlareSizes.iconSizeMd,
                        color: colors.textSecondary,
                      ),
                      onPressed: () => onNavigate?.call(searchAction.id),
                    ),
                  ],
                  const SizedBox(height: FlareSizes.spacingMd),
                  SizedBox(
                    width: FlareSizes.navigationRailDividerWidth,
                    height: 1,
                    child: ColoredBox(color: colors.borderPrimary),
                  ),
                  const SizedBox(height: FlareSizes.spacingMd),
                ],
                for (final group in groups)
                  for (final item in group.items)
                    if (item.visible) _destination(context, item),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The rail's avatar: a focusable key that names the person on hover or
/// focus and opens their profile.
class _RailIdentity extends StatelessWidget {
  const _RailIdentity({required this.identity, required this.onTap});
  final FlareNavigationIdentity identity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: identity.accessibilityLabel ?? identity.displayName,
    child: _RailTip(
      message: identity.displayName,
      // The name is already the key's label.
      excludeFromSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: ExcludeSemantics(
          child: FlareAvatar(
            userId: identity.userId,
            displayName: identity.displayName,
            avatarUrl: identity.avatarUrl,
            size: FlareSizes.avatarSize,
          ),
        ),
      ),
    ),
  );
}

/// A rail tooltip that also shows while its key has keyboard focus.
class _RailTip extends StatefulWidget {
  const _RailTip({
    required this.message,
    required this.child,
    this.excludeFromSemantics = false,
  });
  final String message;
  final Widget child;
  final bool excludeFromSemantics;

  @override
  State<_RailTip> createState() => _RailTipState();
}

class _RailTipState extends State<_RailTip> {
  final _tip = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (focused) {
      if (!focused) {
        Tooltip.dismissAllToolTips();
      } else if (FocusManager.instance.highlightMode ==
          FocusHighlightMode.traditional) {
        _tip.currentState?.ensureTooltipVisible();
      }
    },
    child: Tooltip(
      key: _tip,
      message: widget.message,
      excludeFromSemantics: widget.excludeFromSemantics,
      child: widget.child,
    ),
  );
}
