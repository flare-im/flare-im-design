import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';

/// The unread pill: the error colour (a muted conversation's quiet pill is grey), 18 high,
/// tabular digits, capped at [maxCount]+. Shared by the conversation row, tabs and nav. Renders nothing when [count] is 0 unless
/// [dot] is set (a small marker with no number).
class FlareUnreadBadge extends StatelessWidget {
  const FlareUnreadBadge({
    super.key,
    required this.count,
    this.dot = false,
    this.quiet = false,
    this.maxCount = 99,
  });

  final int count;
  final bool dot;
  final bool quiet;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    if (count <= 0 && !dot) return const SizedBox.shrink();

    if (dot && count <= 0) {
      return Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: colors.error, shape: BoxShape.circle),
      );
    }

    final base = quiet ? colors.borderSecondary : colors.error;
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      // Do not set `alignment` here. Inside the conversation row's bounded
      // metadata column an aligned Container expands to the full column width,
      // turning a one-digit badge into a long pill. Padding gives the 11px text
      // the 18px height while allowing the badge to shrink-wrap everywhere.
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        count > maxCount ? '$maxCount+' : '$count',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: quiet
              ? colors.textSecondary
              : colors.messageOutgoingForeground,
          fontSize: FlareSizes.fontSizeXs,
          fontWeight: FontWeight.w600,
          height: 1,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
