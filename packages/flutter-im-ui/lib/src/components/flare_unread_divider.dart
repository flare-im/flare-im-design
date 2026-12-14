import 'package:flutter/material.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';

/// Unread divider — "以下是新消息" between two short lines, no count
/// (`spec/message-grouping-vectors.json` rules.unread).
/// Spec: Message/UnreadDivider (`FlareUnreadDivider`).
class FlareUnreadDivider extends StatelessWidget {
  const FlareUnreadDivider({super.key, this.label});

  /// Override text; defaults to the kit's unreadDivider.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final line = Container(
      width: 44,
      height: 1,
      color: colors.primary.withValues(alpha: FlareOpacity.dim),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacing2md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: FlareSizes.spacing2sm,
        children: [
          line,
          Flexible(
            child: Text(
              label ?? FlareStrings.of(context).unreadDivider,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.primaryText,
                fontSize: FlareSizes.fontSizeMd,
              ),
            ),
          ),
          line,
        ],
      ),
    );
  }
}
