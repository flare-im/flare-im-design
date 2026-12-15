import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/directory_data.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_icon.dart';
import 'flare_action_menu.dart';
import 'flare_button.dart';
import 'flare_overlay.dart' show flareReduceMotion;

/// Visual weight of a [FlareIconButton]. [solid] is the brand circle with a
/// white glyph (the phone header's ＋ at [FlareSizes.componentHeaderNewSize]).
enum FlareIconButtonVariant { plain, tinted, solid }

/// Page header keys use 24 glyphs in 48 squares on phones and 20 glyphs
/// in 38 × 36 keys on wide layouts.
/// [muted] keeps the secondary glyph colour (a filter bar's key).
class FlareHeaderIconScope extends InheritedWidget {
  const FlareHeaderIconScope({
    super.key,
    this.muted = false,
    required super.child,
  });

  final bool muted;

  static FlareHeaderIconScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlareHeaderIconScope>();

  static bool phoneWidth(BuildContext context) =>
      (MediaQuery.maybeSizeOf(context)?.width ?? double.infinity) <
      FlareSizes.navigationRailMinWidth;

  @override
  bool updateShouldNotify(FlareHeaderIconScope oldWidget) =>
      muted != oldWidget.muted;
}

/// A square/circular icon-only button — three [FlareIconButtonVariant]s, three
/// [FlareControlSize]s and an [active] toggle look. Custom-built from Flare
/// tokens. Spec: General/IconButton.
class FlareIconButton extends StatefulWidget {
  const FlareIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    this.size = FlareControlSize.md,
    this.variant = FlareIconButtonVariant.plain,
    this.square = false,
    this.disabled = false,
    this.active = false,
    this.onPressed,
    this.tintColor,
    this.backgroundColor,
    this.customSize,
    this.dot = false,
    this.toggled,
  });

  /// A toggle key's state for the screen reader (`aria-pressed`): null for
  /// a plain key.
  final bool? toggled;

  /// A small attention dot on the glyph's corner (something unread behind it;
  /// the Vue kit's `dot`). The host names it in [semanticLabel].
  final bool dot;

  /// A semantic icon name from [flareIconNames]; an unknown name draws the
  /// registry fallback and warns on the debug console.
  final String icon;
  final String semanticLabel;
  final FlareControlSize size;
  final FlareIconButtonVariant variant;

  /// Square (radiusMd) instead of the default circle.
  final bool square;
  final bool disabled;

  /// Toggle-active look (e.g. a selected filter).
  final bool active;
  final VoidCallback? onPressed;

  /// Foreground/icon color override. Wins over the variant/active/hover-derived
  /// foreground (including hover) when non-null.
  final Color? tintColor;

  /// Background color override. Wins over the variant/active/hover-derived
  /// background when non-null.
  final Color? backgroundColor;

  /// Explicit side length (logical px). When set, the button side = customSize
  /// and the glyph size = round(customSize * 0.46) (0.625 for [FlareIconButtonVariant.solid]). When null, the sm/md/lg
  /// bucket is used unchanged.
  final double? customSize;

  @override
  State<FlareIconButton> createState() => _FlareIconButtonState();
}

class _FlareIconButtonState extends State<FlareIconButton> {
  bool _hovering = false;
  bool _pressed = false;

  bool get _off => widget.disabled || widget.onPressed == null;

  @override
  void didUpdateWidget(FlareIconButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A button that turns off mid-press never hears tap-up.
    if (_off) _pressed = false;
  }

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  double get _side =>
      widget.customSize ??
      switch (widget.size) {
        FlareControlSize.sm => FlareSizes.componentIconButtonSideSm,
        FlareControlSize.md => FlareSizes.componentIconButtonSideMd,
        FlareControlSize.lg => FlareSizes.componentIconButtonSideLg,
      };

  // A solid circle carries a larger glyph outside phone headers.
  double get _glyph => widget.customSize != null
      ? (widget.customSize! *
                (widget.variant == FlareIconButtonVariant.solid ? .625 : .46))
            .roundToDouble()
      : switch (widget.size) {
          FlareControlSize.sm => FlareSizes.componentIconButtonGlyphSm,
          FlareControlSize.md => FlareSizes.componentIconButtonGlyphMd,
          FlareControlSize.lg => FlareSizes.componentIconButtonGlyphLg,
        };

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final phone = FlareHeaderIconScope.phoneWidth(context);
    final solid = widget.variant == FlareIconButtonVariant.solid;
    final scope = FlareHeaderIconScope.maybeOf(context);
    // Custom discs (new chat and media viewers) keep their own shape.
    final header = scope != null && !solid && widget.customSize == null;
    final phoneHeader =
        scope != null && !scope.muted && flarePhoneControls(context);
    final glyph = phoneHeader
        ? FlareSizes.iconSizeLg
        : header
        ? FlareSizes.iconSizeMd
        : phone && !solid
        ? math.max(_glyph, FlareSizes.iconSizeMd)
        : _glyph;
    final box = !header
        ? Size.square(_side)
        : phone
        ? Size.square(
            phoneHeader ? FlareSizes.touchTarget : FlareSizes.touchTargetMin,
          )
        : const Size(
            FlareSizes.componentIconButtonSideMd,
            FlareSizes.controlHeightMd,
          );
    final hit = header ? box : const Size.square(FlareSizes.touchTarget);
    final reduceMotion = flareReduceMotion(context);
    final off = widget.disabled;
    final hover = _hovering && !off;
    // §12.10: pressed shrinks to FlareButton.pressScale (not under reduced
    // motion) and takes the pressed colour: primaryActive, else bgHover.
    final pressed = _pressed && !_off;
    final still = reduceMotion || _off;
    final duration = still || pressed ? Duration.zero : FlareMotion.fast;

    Color background = Colors.transparent;
    Color foreground = header && !scope.muted
        ? colors.textPrimary
        : colors.textSecondary;

    switch (widget.variant) {
      case FlareIconButtonVariant.plain:
        if (pressed || hover) {
          background = pressed ? colors.bgHover : colors.bgSecondary;
          foreground = colors.textPrimary;
        }
      case FlareIconButtonVariant.tinted:
        background = pressed
            ? colors.bgHover
            : hover
            ? colors.bgSelected
            : colors.bgSecondary;
        foreground = pressed || hover
            ? colors.primaryText
            : colors.textSecondary;
      case FlareIconButtonVariant.solid:
        background = pressed
            ? colors.primaryActive
            : hover
            ? colors.primaryHover
            : colors.primary;
        foreground = Colors.white;
    }

    // Active also while the menu this button opens is open; a solid circle keeps its brand fill.
    if (widget.variant != FlareIconButtonVariant.solid &&
        (widget.active || FlareActionMenu.isOpenOf(context))) {
      background = colors.bgSelected;
      foreground = colors.primaryText;
    }

    // Explicit overrides win over any variant/active/hover-derived color.
    if (widget.backgroundColor != null) background = widget.backgroundColor!;
    if (widget.tintColor != null) foreground = widget.tintColor!;

    return _target(
      hit,
      AnimatedScale(
        key: ValueKey(still),
        scale: pressed && !reduceMotion ? FlareButton.pressScale : 1,
        duration: duration,
        curve: FlareMotion.fastCurve,
        child: AnimatedContainer(
          duration: duration,
          curve: FlareMotion.fastCurve,
          width: box.width,
          height: box.height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            boxShadow: solid && FlareActionMenu.isOpenOf(context)
                ? [
                    BoxShadow(
                      color: colors.bgSelected,
                      spreadRadius: FlareSizes.spacingXs,
                    ),
                  ]
                : null,
            borderRadius: widget.square || header
                ? BorderRadius.circular(FlareSizes.radiusMd)
                : BorderRadius.circular(FlareSizes.radiusFull),
          ),
          child: _icon(glyph, foreground, colors),
        ),
      ),
    );
  }

  Widget _icon(double glyph, Color foreground, FlareColors colors) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        FlareIcon.themed(widget.icon, size: glyph, color: foreground),
        if (widget.dot)
          PositionedDirectional(
            top: -1,
            end: -1,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: colors.error,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _target(Size hit, Widget child) {
    final off = widget.disabled;
    return Opacity(
      opacity: off ? 0.45 : 1,
      child: Semantics(
        // Its own node: a lone key in a header would otherwise fold into the
        // surrounding container and read as one button with the page's words.
        container: true,
        label: widget.semanticLabel,
        button: true,
        toggled: widget.toggled,
        // enabled 必须写上,而且判据不能只看 disabled:onPressed 为 null 的那些同样点不动。
        // 少了它,一颗停用的图标按钮会被念成一颗普通按钮 —— 用户点下去什么也没发生,
        // 而唯一的提示是 0.45 的淡化,读屏用户看不见。文字按钮那边一直是对的
        // (flare_button.dart: `Semantics(button: true, enabled: !off)`)。
        enabled: !off && widget.onPressed != null,
        child: MouseRegion(
          cursor: off ? SystemMouseCursors.basic : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovering = true),
          onExit: (_) => setState(() => _hovering = false),
          // 裸 GestureDetector 默认 deferToChild,命中区就等于那个 30/38/46 的圆盘 ——
          // 低于 iOS 的 44 与 Android 的 48,而且 Flutter 不像 Material 那样自带
          // MaterialTapTargetSize 兜底。同一个包里的 icon_control.dart 早就写对了:
          // opaque + ConstrainedBox(touchTarget) + Align,圆盘居中不动、命中区撑满。
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: off ? null : widget.onPressed,
            onTapDown: _off ? null : (_) => _press(true),
            onTapUp: _off ? null : (_) => _press(false),
            onTapCancel: _off ? null : () => _press(false),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: hit.width,
                minHeight: hit.height,
              ),
              // 因子 1：按钮只有「圆盘或触达区，取大者」那么大。不写因子的 Center 会撑满父级给的
              // 宽松约束 —— 放进 Positioned(top: 0, bottom: 0) 里（图片预览两侧的翻页键）就成了
              // 一整条不透明的命中区，盖住同一侧的关闭键，点「关闭」变成翻页。
              child: Center(widthFactor: 1, heightFactor: 1, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
