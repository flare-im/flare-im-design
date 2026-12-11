import 'package:flutter/material.dart';

import '../platform/flare_platform.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon_button.dart';
import '../models/directory_data.dart' show FlareControlSize;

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
/// connection notice): no corner radius and only a bottom hairline, not a card
/// floating in the page (Vue `FlareConnectionNotice`).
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
  });

  final String text;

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
    final tone = _toneColor(colors);
    // A mouse or trackpad needs a 28 pt key, not a 48 pt touch target that makes
    // a one-line banner twice as tall (HIG: desktop controls default to 28 pt).
    final fine = flareCapabilitiesOf(context).pointer == FlarePointerKind.fine;
    final hairline = tone.withValues(alpha: 0.24);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacing2md,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: widget.strip
            ? null
            : BorderRadius.circular(FlareSizes.radiusLg),
        border: widget.strip
            ? Border(bottom: BorderSide(color: hairline))
            : Border.all(color: hairline),
      ),
      child: Row(
        children: [
          if (widget.dot) ...[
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
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: FlareSizes.fontSizeMd,
                height: 1.4,
              ),
            ),
          ),
          if (widget.actionText != null &&
              widget.actionText!.isNotEmpty &&
              widget.onAction != null) ...[
            const SizedBox(width: FlareSizes.spacingSm),
            Flexible(
              child: TextButton(
                onPressed: widget.actionDisabled ? null : widget.onAction,
                style: TextButton.styleFrom(
                  minimumSize: fine ? const Size(0, 28) : const Size(48, 48),
                  tapTargetSize: fine
                      ? MaterialTapTargetSize.shrinkWrap
                      : MaterialTapTargetSize.padded,
                  padding: fine
                      ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                      : null,
                  foregroundColor: colors.textPrimary,
                  disabledForegroundColor: colors.textTertiary,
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
