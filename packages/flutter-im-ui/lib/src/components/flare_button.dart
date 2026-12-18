import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/directory_data.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_icon.dart';
import 'auth_scope.dart';
import 'flare_hit_slop.dart';
import 'flare_icon_button.dart' show FlareHeaderIconScope;
import 'flare_overlay.dart' show flareReduceMotion;

enum FlareButtonAppearance { standard, text }

/// Draws the [FlareButton]s under it as an empty or failure state's action
/// (R3): at least [FlareSizes.componentActionMinWidth] wide, 44 high, 28 side
/// padding, radius md, 16/500. FlareEmptyState puts its actions under it.
/// Internal: hidden from the package exports.
class FlareStateActionScope extends InheritedWidget {
  const FlareStateActionScope({super.key, required super.child});

  static bool active(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareStateActionScope>() !=
      null;

  @override
  bool updateShouldNotify(FlareStateActionScope oldWidget) => false;
}

/// A general-purpose pill action button with five [FlareButtonVariant]s and
/// three [FlareControlSize]s. Custom-built from Flare tokens (not a Material
/// button). Spec: General/Button.
class FlareButton extends StatefulWidget {
  const FlareButton({
    super.key,
    this.label,
    this.variant = FlareButtonVariant.primary,
    this.size = FlareControlSize.md,
    this.appearance = FlareButtonAppearance.standard,
    this.loading = false,
    this.disabled = false,
    this.block = false,
    this.icon,
    this.onPressed,
    this.child,
    this.contentPadding,
    this.maintainTouchTarget = false,
  });

  final String? label;
  final FlareButtonVariant variant;
  final FlareControlSize size;
  final FlareButtonAppearance appearance;
  final bool loading;
  final bool disabled;
  final bool block;

  /// A semantic icon name from [flareIconNames], drawn before the label.
  final String? icon;
  final VoidCallback? onPressed;
  final Widget? child;

  /// Override inner spacing for composed controls such as compact action tiles.
  final EdgeInsetsGeometry? contentPadding;

  /// Keep a full touch target even when the visible button is compact.
  final bool maintainTouchTarget;

  /// How far a pressed key shrinks (§7, §12.10); none under reduced motion,
  /// where only the colour changes.
  static const double pressScale = FlareSizes.componentPressScale;

  @override
  State<FlareButton> createState() => _FlareButtonState();
}

class _FlareButtonState extends State<FlareButton> {
  bool _hovering = false;
  bool _focused = false;
  bool _pressed = false;
  bool _stateAction = false;
  bool _auth = false;
  bool _codeAction = false;

  bool get _authSubmit =>
      _auth &&
      widget.block &&
      widget.variant == FlareButtonVariant.primary &&
      !_textAction;
  bool get _textAction => widget.appearance == FlareButtonAppearance.text;

  /// A text key in a page header (`FlareHeaderIconScope`) is the prototype's
  /// `.link` (R5): 15/500 brand words, 10 side padding, radius md, 48 high on
  /// a phone with its 24 glyph, 36 high and words only wider.
  bool _headerLink = false;
  bool _phone = false;

  bool get _off =>
      widget.disabled || widget.loading || widget.onPressed == null;

  @override
  void didUpdateWidget(FlareButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A key that turns off mid-press (it starts loading) never hears tap-up.
    if (_off) _pressed = false;
  }

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  double get _height => _stateAction
      ? FlareSizes.controlHeightLg
      : switch (widget.size) {
          FlareControlSize.sm => FlareSizes.controlHeightSm,
          FlareControlSize.md => FlareSizes.controlHeightMd,
          FlareControlSize.lg => FlareSizes.controlHeightLg,
        };

  double get _hPad => _stateAction
      ? FlareSizes.spacingXl + FlareSizes.spacingSm
      : switch (widget.size) {
          FlareControlSize.sm => FlareSizes.controlPadXSm,
          FlareControlSize.md =>
            widget.variant == FlareButtonVariant.text
                ? FlareSizes.spacingSm
                : FlareSizes.controlPadXMd,
          FlareControlSize.lg => FlareSizes.controlPadXLg,
        };

  double get _fontSize => _authSubmit
      ? FlareAuthScope.inputSize
      : _codeAction
      ? FlareSizes.fontSizeLg
      : _headerLink || _auth && _textAction
      ? FlareSizes.fontSizeXl
      : _stateAction
      ? FlareSizes.fontSize2xl
      : switch (widget.size) {
          FlareControlSize.sm => FlareSizes.fontSizeMd,
          FlareControlSize.md => FlareSizes.fontSizeLg,
          FlareControlSize.lg => FlareSizes.fontSizeXl,
        };

  FontWeight get _weight =>
      _stateAction || _headerLink ? FontWeight.w500 : FontWeight.w600;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    _stateAction = FlareStateActionScope.active(context);
    _phone = FlareHeaderIconScope.phoneWidth(context);
    _headerLink =
        widget.appearance == FlareButtonAppearance.text &&
        FlareHeaderIconScope.maybeOf(context) != null;
    _auth = FlareAuthScope.maybeOf(context) != null;
    _codeAction = _auth && FlareAuthInputAction.active(context);
    final reduceMotion = flareReduceMotion(context);
    final focusTint =
        _textAction &&
        (widget.label != null || widget.child != null) &&
        _focused &&
        !_off;
    final focusBorder =
        _focused &&
        !_off &&
        (_auth || !focusTint || MediaQuery.highContrastOf(context));
    final (background, foreground, border) = _colors(colors);
    final row = _content(foreground, focusTint, reduceMotion);
    final target = _target(
      row,
      reduceMotion: reduceMotion,
      background: focusTint ? foreground.withValues(alpha: .1) : background,
      border: focusBorder ? colors.borderSelected : border,
      focusBorder: focusBorder,
    );
    return _activation(target);
  }

  (Color, Color, Color) _colors(FlareColors colors) {
    final off = _off;
    if (_authSubmit && off && !widget.loading) {
      return (colors.authDisabled, colors.authOnDisabled, Colors.transparent);
    }
    final hover = _hovering && !off;
    // §12.10: pressed takes the pressed colour (primaryActive, errorActive;
    // bgHover for the quieter keys) over the hover one.
    final pressed = _pressed && !off;

    late Color background;
    late Color foreground;
    Color borderColor = Colors.transparent;
    switch (widget.variant) {
      case FlareButtonVariant.primary:
        background = pressed
            ? colors.primaryActive
            : hover
            ? colors.primaryHover
            : colors.primary;
        foreground = Colors.white;
      case FlareButtonVariant.secondary:
        background = pressed
            ? colors.bgHover
            : hover
            ? colors.bgSelected
            : colors.bgSecondary;
        foreground = colors.textPrimary;
        borderColor = hover ? colors.primary : colors.borderPrimary;
      case FlareButtonVariant.tonal:
        background = Color.alphaBlend(
          colors.primary.withValues(alpha: pressed || hover ? .20 : .12),
          colors.bgPrimary,
        );
        foreground = colors.primaryText;
      case FlareButtonVariant.ghost:
        background = pressed
            ? colors.bgHover
            : hover
            ? colors.bgSelected
            : Colors.transparent;
        // 文字取 primaryText:暗色下 primary 是 #7047D6(2.66:1,AA 正文要 4.5),
        // primaryText 才提亮成 #A78BFA(5.77:1)。描边保持 primary —— 描边是填充。
        foreground = colors.primaryText;
        borderColor = colors.primary.withValues(alpha: 0.4);
      case FlareButtonVariant.danger:
        background = pressed
            ? colors.errorActive
            : hover
            ? colors.errorHover
            : colors.error;
        foreground = Colors.white;
      case FlareButtonVariant.text:
        background = pressed
            ? colors.bgHover
            : hover
            ? colors.bgSecondary
            : Colors.transparent;
        foreground = colors.primaryText;
      case FlareButtonVariant.quiet:
        background = pressed
            ? colors.bgHover
            : hover
            ? colors.bgSecondary
            : Colors.transparent;
        foreground = hover || pressed
            ? colors.textPrimary
            : colors.textSecondary;
    }

    if (_textAction) {
      background = Colors.transparent;
      borderColor = Colors.transparent;
      foreground = switch (widget.variant) {
        FlareButtonVariant.primary ||
        FlareButtonVariant.text ||
        FlareButtonVariant.ghost => colors.primaryText,
        FlareButtonVariant.danger => colors.errorText,
        _ => colors.textSecondary,
      };
    }

    return (background, foreground, borderColor);
  }

  Widget _content(Color foreground, bool focusTint, bool reduceMotion) {
    final icon = _headerLink && !_phone ? null : widget.icon;
    final style = TextStyle(
      color: foreground,
      fontSize: _fontSize,
      height: _auth ? 1.4 : null,
      letterSpacing: _auth ? 0 : null,
      fontWeight: focusTint ? FontWeight.w700 : _weight,
      decoration: _textAction ? TextDecoration.none : null,
    );
    final label = widget.child == null
        ? Text(widget.label ?? '', style: style)
        : DefaultTextStyle.merge(
            // Keep custom content mounted when the motion surface resets.
            key: GlobalObjectKey(this),
            style: style,
            child: IconTheme.merge(
              data: IconThemeData(color: foreground),
              child: widget.child!,
            ),
          );
    // Both inline and block labels respect a bounded parent's width. Loose flex
    // also retains intrinsic sizing inside an unconstrained inline Row.
    return Row(
      mainAxisSize: widget.block ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox.square(
            dimension: FlareSizes.iconSizeSm,
            child: ExcludeSemantics(
              child: CircularProgressIndicator(
                value: reduceMotion ? .75 : null,
                strokeWidth: 2,
                color: foreground,
              ),
            ),
          )
        else if (icon != null)
          FlareIcon.themed(
            icon,
            size: _headerLink ? flareControlIconSize(context) : _fontSize + 4,
            color: foreground,
          ),
        if ((widget.loading || icon != null) &&
            (widget.label != null || widget.child != null))
          SizedBox(width: _headerLink ? 7 : FlareSizes.spacing2xs),
        if (widget.label != null || widget.child != null)
          Flexible(child: label),
      ],
    );
  }

  Widget _target(
    Widget row, {
    required bool reduceMotion,
    required Color background,
    required Color border,
    required bool focusBorder,
  }) {
    final off = _off;
    final pressed = _pressed && !off;
    final still = reduceMotion || off;
    final duration = still || pressed ? Duration.zero : FlareMotion.fast;
    final target = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: off ? null : widget.onPressed,
      onTapDown: off ? null : (_) => _press(true),
      onTapUp: off ? null : (_) => _press(false),
      onTapCancel: off ? null : () => _press(false),
      // The width is not animated: a block key and a sized one cannot tween
      // (finite and unbounded constraints), and a layout change may flip it.
      child: AnimatedScale(
        // A duration change alone does not stop an in-flight release.
        key: ValueKey(still),
        scale: pressed && !reduceMotion ? FlareButton.pressScale : 1,
        duration: duration,
        curve: FlareMotion.fastCurve,
        child: AnimatedContainer(
          duration: duration,
          curve: FlareMotion.fastCurve,
          constraints: BoxConstraints(
            minHeight: _authSubmit
                ? FlareAuthScope.controlHeight
                : _headerLink
                ? (_phone
                      ? (flarePhoneControls(context)
                            ? FlareSizes.touchTarget
                            : FlareSizes.touchTargetMin)
                      : FlareSizes.controlHeightMd)
                : widget.appearance == FlareButtonAppearance.text
                ? FlareSizes.touchTarget
                : _height,
            minWidth: _codeAction
                ? 90
                : _headerLink
                ? 0
                : widget.appearance == FlareButtonAppearance.text
                ? FlareSizes.touchTarget
                : _stateAction
                ? FlareSizes.componentActionMinWidth
                : 0,
          ),
          padding:
              widget.contentPadding ??
              EdgeInsets.symmetric(
                horizontal: _headerLink || _codeAction
                    ? FlareSizes.spacing2sm
                    : _auth && _textAction
                    ? 5
                    : _textAction
                    ? 0
                    : _hPad,
                vertical: _authSubmit ? 11 : FlareSizes.spacing2xs,
              ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: _authSubmit
                ? BorderRadius.circular(FlareSizes.radiusCard)
                : !_stateAction && !_headerLink
                ? BorderRadius.circular(FlareSizes.radiusLg)
                : BorderRadius.circular(FlareSizes.radiusMd),
            border: Border.all(color: border, width: focusBorder ? 2 : 1),
          ),
          child: row,
        ),
      ),
    );
    return widget.block
        ? SizedBox(width: double.infinity, child: target)
        : target;
  }

  Widget _activation(Widget sized) {
    final off = _off;
    return Semantics(
      button: true,
      liveRegion: _auth && widget.loading,
      enabled: !off,
      child: FocusableActionDetector(
        enabled: !off,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (!off) widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: Opacity(
          opacity: !_authSubmit && (widget.disabled || widget.onPressed == null)
              ? FlareOpacity.disabled
              : 1,
          child: MouseRegion(
            cursor: off ? SystemMouseCursors.basic : SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovering = true),
            onExit: (_) => setState(() => _hovering = false),
            child: widget.maintainTouchTarget
                ? FlareHitSlop(minSize: FlareSizes.touchTargetMin, child: sized)
                : sized,
          ),
        ),
      ),
    );
  }
}
