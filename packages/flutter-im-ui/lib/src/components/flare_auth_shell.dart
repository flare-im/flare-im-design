import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'auth_scope.dart';
import 'flare_brand_logo.dart';
import 'flare_screen.dart';
import 'flare_content_transition.dart';

part 'auth_artwork.dart';

/// The available window sets the layout. The host supplies localized copy,
/// field order and actions. Inputs and actions pick up their auth treatment
/// from this shell, leaving the same controls on other pages unchanged.
class FlareAuthShell extends StatelessWidget {
  const FlareAuthShell({
    super.key,
    required this.product,
    required this.title,
    required this.subtitle,
    required this.child,
    this.registering = false,
    this.notice,
    this.tagline,
    this.headline,
    this.description,
    this.eyebrow,
    this.footer,
    this.backLabel,
    this.onBack,
  });

  final String product;
  final String title;
  final String subtitle;

  /// More compact spacing keeps a longer registration form reachable.
  final bool registering;

  /// A success message or pending action, between the lead and the fields.
  final Widget? notice;
  final String? tagline;

  /// A newline separates the opening phrase from the accented reply.
  final String? headline;
  final String? description;
  final String? eyebrow;
  final String? footer;
  final String? backLabel;
  final VoidCallback? onBack;
  final Widget child;

  static double fieldGapOf(BuildContext context) =>
      FlareAuthScope.maybeOf(context)!.fieldGap;
  static double submitGapOf(BuildContext context) =>
      FlareAuthScope.maybeOf(context)!.submitGap;
  static double footerGapOf(BuildContext context) =>
      FlareAuthScope.maybeOf(context)!.footerGap;

  @override
  Widget build(BuildContext context) => FlareScreen(
    scroll: false,
    child: LayoutBuilder(
      builder: (context, constraints) => FlareAuthScope(
        viewport: constraints.biggest,
        scale: math.max(1, MediaQuery.textScalerOf(context).scale(16) / 16),
        registering: registering,
        child: Builder(builder: _layout),
      ),
    ),
  );

  Widget _layout(BuildContext context) {
    final metrics = FlareAuthScope.maybeOf(context)!;
    // Keep the form at the same place in the tree through window changes.
    // In particular a resize must not detach the editor or its IME.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (metrics.wide) Expanded(flex: 44, child: _BrandPanel(this, metrics)),
        Expanded(
          key: const ValueKey('auth-form'),
          flex: 56,
          child: _FormPanel(this, metrics),
        ),
      ],
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel(this.shell, this.metrics);
  final FlareAuthShell shell;
  final FlareAuthScope metrics;

  @override
  Widget build(BuildContext context) {
    final size = metrics.viewport;
    final side = (size.width * .04).clamp(28.0, 80.0);
    final top = (size.height * .052).clamp(24.0, 60.0);
    final artwork = size.height > 560 * metrics.scale;
    return ColoredBox(
      color: FlareColors.of(context).authHero,
      child: ClipRect(
        child: SingleChildScrollView(
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: top),
              _BrandLockup(shell, wide: true),
              if (size.height > 336 * metrics.scale)
                Padding(
                  padding: EdgeInsets.only(bottom: artwork ? top : 0),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(
                        0,
                        size.height -
                            top * (artwork ? 2 : 1) -
                            FlareSizes.authBrandLogoSize,
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: _story(context, artwork),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _story(BuildContext context, bool artwork) {
    final colors = FlareColors.of(context);
    final lines = shell.headline?.split('\n');
    final height = metrics.viewport.height;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lines != null)
          Text.rich(
            TextSpan(
              text: lines.first,
              children: [
                if (lines.length > 1)
                  TextSpan(
                    text: '\n${lines.skip(1).join('\n')}',
                    style: TextStyle(color: colors.primaryText),
                  ),
              ],
            ),
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareSizes.fontSizeAuthHeadline,
              fontWeight: FontWeight.w700,
              height: 1.3,
              letterSpacing: -1.44,
            ),
          ),
        if (shell.description case final description?) ...[
          const SizedBox(height: FlareSizes.spacing2md),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 340 * metrics.scale),
              child: Text(
                description,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: FlareAuthScope.inputSize,
                  height: 1.65,
                ),
              ),
            ),
          ),
        ],
        if (artwork) ...[
          SizedBox(height: (height * .06).clamp(20, 68)),
          Center(
            child: ExcludeSemantics(
              child: SizedBox(
                width: math.min(FlareSizes.authArtworkWidth, height * .54),
                child: AspectRatio(
                  aspectRatio: 320 / 200,
                  child: CustomPaint(painter: _LinkedChatsPainter(colors)),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _FormPanel extends StatelessWidget {
  const _FormPanel(this.shell, this.metrics);
  final FlareAuthShell shell;
  final FlareAuthScope metrics;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: metrics.insets,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(
            0,
            metrics.viewport.height - metrics.insets.vertical,
          ),
        ),
        child: Align(
          alignment: metrics.centered ? Alignment.center : Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: FlareSizes.authFormMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!metrics.wide) ...[
                  _BrandLockup(shell, wide: false),
                  SizedBox(height: metrics.logoGap),
                ],
                FlareContentTransition(
                  changeKey: shell.registering,
                  motion: shell.registering
                      ? FlareContentMotion.register
                      : FlareContentMotion.login,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (shell.onBack != null && shell.backLabel != null)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: shell.onBack,
                            icon: Icon(
                              Icons.arrow_back,
                              size: flareControlIconSize(
                                context,
                                desktop: FlareSizes.iconSizeSm,
                              ),
                            ),
                            label: Text(shell.backLabel!),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.textLink,
                              minimumSize: const Size.square(
                                FlareSizes.touchTarget,
                              ),
                            ),
                          ),
                        ),
                      if (shell.eyebrow case final eyebrow?)
                        Text(
                          eyebrow,
                          style: TextStyle(color: colors.primaryText),
                        ),
                      Semantics(
                        header: true,
                        child: Text(
                          shell.title,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: FlareSizes.fontSizeAuthTitle,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            letterSpacing: -.98,
                          ),
                        ),
                      ),
                      const SizedBox(height: FlareSizes.spacingSm),
                      Text(
                        shell.subtitle,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: FlareSizes.fontSize2xl,
                          height: 1.52,
                          letterSpacing: 0,
                        ),
                      ),
                      if (shell.notice case final notice?) ...[
                        const SizedBox(height: 18),
                        notice,
                      ],
                      SizedBox(height: metrics.formGap),
                      shell.child,
                      if (shell.footer case final footer?) ...[
                        SizedBox(height: metrics.footerGap),
                        Text(
                          footer,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: FlareSizes.fontSizeXl,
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
      ),
    );
  }
}

class _BrandLockup extends StatelessWidget {
  const _BrandLockup(this.shell, {required this.wide});
  final FlareAuthShell shell;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: FlareBrandLogo(
            size: wide
                ? FlareSizes.authBrandLogoSize
                : FlareSizes.authMobileLogoSize,
          ),
        ),
        const SizedBox(width: FlareSizes.spacing2sm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                shell.product,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: wide ? 22 : FlareSizes.fontSize4xl,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  letterSpacing: -.8,
                ),
              ),
              if (shell.tagline case final tagline?)
                Text(
                  tagline,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: FlareSizes.fontSizeSm,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
