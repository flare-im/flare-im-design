import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/message_lifecycle.dart';
import '../models/message_surface.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_hit_slop.dart';
import 'flare_message_change.dart';
import 'flare_message_status.dart';

enum FlareMessageMetaDensity { compact, normal }

/// Stable metadata row for time, mutation, ephemeral state and the outgoing
/// receipt (spec MessageMeta; placement in
/// `spec/message-meta-placement-vectors.json`, receipt in `markRules` of
/// `spec/message-receipt-vectors.json`).
///
/// [placement] says where the row sits; the bubble lays it out. Under
/// bare media and cards ([FlareMessageMetaPlacement.below]) the row uses the
/// default palette. Inside a bubble [tint] is the on-bubble colour of an
/// outgoing message. A failed status draws the failed badge here only when the
/// row stands alone: [FlareMessageBubble] draws it outside the bubble.
///
/// In a [group] a valid [readSummary] of a sent or read message draws the read
/// ring (`sizes.component.readReceiptRingSize`) after the time — an empty ring,
/// a sector growing clockwise from 12 o'clock, a solid circle with a check —
/// in [tint] on a bubble and the read colour elsewhere, its summary ("2 人已读，
/// 3 人未读") on hover or keyboard focus. With [onReadReceiptOpen] it is a button (click, Enter or
/// Space) that answers a tap anywhere in its `layout.touchTarget` square
/// ([FlareHitSlop]). A group message without a ring shows a single check.
class FlareMessageMeta extends StatelessWidget {
  const FlareMessageMeta({
    super.key,
    this.timestamp = '',
    this.edited = false,
    this.status,
    this.lifecycle,
    this.ephemeral = FlareMessageEphemeralState.none,
    this.density = FlareMessageMetaDensity.compact,
    this.placement = FlareMessageMetaPlacement.bubbleFooter,
    this.group = false,
    this.readSummary,
    this.wrap = false,
    this.tint,
    this.onResend,
    this.resendDisabledReason,
    this.onReadReceiptOpen,
  });

  final String timestamp;
  final bool edited;

  /// The receipt; null for incoming messages (no mark, no ring).
  final FlareMessageDeliveryStatus? status;
  final FlareMessageLifecycle? lifecycle;
  final FlareMessageEphemeralState ephemeral;
  final FlareMessageMetaDensity density;
  final FlareMessageMetaPlacement placement;

  /// The message is in a group conversation: a read ring or a single check.
  final bool group;
  final FlareMessageReadSummary? readSummary;

  /// Allow metadata to wrap when a narrow shared reaction footer needs it.
  final bool wrap;

  /// The text and mark colour on an outgoing bubble; null is the default
  /// palette (`message.metaForeground`, the read ring in `status.read`).
  final Color? tint;
  final VoidCallback? onResend;

  /// Why a failed message cannot be retried now (see [FlareMessageStatus]).
  final String? resendDisabledReason;
  final VoidCallback? onReadReceiptOpen;

  /// The group read ring.
  static const Key readRingKey = ValueKey('flare-message-meta-read-ring');

  String _ephemeralLabel(
    FlareStrings strings,
    FlareMessageEphemeralState state,
  ) => switch (state) {
    FlareMessageEphemeralState.none => '',
    FlareMessageEphemeralState.readOnce => strings.messageReadOnce,
    FlareMessageEphemeralState.burnAfterRead => strings.messageBurnAfterRead,
    FlareMessageEphemeralState.expired => strings.messageExpired,
  };

  @override
  Widget build(BuildContext context) {
    final strings = FlareStrings.of(context);
    final colors = FlareColors.of(context);
    final resolvedEphemeral = lifecycle?.ephemeral ?? ephemeral;
    final changed =
        edited || lifecycle?.mutation == FlareMessageMutationState.edited;
    final protected = resolvedEphemeral != FlareMessageEphemeralState.none;
    final labels = <String>[
      if (timestamp.isNotEmpty) timestamp,
      if (changed && protected) strings.messageEdited,
      if (_ephemeralLabel(strings, resolvedEphemeral).isNotEmpty)
        _ephemeralLabel(strings, resolvedEphemeral),
    ];
    final below = placement == FlareMessageMetaPlacement.below;
    // Under a card or media the meta never takes the bubble's colours.
    final onBubble = below ? null : tint;
    final color = onBubble ?? colors.messageMetaForeground;
    final gap = density == FlareMessageMetaDensity.compact
        ? FlareSizes.spacingXs
        : FlareSizes.spacing2xs;
    final largeText = MediaQuery.textScalerOf(context).scale(1) >= 2;
    final textStyle = TextStyle(
      color: color,
      fontSize: FlareSizes.fontSizeSm,
      height: FlareSizes.lineHeightNormal,
    );
    // The lifecycle's projection outranks a bare status (FlareMessageStatus).
    final state = status == null && lifecycle == null
        ? null
        : (lifecycle?.visualStatus ?? status);
    final receipt = state == null
        ? const FlareMessageReceiptPresentation()
        : flareMessageReceiptPresentation(
            self: true,
            status: state,
            group: group,
            readSummary: readSummary,
          );
    Widget text(String label) => Text(
      label,
      maxLines: largeText ? null : 1,
      overflow: largeText ? TextOverflow.visible : TextOverflow.fade,
      softWrap: largeText,
      style: textStyle,
    );
    final children = <Widget>[
      if (labels.isNotEmpty || changed)
        Wrap(
          children: [
            if (labels.isNotEmpty) text(labels.join(' · ')),
            if (!protected)
              FlareMessageChange(
                value: changed ? true : null,
                child: changed
                    ? text(
                        '${timestamp.isEmpty ? '' : ' · '}${strings.messageEdited}',
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      if (state != null)
        _receipt(context, strings, receipt, state, onBubble, colors),
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FlareSizes.iconSizeSm),
      child: largeText || wrap
          ? Wrap(
              alignment: wrap ? WrapAlignment.end : WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: gap,
              children: children,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < children.length; index++) ...[
                  if (index > 0) SizedBox(width: gap),
                  children[index],
                ],
              ],
            ),
    );
  }

  Widget _receipt(
    BuildContext context,
    FlareStrings strings,
    FlareMessageReceiptPresentation receipt,
    FlareMessageDeliveryStatus state,
    Color? onBubble,
    FlareColors colors,
  ) {
    final ring = receipt.ring;
    final mark = ring != null
        ? _ring(context, strings, ring, onBubble ?? colors.messageStatusRead)
        : FlareMessageStatus(
            status: receipt.mark == FlareMessageReceiptMark.check
                ? FlareMessageDeliveryStatus.sent
                : state,
            variant: FlareMessageStatusVariant.compact,
            tint: onBubble,
            onResend: onResend,
            resendDisabledReason: resendDisabledReason,
          );
    if (!group) return mark;
    // A passive check has the ring's geometry, never its hit target.
    // A shared footer owns its square even while selection disables it.
    // Standalone metadata has no row to lend touch room either.
    final separate =
        wrap ||
        (onReadReceiptOpen != null &&
            context.findAncestorWidgetOfExactType<FlareHitSlopRegion>() ==
                null);
    final side = separate
        ? FlareSizes.touchTarget
        : FlareSizes.componentReadReceiptRingSize;
    return FlareMessageChange(
      value: ring != null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: side, minHeight: side),
        child: Center(widthFactor: 1, heightFactor: 1, child: mark),
      ),
    );
  }

  Widget _ring(
    BuildContext context,
    FlareStrings strings,
    FlareMessageReadRing ring,
    Color color,
  ) {
    final label = ring.label(strings);
    // A long press on the ring still opens the message menu.
    Widget glyph([Key? key]) => Tooltip(
      key: key,
      message: label,
      triggerMode: TooltipTriggerMode.manual,
      excludeFromSemantics: true,
      child: CustomPaint(
        size: const Size.square(FlareSizes.componentReadReceiptRingSize),
        painter: _ReadRingPainter(
          state: ring.state,
          fraction: ring.fraction,
          color: color,
        ),
      ),
    );
    final open = onReadReceiptOpen;
    if (open == null) {
      return Semantics(
        image: true,
        label: label,
        excludeSemantics: true,
        child: KeyedSubtree(key: readRingKey, child: glyph()),
      );
    }
    final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
    return Semantics(
      button: true,
      label: ring.button(strings, locale: locale),
      excludeSemantics: true,
      child: _action(
        readRingKey,
        open,
        _FocusRing(onActivate: open, glyph: glyph),
      ),
    );
  }

  Widget _action(Key key, VoidCallback onTap, Widget label) {
    if (wrap) {
      // A shared footer owns its own targets. No enlarged hit rectangle may
      // reach into the previous run of pills or into the message above it.
      return GestureDetector(
        key: key,
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: FlareSizes.touchTarget,
            minHeight: FlareSizes.touchTarget,
          ),
          child: Align(widthFactor: 1, heightFactor: 1, child: label),
        ),
      );
    }
    return FlareHitSlop(
      key: key,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: label,
      ),
    );
  }
}

/// A keyboard stop around the read ring: Enter or Space opens the read list,
/// with the focus ring drawn while the keyboard is in use.
class _FocusRing extends StatefulWidget {
  const _FocusRing({required this.onActivate, required this.glyph});

  final VoidCallback onActivate;
  final Widget Function(Key) glyph;

  @override
  State<_FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<_FocusRing> {
  bool _focused = false;
  var _tooltip = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    onShowFocusHighlight: (value) => setState(() => _focused = value),
    onFocusChange: (focused) {
      if (focused) {
        _tooltip.currentState?.ensureTooltipVisible();
      } else {
        // Retire this tooltip only. Another ring may already have focus.
        setState(() => _tooltip = GlobalKey<TooltipState>());
      }
    },
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onActivate();
          return null;
        },
      ),
    },
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: _focused
            ? Border.all(color: FlareColors.of(context).focusRing, width: 2)
            : null,
      ),
      child: widget.glyph(_tooltip),
    ),
  );
}

/// The read ring: [FlareMessageReadRingState.none] an empty ring, partial a
/// sector of [fraction] growing clockwise from 12 o'clock inside it, all a
/// solid circle with its check cut out (the surface shows through).
class _ReadRingPainter extends CustomPainter {
  const _ReadRingPainter({
    required this.state,
    required this.fraction,
    required this.color,
  });

  final FlareMessageReadRingState state;
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final stroke = size.shortestSide / 10;
    final fill = Paint()..color = color;
    if (state == FlareMessageReadRingState.all) {
      final scale = size.shortestSide / 16;
      canvas.saveLayer(Offset.zero & size, Paint());
      canvas.drawCircle(center, outer, fill);
      canvas.drawPath(
        Path()
          ..moveTo(4.5 * scale, 8.25 * scale)
          ..lineTo(7 * scale, 10.75 * scale)
          ..lineTo(11.5 * scale, 5.5 * scale),
        Paint()
          ..blendMode = BlendMode.clear
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.75 * scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
      return;
    }
    canvas.drawCircle(
      center,
      outer - stroke / 2,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (state == FlareMessageReadRingState.partial) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: outer - stroke * 2),
        -math.pi / 2,
        2 * math.pi * fraction,
        true,
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_ReadRingPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.fraction != fraction ||
      oldDelegate.color != color;
}
