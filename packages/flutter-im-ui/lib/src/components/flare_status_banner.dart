import 'package:flutter/material.dart';

import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'auth_scope.dart';
import 'flare_button.dart';
import 'flare_icon.dart';
import 'flare_icon_button.dart';
import '../models/directory_data.dart'
    show FlareControlSize, FlareButtonVariant;

/// Semantic tone for [FlareStatusBanner].
enum FlareStatusTone { info, success, warning, danger, neutral }

/// A compact status strip (connection / sync / runtime state) with an optional
/// pulsing dot and an optional inline action. Replaces per-app bespoke
/// runtime/connection/sync banners. Spec: General/StatusBanner
/// (`FlareStatusBanner`).
///
/// [floating] is for a banner a host lifts out of the page flow and hangs over
/// the content (a global connection notice, say). The inline fill is the tone at
/// 10%: right on the page's own surface, but as an overlay the content underneath
/// shows straight through it and the two sets of words collide. The floating form
/// puts the tint on an opaque surface and adds the elevation that says it is above
/// the page.
///
/// [strip] draws it as a strip across the window above the page (the shell's
/// connection notice), not a card floating in the page (Vue
/// `FlareConnectionNotice`). Short of danger it is the prototype's `.notice`:
/// a grey band with 14px words, no dot, and the action as a brand link; a
/// danger strip keeps the tint and a bottom hairline.
class FlareStatusBanner extends StatefulWidget {
  const FlareStatusBanner({
    super.key,
    required this.text,
    this.tone = FlareStatusTone.info,
    this.dot = true,
    this.pulse = false,
    this.actionText,
    this.onAction,
    this.actionDisabled = false,
    this.floating = false,
    this.strip = false,
    this.dismissible = false,
    this.onDismiss,
    this.maxLines,
  });

  final String text;

  /// Cut the words short after this many lines (the connection strip keeps to
  /// one); null lets them wrap.
  final int? maxLines;

  /// A close key that reports [onDismiss]; the host removes the banner (R8
  /// action failure). Drawn only with [onDismiss].
  final bool dismissible;
  final VoidCallback? onDismiss;
  final FlareStatusTone tone;
  final bool dot;
  final bool pulse;
  final String? actionText;
  final VoidCallback? onAction;
  final bool actionDisabled;
  final bool floating;
  final bool strip;

  @override
  State<FlareStatusBanner> createState() => _FlareStatusBannerState();
}

class _FlareStatusBannerState extends State<FlareStatusBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(FlareStatusBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse != oldWidget.pulse || widget.dot != oldWidget.dot) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.dot &&
        widget.pulse &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _toneColor(FlareColors colors) {
    switch (widget.tone) {
      case FlareStatusTone.info:
        return colors.info;
      case FlareStatusTone.success:
        return colors.success;
      case FlareStatusTone.warning:
        return colors.warning;
      case FlareStatusTone.danger:
        return colors.error;
      case FlareStatusTone.neutral:
        return colors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    if (FlareAuthScope.maybeOf(context) != null) return _authNotice(colors);
    final tone = _toneColor(colors);
    // A mouse or trackpad needs a 28 pt key, not a 48 pt touch target that makes
    // a one-line banner twice as tall (HIG: desktop controls default to 28 pt).
    final fine = flareCapabilitiesOf(context).pointer == FlarePointerKind.fine;
    final hairline = tone.withValues(alpha: 0.24);
    final notice = widget.strip && widget.tone != FlareStatusTone.danger;
    return Container(
      padding: notice
          ? const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacingLg,
              vertical: 9,
            )
          : const EdgeInsets.symmetric(
              horizontal: FlareSizes.spacing2md,
              vertical: 8,
            ),
      decoration: BoxDecoration(
        color: notice ? colors.bgSecondary : tone.withValues(alpha: 0.10),
        borderRadius: widget.strip
            ? null
            : BorderRadius.circular(FlareSizes.radiusLg),
        border: notice
            ? null
            : widget.strip
            ? Border(bottom: BorderSide(color: hairline))
            : Border.all(color: hairline),
      ),
      child: Row(
        children: [
          if (widget.dot && !notice) ...[
            _StatusDot(
              color: tone,
              controller: _controller,
              pulse: widget.pulse && !MediaQuery.disableAnimationsOf(context),
            ),
            const SizedBox(width: FlareSizes.spacingSm),
          ],
          Expanded(
            child: Text(
              widget.text,
              maxLines: widget.maxLines,
              overflow: widget.maxLines == null ? null : TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: notice
                    ? FlareSizes.fontSizeLg
                    : FlareSizes.fontSizeMd,
                height: notice ? 1.55 : 1.4,
              ),
            ),
          ),
          if (widget.actionText != null &&
              widget.actionText!.isNotEmpty &&
              widget.onAction != null) ...[
            SizedBox(
              width: notice ? FlareSizes.spacing2sm : FlareSizes.spacingSm,
            ),
            Flexible(
              child: TextButton(
                onPressed: widget.actionDisabled ? null : widget.onAction,
                // A notice's link is 48 × 44 on a phone, 48 × 36 wider (R9).
                style: TextButton.styleFrom(
                  minimumSize: notice
                      ? Size(
                          48,
                          FlareHeaderIconScope.phoneWidth(context)
                              ? FlareSizes.touchTargetMin
                              : FlareSizes.controlHeightMd,
                        )
                      : fine
                      ? const Size(0, 28)
                      : const Size(48, 48),
                  tapTargetSize: fine || notice
                      ? MaterialTapTargetSize.shrinkWrap
                      : MaterialTapTargetSize.padded,
                  padding: notice
                      ? const EdgeInsets.symmetric(
                          horizontal: FlareSizes.spacing2sm,
                        )
                      : fine
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                      : null,
                  shape: notice
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            FlareSizes.radiusMd,
                          ),
                        )
                      : null,
                  foregroundColor: notice
                      ? colors.primaryText
                      : colors.textPrimary,
                  disabledForegroundColor: colors.textTertiary,
                  textStyle: notice
                      ? const TextStyle(
                          fontSize: FlareSizes.fontSizeLg,
                          fontWeight: FontWeight.w500,
                        )
                      : null,
                ),
                child: Text(widget.actionText!),
              ),
            ),
          ],
          if (widget.dismissible && widget.onDismiss != null)
            FlareIconButton(
              key: const ValueKey('flare-status-banner-dismiss'),
              icon: 'close',
              size: FlareControlSize.sm,
              semanticLabel: FlareStrings.of(context).close,
              onPressed: widget.onDismiss,
            ),
        ],
      ),
    );
  }

  Widget _authNotice(FlareColors colors) {
    final hasAction =
        widget.actionText?.isNotEmpty == true && widget.onAction != null;
    final pending = hasAction && widget.tone == FlareStatusTone.info;
    final (icon, ink) = switch (widget.tone) {
      FlareStatusTone.success => ('success', colors.authSuccess),
      FlareStatusTone.danger => ('error', colors.errorText),
      FlareStatusTone.warning => ('warning', colors.warningText),
      _ => ('info', pending ? colors.textPrimary : colors.textSecondary),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: pending
            ? const EdgeInsetsDirectional.fromSTEB(
                FlareSizes.spacingMd,
                3,
                0,
                3,
              )
            : null,
        decoration: pending
            ? BoxDecoration(
                color: colors.bgSecondary,
                borderRadius: BorderRadius.circular(FlareSizes.radiusLg),
              )
            : null,
        child: Row(
          crossAxisAlignment: hasAction
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            if (widget.dot && !pending) ...[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: FlareIcon(icon, color: ink, size: FlareSizes.iconSizeSm),
              ),
              const SizedBox(width: 7),
            ],
            Expanded(
              child: Text(
                widget.text,
                style: TextStyle(
                  color: ink,
                  fontSize: pending
                      ? FlareSizes.fontSizeLg
                      : FlareSizes.fontSizeXl,
                  height: 1.5,
                  letterSpacing: 0,
                ),
              ),
            ),
            if (hasAction)
              FlareButton(
                appearance: FlareButtonAppearance.text,
                variant: FlareButtonVariant.text,
                label: widget.actionText,
                onPressed: widget.onAction,
                disabled: widget.actionDisabled,
              ),
            if (widget.dismissible && widget.onDismiss != null)
              FlareIconButton(
                icon: 'close',
                semanticLabel: FlareStrings.of(context).close,
                onPressed: widget.onDismiss,
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({
    required this.color,
    required this.controller,
    required this.pulse,
  });

  final Color color;
  final AnimationController controller;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    if (!pulse) return dot;
    return FadeTransition(
      opacity: Tween<double>(
        begin: 1.0,
        end: 0.35,
      ).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut)),
      child: dot,
    );
  }
}
