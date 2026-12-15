import 'package:flutter/material.dart';

import '../tokens/flare_tokens.dart';
import 'flare_icon.dart';

/// Group-announcement read bar — confirm while unread, x/y read once confirmed.
///
/// [readCount] and [memberCount] must be the server's own counts. The unread
/// member list that ships alongside them is truncated (the server caps it), so
/// deriving a count from its length silently under-reports in large groups —
/// a wrong number that never raises an error.
/// Spec: General/AnnouncementReadBar (`FlareAnnouncementReadBar`).
class FlareAnnouncementReadBar extends StatelessWidget {
  const FlareAnnouncementReadBar({
    super.key,
    required this.readCount,
    required this.memberCount,
    required this.selfRead,
    this.canViewUnread = false,
    this.labels = const FlareAnnouncementReadLabels(),
    this.onConfirm,
    this.onViewUnread,
  });

  final int readCount;
  final int memberCount;
  final bool selfRead;

  /// Show the view-unread entry — typically admins only.
  final bool canViewUnread;
  final FlareAnnouncementReadLabels labels;
  final VoidCallback? onConfirm;
  final VoidCallback? onViewUnread;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    // Counts are hidden until the data lands, so "0/0" never flashes.
    final showCount = memberCount > 0;
    final allRead = memberCount > 0 && readCount >= memberCount;

    // A caption under the announcement it counts, not a box of its own: no
    // fill, the card's own inset, text actions (Vue `FlareAnnouncementReadBar`).
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingMd,
        vertical: FlareSizes.spacingXs,
      ),
      child: Row(
        children: [
          FlareIcon(
            selfRead ? 'success' : 'announcement',
            filled: selfRead,
            size: 16,
            color: selfRead ? colors.textTertiary : colors.textSecondary,
          ),
          const SizedBox(width: FlareSizes.spacingSm),
          Expanded(
            child: showCount
                ? Text(
                    labels.readCount(readCount, memberCount),
                    style: TextStyle(
                      color: selfRead
                          ? colors.textTertiary
                          : colors.textSecondary,
                      fontSize: FlareSizes.fontSizeMd,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          // Plain text actions (no Material button chrome) — token-sized like
          // iOS/Android: confirm = primary/medium, view-unread = secondary.
          if (!selfRead)
            GestureDetector(
              onTap: onConfirm,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingXs,
                  vertical: FlareSizes.spacingXs,
                ),
                child: Text(
                  labels.confirmRead,
                  style: TextStyle(
                    color: colors.primaryText,
                    fontSize: FlareSizes.fontSizeMd,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          // An intent shows only when the host handles it (DM-00.1).
          if (canViewUnread && onViewUnread != null && !allRead) ...[
            const SizedBox(width: FlareSizes.spacingSm),
            GestureDetector(
              onTap: onViewUnread,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: FlareSizes.spacingXs,
                  vertical: FlareSizes.spacingXs,
                ),
                child: Text(
                  labels.viewUnread,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: FlareSizes.fontSizeMd,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Copy for [FlareAnnouncementReadBar].
class FlareAnnouncementReadLabels {
  const FlareAnnouncementReadLabels({
    // Not 「已读」: the count beside it already ends in 已读, and this is the action.
    this.confirmRead = '标为已读',
    this.viewUnread = '查看未读',
    this.readCount = _defaultReadCount,
  });

  final String confirmRead;
  final String viewUnread;

  /// Formats the x/y line. A callback rather than a template string so locales
  /// that reorder or pluralise the counts can express it.
  final String Function(int read, int total) readCount;

  static String _defaultReadCount(int read, int total) => '$read/$total 人已读';
}
