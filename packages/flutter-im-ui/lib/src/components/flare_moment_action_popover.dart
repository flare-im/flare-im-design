import 'package:flutter/material.dart';

import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'flare_action_menu.dart';
import 'flare_icon.dart';
import 'icon_control.dart';

/// Moment options, anchored to their own ellipsis on wide layouts. On a
/// phone the same items open in a titled action sheet. The card already
/// shows Like and Comment under the post, so it only supplies the options
/// for sharing, reporting or deleting. The host confirms a deletion.
class FlareMomentActionPopover extends StatelessWidget {
  const FlareMomentActionPopover({
    super.key,
    this.liked = false,
    this.canDelete = false,
    this.canReport = false,
    this.onLike,
    this.onComment,
    this.onShare,
    this.onDelete,
    this.onReport,
    this.likeLabel,
    this.unlikeLabel,
    this.commentLabel,
    this.deleteLabel,
    this.reportLabel,
  });

  final bool liked;
  final bool canDelete;
  final bool canReport;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final String? likeLabel;
  final String? unlikeLabel;
  final String? commentLabel;
  final String? deleteLabel;
  final String? reportLabel;

  @override
  Widget build(BuildContext context) {
    final s = FlareStrings.of(context);
    final choices = <FlareActionItem, VoidCallback>{
      if (onShare case final share?)
        FlareActionItem(id: 'share', label: s.momentShare, icon: 'share'):
            share,
      if (onLike case final like?)
        FlareActionItem(
          id: 'like',
          label: liked ? unlikeLabel ?? s.unlike : likeLabel ?? s.like,
          icon: 'heart',
        ): like,
      if (onComment case final comment?)
        FlareActionItem(
          id: 'comment',
          label: commentLabel ?? s.comment,
          icon: 'comment',
        ): comment,
      if (canDelete && onDelete != null)
        FlareActionItem(
          id: 'delete',
          label: deleteLabel ?? s.delete,
          icon: 'delete',
          group: 'danger',
          danger: true,
        ): onDelete!
      else if (!canDelete && canReport && onReport != null)
        FlareActionItem(
          id: 'report',
          label: reportLabel ?? s.report,
          icon: 'report',
        ): onReport!,
    };
    if (choices.isEmpty) return const SizedBox.shrink();
    return FlareActionMenu(
      items: choices.keys.toList(),
      label: s.momentOptionsTitle,
      onSelected: (id) {
        // The post or permissions may have changed while the menu was open.
        for (final entry in choices.entries) {
          if (entry.key.id == id) return entry.value();
        }
      },
      builder: (_, open) => Builder(
        builder: (context) {
          final expanded = FlareActionMenu.isOpenOf(context);
          final colors = FlareColors.of(context);
          return FlareIconControl(
            label: s.momentActions,
            expanded: expanded,
            onTap: open,
            alignment: AlignmentDirectional.centerEnd,
            child: FlareIcon(
              'more',
              size: FlareSizes.iconSizeMd,
              color: expanded ? colors.primary : colors.textPrimary,
            ),
          );
        },
      ),
    );
  }
}
