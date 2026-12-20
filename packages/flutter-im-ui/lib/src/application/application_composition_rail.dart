part of 'application_composition.dart';

String _navigationLabel(FlareNavigationItem item) => [
  item.accessibilityLabel ?? item.label,
  if (item.badge?.label case final label?) label,
].join(', ');

class _NavigationState extends State<FlareAdaptiveNavigation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _selection;
  Map<String, double> _from = const {};

  @override
  void initState() {
    super.initState();
    _selection = AnimationController(vsync: this, value: 1);
  }

  double _amount(String id, bool active) {
    final end = active ? 1.0 : 0.0;
    return end + ((_from[id] ?? end) - end) * (1 - _selection.value);
  }

  bool get _animate =>
      !flareReduceMotion(context) && TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animate && _selection.isAnimating) _selection.value = 1;
  }

  final focus = <String, FocusNode>{};
  final searchFocus = FocusNode(debugLabel: 'navigation search');
  Set<String> _added = const {};

  @override
  void didUpdateWidget(FlareAdaptiveNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeId != oldWidget.activeId && _animate) {
      _from = {
        for (final id in focus.keys) id: _amount(id, oldWidget.activeId == id),
      };
      _selection.value = 0;
      _selection.animateTo(
        1,
        duration: FlareMotion.fast,
        curve: FlareMotion.fastCurve,
      );
    }
    final ids = widget._items.map((item) => item.id).toSet();
    _added = ids.difference(focus.keys.toSet());
    for (final id in focus.keys.toSet().difference(ids)) {
      final node = focus.remove(id)!;
      if (node.hasFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) focus[widget.activeId]?.requestFocus();
        });
      }
      node.dispose();
    }
  }

  @override
  void dispose() {
    _selection.dispose();
    searchFocus.dispose();
    for (final node in focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  Widget entry(
    FlareNavigationItem item,
    bool selected,
    Widget Function(double) build,
  ) {
    return FlareContentTransition(
      key: ValueKey(item.id),
      changeKey: item.id,
      enter: _added.contains(item.id),
      child: AnimatedBuilder(
        animation: _selection,
        builder: (_, _) => build(_amount(item.id, selected)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    for (final item in widget._items) {
      focus.putIfAbsent(item.id, () => FocusNode(debugLabel: item.id));
    }
    return widget._build(context, this);
  }
}

/// The 72-wide rail of every non-phone width. Top to bottom: the signed-in
/// person's avatar (opens `profile`), the ＋ whose menu opens beside it, the
/// global search key, a short divider, then the roots with their labels and
/// badges. The four kits draw the same column.
class _NavigationRail extends StatelessWidget {
  final _NavigationState targets;
  const _NavigationRail({
    required this.targets,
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

  /// [item]'s glyph with its badge: a count or mention is a 20-high pill in
  /// 11/600 type ringed 2px in [ring] (the surface under it), hung off the
  /// prototype's 49x29 tab icon; a dot is a plain 8px mark. The rail and the
  /// bottom bar share it.
  static Widget flareBadged(
    BuildContext context,
    FlareNavigationItem item,
    double size, {
    required Color ring,
  }) {
    final colors = FlareColors.of(context);
    final icon = FlareIcon.themed(item.icon, size: size);
    final badge = item.badge;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        Positioned.fill(
          child: FlareContentTransition(
            changeKey: badge == null ? null : item.id,
            child: badge == null
                ? const SizedBox.shrink()
                : _badge(colors, badge, ring),
          ),
        ),
      ],
    );
  }

  static Widget _badge(
    FlareColors colors,
    FlareNavigationBadge badge,
    Color ring,
  ) {
    const icon = SizedBox.expand();
    final fill = badge.kind == FlareNavigationBadgeKind.mention
        ? colors.important
        : colors.errorText;
    final text = switch (badge.kind) {
      FlareNavigationBadgeKind.count => flareCountBadgeText(
        badge.count,
        more: badge.more,
      ),
      FlareNavigationBadgeKind.mention => badge.label ?? '@',
      FlareNavigationBadgeKind.dot => null,
    };
    if (text == null) {
      return Badge(smallSize: 8, backgroundColor: fill, child: icon);
    }
    // The ring is the badge's own fill; the red pill sits inside it.
    return Badge(
      backgroundColor: ring,
      largeSize: 20,
      padding: const EdgeInsets.all(2),
      offset: const Offset(-6.5, -7.5),
      label: Container(
        constraints: const BoxConstraints(minWidth: 16),
        height: 16,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: colors.messageOutgoingForeground,
            fontSize: FlareSizes.fontSizeXs,
            fontWeight: FontWeight.w600,
            height: 1,
          ),
        ),
      ),
      child: icon,
    );
  }

  Widget _destination(
    BuildContext context,
    FlareNavigationItem item,
    double t,
  ) {
    final colors = FlareColors.of(context);
    final active = item.id == activeId;
    final foreground = Color.lerp(colors.textSecondary, colors.primaryText, t)!;
    final background = Color.lerp(colors.bgSecondary, colors.bgSelected, t)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: FlareSizes.spacingXs),
      child: Semantics(
        selected: active,
        button: true,
        label: _navigationLabel(item),
        enabled: !item.disabled,
        onTap: item.disabled ? null : () => onNavigate?.call(item.id),
        excludeSemantics: true,
        child: _RailTip(
          message: item.label,
          child: Material(
            color: background,
            animationDuration: Duration.zero,
            borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
            child: InkWell(
              focusNode: targets.focus[item.id],
              borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
              onTap: item.disabled ? null : () => onNavigate?.call(item.id),
              child: SizedBox(
                width: FlareSizes.navigationRailWidth - FlareSizes.spacingSm,
                height: 60,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconTheme(
                      data: IconThemeData(color: foreground),
                      child: flareBadged(
                        context,
                        item,
                        FlareSizes.iconSizeLg,
                        ring: background,
                      ),
                    ),
                    const SizedBox(height: 3),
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
                              : FontWeight.w500,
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

  /// A 48 key, radius 12: the ＋ (a brand circle) or the search glyph. While
  /// what it opened is open it sits on the tertiary surface.
  Widget _key(
    BuildContext context,
    FlareNavigationItem item, {
    required Widget glyph,
    required VoidCallback onPressed,
    FocusNode? focusNode,
    bool open = false,
  }) => Semantics(
    button: true,
    label: item.accessibilityLabel ?? item.label,
    child: _RailTip(
      message: item.label,
      child: Material(
        color: open ? FlareColors.of(context).bgTertiary : Colors.transparent,
        borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
        child: InkWell(
          focusNode: focusNode,
          borderRadius: BorderRadius.circular(FlareSizes.radiusCard),
          hoverColor: FlareColors.of(context).bgTertiary,
          onTap: item.disabled ? null : onPressed,
          child: SizedBox.square(
            dimension: FlareSizes.touchTarget,
            child: Center(child: glyph),
          ),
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
    Widget key(BuildContext context, VoidCallback open) => _key(
      context,
      item,
      focusNode: menu.isEmpty ? newActionFocusNode : null,
      glyph: Container(
        width: FlareSizes.navigationRailNewSize,
        height: FlareSizes.navigationRailNewSize,
        decoration: BoxDecoration(
          color: colors.primary,
          shape: BoxShape.circle,
        ),
        child: FlareIcon.themed(
          item.icon,
          size: FlareSizes.iconSizeMd,
          color: Colors.white,
        ),
      ),
      open: FlareActionMenu.isOpenOf(context),
      onPressed: open,
    );
    if (menu.isEmpty || item.disabled) {
      return key(context, () => onNavigate?.call(item.id));
    }
    return FlareActionMenu.rail(
      label: item.accessibilityLabel ?? item.label,
      items: menu,
      triggerFocus: newActionFocusNode,
      onSelected: (id) => onNavigate?.call(id),
      builder: key,
    );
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
              FlareSizes.spacing2md,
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
                  // Keys 6 apart; the avatar keeps 5 more under it.
                  if (identity != null) const SizedBox(height: 5),
                  if (newAction != null) ...[
                    const SizedBox(height: FlareSizes.spacing2xs),
                    _new(context, newAction),
                  ],
                  if (searchAction != null) ...[
                    const SizedBox(height: FlareSizes.spacing2xs),
                    _key(
                      context,
                      searchAction,
                      glyph: FlareIcon.themed(
                        searchAction.icon,
                        size: FlareSizes.iconSizeLg,
                        color: colors.textSecondary,
                      ),
                      focusNode: targets.searchFocus,
                      onPressed: () {
                        targets.searchFocus.requestFocus();
                        onNavigate?.call(searchAction.id);
                      },
                    ),
                  ],
                  const SizedBox(height: FlareSizes.spacing2sm),
                  SizedBox(
                    width: FlareSizes.navigationRailDividerWidth,
                    height: 1,
                    // The prototype mixes 12% of the secondary ink into the line.
                    child: ColoredBox(
                      color: Color.alphaBlend(
                        colors.textSecondary.withValues(alpha: .12),
                        colors.borderPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                ],
                for (final group in groups)
                  for (final item in group.items)
                    if (item.visible)
                      targets.entry(
                        item,
                        item.id == activeId,
                        (t) => _destination(context, item, t),
                      ),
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
        // A 48 key around the 44 picture and its hairline ring.
        child: SizedBox.square(
          dimension: FlareSizes.touchTarget,
          child: Center(
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: FlareColors.of(
                    context,
                  ).textPrimary.withValues(alpha: .05),
                ),
              ),
              child: ExcludeSemantics(
                child: FlareAvatar(
                  userId: identity.userId,
                  displayName: identity.displayName,
                  avatarUrl: identity.avatarUrl,
                  localPath: identity.avatarLocalPath,
                  size: FlareSizes.avatarSize,
                ),
              ),
            ),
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
