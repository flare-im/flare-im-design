import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon_button.dart';
import 'flare_section_title.dart';
import 'flare_shell_scope.dart';

/// Page surface for [FlareScreen] — mirrors the Vue contract.
enum FlareScreenSurface { canvas, surface, brand }

/// FlareScreen — the base page scaffold every Flare business page builds on.
///
/// It owns the themed page surface (auto light/dark — the app's [ThemeMode]
/// drives it, so `ThemeMode.system` follows the OS), an optional header
/// (back / large title / actions), and a scrollable, safe-area body. Business
/// code writes `FlareScreen(title: '设置', onBack: pop, child: …)` and gets a
/// consistent, fully themeable page — no page-level colours are hard-coded.
class FlareScreen extends StatelessWidget {
  const FlareScreen({
    super.key,
    this.title,
    this.onBack,
    this.actions,
    this.surface = FlareScreenSurface.surface,
    this.padded = false,
    this.scroll = true,
    this.footer,
    this.contentMaxWidth,
    this.detail = false,
    required this.child,
  });

  /// The page is the detail pane beside a list (Vue `layout="detail"`): its
  /// body is a centred [FlareSizes.readableWidth] column under a full-width
  /// header.
  final bool detail;

  /// Large-title text. Omit for a headerless page.
  final String? title;

  /// When non-null, a leading back button is shown and calls this.
  final VoidCallback? onBack;

  /// Trailing header widgets (icons / buttons).
  final List<Widget>? actions;

  /// `surface` the white page full-bleed rows sit on (default), `canvas` the
  /// grey ground, `brand` theme accent wash.
  final FlareScreenSurface surface;

  /// Pad the body (16px).
  final bool padded;

  /// Scrollable body. Default true.
  final bool scroll;

  /// Optional pinned footer.
  final Widget? footer;

  /// Center a focused directory/form on wide windows; phones remain full width.
  final double? contentMaxWidth;

  final Widget child;

  /// The title of the [FlareScreen] [context] is in, or null. A kit panel
  /// leaves out its own heading when the screen already says it (Vue
  /// `useScreenLayout().title`).
  static String? titleOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ScreenTitle>()?.title;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final base = surface == FlareScreenSurface.surface
        ? colors.bgPrimary
        : colors.bgSecondary;
    final hasHeader =
        title != null || onBack != null || (actions?.isNotEmpty ?? false);
    final maxWidth = contentMaxWidth;
    final phone = FlareHeaderIconScope.phoneWidth(context);
    // A phone page with no way back is a destination's root: the 24/600
    // title at 19, as FlareScreenHeader draws it.
    final root = phone && onBack == null;

    Widget body = padded
        ? Padding(
            padding: const EdgeInsets.all(FlareSizes.spacingLg),
            child: child,
          )
        : child;
    body = _ScreenTitle(title: title, child: body);
    if (scroll) body = SingleChildScrollView(child: body);
    // A detail pane reads in a centred column (740: 704 of content and the
    // rows' own 18 inset); a focused page may set its own width.
    final columnWidth = maxWidth != null && maxWidth.isFinite && maxWidth > 0
        ? maxWidth
        : detail
        ? FlareSizes.readableWidth
        : null;
    // Side padding, not an Align: the column keeps the tight width and height
    // a full-width body has.
    Widget column(Widget child) => columnWidth == null
        ? child
        : LayoutBuilder(
            builder: (context, constraints) => Padding(
              padding: EdgeInsets.symmetric(
                horizontal: math.max(
                  0,
                  (constraints.maxWidth - columnWidth) / 2,
                ),
              ),
              child: child,
            ),
          );

    // A sub-page header (G8): 56 high on a phone, 60 wider; the back key's 20
    // ink glyph in a 44 square on a phone, 38 × 36 wider (R4); the title
    // 17/600 on a phone, 19/600 wider; a hairline under it when the page has a
    // way back.
    final header = Container(
      constraints: BoxConstraints(
        minHeight: phone
            ? FlareSizes.headerHeightMobile
            : FlareSizes.headerHeight,
      ),
      padding: EdgeInsetsDirectional.only(
        start: root
            ? 19
            : onBack == null
            ? flarePageInset
            : phone
            ? 5
            : FlareSizes.spacingXs,
        end: phone ? FlareSizes.spacingMd : FlareSizes.spacing2sm,
      ),
      decoration: onBack == null
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.borderPrimary)),
            ),
      child: Row(
        children: [
          if (onBack != null) ...[
            IconButton(
              icon: Icon(
                Icons.arrow_back,
                size: FlareSizes.iconSizeMd,
                color: colors.textPrimary,
              ),
              onPressed: onBack,
              // The kit's own word: a host without Material zh localizations would say "Back".
              tooltip: FlareStrings.of(context).back,
              padding: EdgeInsets.zero,
              // The key is its own target (44, or 38 × 36 wider), not padded
              // to 48 around it.
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FlareSizes.radiusMd),
                ),
              ),
              constraints: phone
                  ? const BoxConstraints.tightFor(
                      width: FlareSizes.touchTargetMin,
                      height: FlareSizes.touchTargetMin,
                    )
                  : const BoxConstraints.tightFor(
                      width: FlareSizes.componentIconButtonSideMd,
                      height: FlareSizes.controlHeightMd,
                    ),
            ),
            const SizedBox(width: 3),
          ],
          if (title != null)
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: root
                        ? FlareTextRoles.screenTitleMobile.fontSize
                        : phone
                        ? FlareTextRoles.subPageTitleMobile.fontSize
                        : FlareTextRoles.screenTitle.fontSize,
                    fontWeight: FontWeight.w600,
                    height: 1.48,
                    letterSpacing: root
                        ? FlareTextRoles.screenTitleMobile.fontSize * .01
                        : null,
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          for (final action in actions ?? const <Widget>[]) ...[
            const SizedBox(width: 3),
            FlareHeaderIconScope(child: action),
          ],
        ],
      ),
    );

    // A page with a way back is not its destination's root: a shell hides its
    // phone navigation under it.
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
          color: colors.textPrimary,
          decoration: TextDecoration.none,
        ),
        child: FlareDestinationDepth(
          active: onBack != null,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: surface == FlareScreenSurface.brand ? null : base,
              gradient: surface == FlareScreenSurface.brand
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.center,
                      colors: [
                        Color.alphaBlend(
                          colors.primary.withValues(alpha: 0.18),
                          base,
                        ),
                        base,
                      ],
                    )
                  : null,
            ),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasHeader) header,
                  Expanded(child: column(body)),
                  if (footer != null) column(footer!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScreenTitle extends InheritedWidget {
  const _ScreenTitle({required this.title, required super.child});

  final String? title;

  @override
  bool updateShouldNotify(_ScreenTitle oldWidget) => oldWidget.title != title;
}
