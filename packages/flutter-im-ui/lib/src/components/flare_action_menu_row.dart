part of 'flare_action_menu.dart';

class _ActionMenuRow extends StatefulWidget {
  const _ActionMenuRow({
    super.key,
    required this.item,
    required this.focusNode,
    required this.autofocus,
    required this.iconColumn,
    required this.sheet,
    required this.touch,
    required this.style,
    required this.showFocus,
    required this.sliding,
    required this.aimed,
    required this.onSelect,
  });

  final FlareActionItem item;
  final FocusNode focusNode;
  final bool autofocus;

  /// Some item in the menu has a glyph: keep the column so labels line up.
  final bool iconColumn;
  final bool sheet;
  final bool touch;
  final FlareActionMenuStyle style;

  /// The keyboard is in use: a focused row draws its ring.
  final bool showFocus;
  final bool sliding;
  final bool aimed;
  final VoidCallback onSelect;

  @override
  State<_ActionMenuRow> createState() => _ActionMenuRowState();
}

class _ActionMenuRowState extends State<_ActionMenuRow> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  bool get _launcher =>
      !widget.sheet && widget.style == FlareActionMenuStyle.launcher;
  bool get _contextMenu =>
      !widget.sheet && widget.style == FlareActionMenuStyle.context;
  bool get _tinted =>
      _launcher &&
      widget.item.enabled &&
      (widget.sliding
          ? widget.aimed
          : _hovered || _pressed || (_focused && widget.showFocus));

  Color _ink(FlareColors colors, {bool icon = false}) {
    if (!widget.item.enabled) return colors.textDisabled;
    if (widget.item.danger) return colors.errorText;
    if (_tinted) return colors.primaryText;
    if (_launcher) return icon ? colors.menuIcon : colors.menuText;
    return icon && !widget.sheet ? colors.textSecondary : colors.textPrimary;
  }

  String? get _reason =>
      widget.item.enabled || (widget.item.disabledReason?.isEmpty ?? true)
      ? null
      : widget.item.disabledReason;
  String? get _badge =>
      (widget.item.badge?.isEmpty ?? true) ? null : widget.item.badge;

  Widget _content(FlareColors colors) {
    final item = widget.item;
    final enabled = item.enabled;
    final sheet = widget.sheet;
    final contextMenu = _contextMenu;
    final launcher = widget.style == FlareActionMenuStyle.launcher;
    final foreground = _ink(colors);
    final iconColor = _ink(colors, icon: true);
    final glyphSize = contextMenu
        ? FlareSizes.iconSizeSm
        : FlareSizes.iconSizeMd;
    final gap = sheet
        ? 9.0
        : contextMenu
        ? FlareSizes.spacing2sm
        : launcher
        ? FlareSizes.spacingMd
        : FlareSizes.spacingSm;
    final launcherGlyph = _launcher ? flareLauncherIcon(item.icon) : null;
    final name = flareActionIcon(item.icon);
    final reason = _reason;
    final badge = _badge;
    return Row(
      children: [
        if (widget.iconColumn) ...[
          SizedBox(
            width: glyphSize,
            child: launcherGlyph != null
                ? Icon(launcherGlyph, size: glyphSize, color: iconColor)
                : name == null
                ? null
                : FlareIcon(name, size: glyphSize, color: iconColor),
          ),
          SizedBox(width: gap),
        ],
        Expanded(
          child: _menuLabel(
            context,
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: sheet
                        ? FlareSizes.fontSize2xl
                        : _launcher && widget.touch
                        ? 17
                        : FlareSizes.fontSizeLg,
                    fontWeight: _launcher ? FontWeight.w400 : null,
                    height: _launcher ? 1.4 : null,
                  ),
                ),
                if (reason != null)
                  Text(
                    reason,
                    style: TextStyle(
                      color: colors.textTertiary,
                      fontSize: FlareSizes.fontSizeSm,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: FlareSizes.spacingSm),
          _menuLabel(
            context,
            Text(
              badge,
              style: TextStyle(
                color: enabled ? colors.textTertiary : colors.textDisabled,
                fontSize: FlareSizes.fontSizeSm,
              ),
            ),
          ),
        ],
        if (item.pressed == true) ...[
          const SizedBox(width: FlareSizes.spacingSm),
          Icon(
            Icons.check_rounded,
            size: FlareSizes.iconSizeMd,
            // A sheet's check is quiet (D9); an anchored menu keeps the brand.
            color: sheet ? colors.textSecondary : colors.primaryText,
          ),
        ],
        if (item.submenu) ...[
          const SizedBox(width: FlareSizes.spacingSm),
          Icon(
            flareIconGlyph('chevron-right'),
            size: FlareSizes.iconSizeMd,
            color: iconColor,
          ),
        ] else if (sheet && launcher) ...[
          // A ＋ sheet row leads somewhere: the row's chevron says so.
          const SizedBox(width: FlareSizes.spacingSm),
          Icon(
            flareIconGlyph('chevron-right'),
            size: FlareSizes.iconSizeSm,
            color: colors.textSecondary,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final enabled = item.enabled;
    final reason = _reason;
    final name = item.accessibilityLabel ?? item.label;
    return MergeSemantics(
      child: Semantics(
        role: item.pressed == null
            ? SemanticsRole.menuItem
            : SemanticsRole.menuItemCheckbox,
        button: true,
        enabled: enabled,
        checked: item.pressed,
        label: reason == null ? name : '$name\n$reason',
        value: _badge,
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          enabled: enabled,
          mouseCursor: enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.forbidden,
          onShowHoverHighlight: (value) => setState(() => _hovered = value),
          onShowFocusHighlight: (value) => setState(() => _focused = value),
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onSelect();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? widget.onSelect : null,
            onTapDown: enabled ? (_) => _press(true) : null,
            onTapUp: enabled ? (_) => _press(false) : null,
            onTapCancel: enabled ? () => _press(false) : null,
            child: ExcludeSemantics(child: _surface(FlareColors.of(context))),
          ),
        ),
      ),
    );
  }

  Widget _surface(FlareColors colors) {
    final ring = !_launcher && _focused && widget.showFocus;
    final active =
        !widget.sliding && widget.item.enabled && (_hovered || _pressed);
    final height = widget.sheet
        ? FlareSizes.componentListRowMinHeight
        : widget.touch
        ? FlareSizes.touchTarget
        : _contextMenu
        ? 33.0
        : _launcher
        ? 42.0
        : FlareSizes.touchTargetMin;
    final padding = widget.sheet
        ? const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: FlareSizes.spacingMd,
          )
        : _contextMenu
        ? const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacing2sm,
            vertical: 5,
          )
        : _launcher
        ? const EdgeInsets.symmetric(horizontal: 13, vertical: 7)
        : const EdgeInsets.symmetric(
            horizontal: FlareSizes.spacingMd,
            vertical: FlareSizes.spacingXs,
          );
    Widget child = Padding(padding: padding, child: _content(colors));
    if (_tinted) {
      child = Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          child,
          PositionedDirectional(
            start: 0,
            width: 3,
            height: FlareSizes.iconSizeMd,
            child: VerticalDivider(
              width: 3,
              thickness: 3,
              color: _ink(colors),
              radius: BorderRadius.circular(FlareSizes.radiusFull),
            ),
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _tinted
              ? colors.bgSelected
              : active
              ? colors.bgHover
              : null,
          borderRadius: widget.sheet
              ? null
              : BorderRadius.circular(FlareSizes.radiusMd),
          border: ring
              ? Border.all(color: colors.borderSelected, width: 2)
              : null,
        ),
        child: child,
      ),
    );
  }
}

class _ActionMenuSeparator extends StatelessWidget {
  const _ActionMenuSeparator({required this.sheet, required this.style});

  final bool sheet;
  final FlareActionMenuStyle style;

  @override
  Widget build(BuildContext context) {
    // A context menu's sections meet at a full-width rule (D2).
    final edge = sheet
        ? 18.0
        : style == FlareActionMenuStyle.context
        ? 0.0
        : FlareSizes.spacingSm;
    final launcher = !sheet && style == FlareActionMenuStyle.launcher;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: launcher ? 3 : FlareSizes.spacingXs,
        horizontal: launcher ? 10 : edge,
      ),
      child: SizedBox(
        height: 1,
        child: ColoredBox(color: FlareColors.of(context).borderPrimary),
      ),
    );
  }
}

/// An anchored panel's shadow. In light the prototype's own: the message menu
/// (`.ux-context`) and the ＋ menu (`.quickPalette`); dark keeps the theme's
/// raised shadow.
List<BoxShadow> _menuShadow(
  FlareActionMenuStyle style,
  Brightness brightness,
  bool touch,
) {
  if (touch && style == FlareActionMenuStyle.launcher) {
    return brightness == Brightness.dark
        ? const [
            BoxShadow(
              color: Color(0x66000000),
              offset: Offset(0, 8),
              blurRadius: 30,
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x2618132C),
              offset: Offset(0, 6),
              blurRadius: 26,
              spreadRadius: -5,
            ),
            BoxShadow(
              color: Color(0x0A18132C),
              offset: Offset(0, 2),
              blurRadius: 6,
            ),
          ];
  }
  final shadows = FlareShadows.of(brightness);
  if (brightness == Brightness.dark) return shadows.md;
  return switch (style) {
    FlareActionMenuStyle.context => const [
      BoxShadow(color: Color(0x17111326), offset: Offset(0, 6), blurRadius: 24),
      BoxShadow(color: Color(0x0A111326), offset: Offset(0, 1), blurRadius: 4),
    ],
    FlareActionMenuStyle.launcher => const [
      BoxShadow(
        color: Color(0x331C1A32),
        offset: Offset(0, 12),
        blurRadius: 42,
        spreadRadius: -10,
      ),
      BoxShadow(color: Color(0x0A181427), offset: Offset(0, 2), blurRadius: 8),
    ],
    FlareActionMenuStyle.standard => shadows.lg,
  };
}
