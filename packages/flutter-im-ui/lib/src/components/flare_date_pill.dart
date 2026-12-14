import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';

/// Timeline date separator — the day as plain centered caption text in
/// `text.secondary` with no fill (`spec/message-grouping-vectors.json`
/// rules.datePill), or a floating scroll hint.
/// Spec: Message/DatePill (`FlareDatePill`).
///
/// Only a [floating] pill, which sits over scrolled messages, gets a surface
/// of its own.
class FlareDatePill extends StatelessWidget {
  const FlareDatePill({super.key, required this.label, this.floating = false});

  final String label;

  /// Drawn over the timeline while scrolling: the chip gets a translucent
  /// surface, a hairline border and a soft shadow so it reads over messages.
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final text = Text(
      label,
      style: TextStyle(
        color: colors.textSecondary,
        fontSize: FlareSizes.fontSizeSm,
        height: FlareSizes.lineHeightNormal,
      ),
    );
    if (!floating) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingXs),
        child: Center(child: text),
      );
    }
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: FlareSizes.spacingMd,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          color: colors.bgPrimary.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(FlareSizes.radiusFull),
          border: Border.all(color: colors.borderPrimary),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: text,
      ),
    );
  }
}
