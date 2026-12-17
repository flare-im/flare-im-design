import 'package:flutter/material.dart';

import '../models/message_lifecycle.dart';
import '../models/message_surface.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';
import 'flare_hit_slop.dart';
import 'flare_message_change.dart';
import 'flare_receipt_focus.dart';

/// The receipt status a bubble draws (the core SDK's MessageReceiptView
/// status, or the visual projection of the lifecycle): five states, with no
/// delivered one — a single check means the server has the message, a double
/// check that it was read (`spec/message-receipt-vectors.json`).
enum FlareMessageDeliveryStatus { pending, sending, sent, read, failed }

enum FlareMessageStatusVariant { tick, compact }

/// The double-check silhouette of a read receipt.
class _MessageDoubleCheck extends StatelessWidget {
  const _MessageDoubleCheck({super.key, required this.color, this.size = 16});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MessageCheckPainter(color: color, doubleCheck: true),
  );
}

class _MessageCheckPainter extends CustomPainter {
  const _MessageCheckPainter({required this.color, required this.doubleCheck});

  final Color color;
  final bool doubleCheck;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 16;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path check(List<Offset> points) => Path()
      ..moveTo(points[0].dx * scale, points[0].dy * scale)
      ..lineTo(points[1].dx * scale, points[1].dy * scale)
      ..lineTo(points[2].dx * scale, points[2].dy * scale);
    if (doubleCheck) {
      canvas.drawPath(
        check(const [
          Offset(1.75, 8.5),
          Offset(4.5, 11.25),
          Offset(9.25, 5.75),
        ]),
        paint,
      );
      canvas.drawPath(
        check(const [Offset(6, 8.5), Offset(8.75, 11.25), Offset(14.25, 4.75)]),
        paint,
      );
    } else {
      canvas.drawPath(
        check(const [Offset(3.5, 8), Offset(6.5, 11), Offset(12.5, 4.75)]),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_MessageCheckPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.doubleCheck != doubleCheck;
}

/// One receipt mark (spec MessageStatus, `markRules.mark` of
/// `spec/message-receipt-vectors.json`): pending three dots, sending a static
/// clock, sent a single check, read a double check in `status.read`, failed a
/// red round badge with an exclamation mark — drawn outside the bubble by
/// [FlareMessageBubble]. Hovering shows the mark's name ("已发送", "对方已读").
///
/// With [onResend] a failed badge is the retry control: its touch target is at
/// least `layout.touchTarget` square ([FlareHitSlop]) while the badge keeps
/// its size. With [resendDisabledReason] (offline, say) it stays a badge, does
/// not retry, and says why on hover, on a tap and to screen readers.
class FlareMessageStatus extends StatelessWidget {
  static const compactSize = 12.0;

  /// Locates the read double-check glyph (tests, golden hooks).
  static const Key doubleCheckKey = ValueKey('flare-message-double-check');

  /// Locates the retry control of a failed badge.
  static const Key retryKey = ValueKey('flare-message-status-retry');

  /// Locates a failed badge that cannot retry now.
  static const Key retryDisabledKey = ValueKey(
    'flare-message-status-retry-disabled',
  );

  const FlareMessageStatus({
    super.key,
    required this.status,
    this.lifecycle,
    this.variant = FlareMessageStatusVariant.tick,
    this.tint,
    this.onResend,
    this.resendDisabledReason,
  });

  final FlareMessageDeliveryStatus status;
  final FlareMessageLifecycle? lifecycle;
  final FlareMessageStatusVariant variant;
  final Color? tint;
  final VoidCallback? onResend;
  final String? resendDisabledReason;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final strings = FlareStrings.of(context);
    final effectiveStatus = lifecycle?.visualStatus ?? status;
    final mark = flareMessageReceiptPresentation(
      self: true,
      status: effectiveStatus,
    ).mark!;
    // A failed badge that cannot retry says only that the send failed.
    final label = mark == FlareMessageReceiptMark.failed && onResend == null
        ? strings.messageFailed
        : flareMessageMarkLabel(mark, strings);
    final glyph = _glyph(colors, mark);

    if (mark == FlareMessageReceiptMark.failed) {
      final reason = resendDisabledReason;
      if (reason != null) {
        final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
        return Semantics(
          label: [
            strings.messageFailed,
            reason,
          ].join(flareListSeparator(locale)),
          excludeSemantics: true,
          child: Tooltip(
            key: retryDisabledKey,
            message: reason,
            triggerMode: TooltipTriggerMode.tap,
            excludeFromSemantics: true,
            child: FlareHitSlop(child: glyph),
          ),
        );
      }
      if (onResend != null) {
        return Semantics(
          button: true,
          label: strings.messageSendFailedRetry,
          excludeSemantics: true,
          child: FlareHitSlop(
            key: retryKey,
            child: GestureDetector(
              onTap: onResend,
              behavior: HitTestBehavior.opaque,
              child: FlareReceiptFocus(
                onActivate: onResend!,
                glyph: (key) => Tooltip(
                  key: key,
                  message: strings.messageSendFailedRetry,
                  triggerMode: TooltipTriggerMode.manual,
                  excludeFromSemantics: true,
                  child: glyph,
                ),
              ),
            ),
          ),
        );
      }
    }
    return Semantics(
      label: label,
      excludeSemantics: true,
      // Hover only: a long press on the mark still opens the message menu.
      child: Tooltip(
        message: label,
        triggerMode: TooltipTriggerMode.manual,
        excludeFromSemantics: true,
        child: FlareMessageChange(value: mark, child: glyph),
      ),
    );
  }

  Widget _glyph(FlareColors colors, FlareMessageReceiptMark mark) {
    final dim = variant == FlareMessageStatusVariant.compact
        ? compactSize
        : 16.0;
    final pendingColor = tint ?? colors.messageStatusPending;
    switch (mark) {
      case FlareMessageReceiptMark.dots:
        return FlareIcon.themed('more', size: dim, color: pendingColor);
      case FlareMessageReceiptMark.clock:
        return FlareIcon.themed('clock', size: dim, color: pendingColor);
      case FlareMessageReceiptMark.check:
      case FlareMessageReceiptMark.ring:
        return CustomPaint(
          size: Size.square(dim),
          painter: _MessageCheckPainter(
            color: tint ?? colors.messageStatusSent,
            doubleCheck: false,
          ),
        );
      case FlareMessageReceiptMark.doubleCheck:
        return _MessageDoubleCheck(
          key: FlareMessageStatus.doubleCheckKey,
          color: tint ?? colors.messageStatusRead,
          size: dim,
        );
      case FlareMessageReceiptMark.failed:
        // A filled circle whose exclamation mark is cut out: red on any
        // surface, whatever the bubble's tint.
        const side = FlareSizes.componentReadReceiptRingSize;
        return SizedBox.square(
          dimension: side,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The exclamation is cut out of the Material glyph. Give it the
              // same contrasting surface as the Vue receipt, even on purple.
              ColoredBox(
                color: colors.bgPrimary,
                child: SizedBox(width: side / 3, height: side * .66),
              ),
              Transform.scale(
                // Material's filled circle occupies 20 of its 24 logical units.
                scale: 24 / 20,
                child: Icon(
                  Icons.error_rounded,
                  size: side,
                  color: colors.messageStatusFailed,
                ),
              ),
            ],
          ),
        );
    }
  }
}
