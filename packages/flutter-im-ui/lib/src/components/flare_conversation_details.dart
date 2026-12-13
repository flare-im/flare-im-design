import 'package:flutter/material.dart';

import '../models/conversation_summary.dart';
import '../tokens/flare_strings.dart';
import '../tokens/flare_tokens.dart';
import 'action_icon.dart';
import 'flare_avatar.dart';
import 'flare_message_bubble.dart' show FlareConversationKind;
import 'flare_status_banner.dart' show FlareStatusTone;

/// Connection-status tone — spec union `'ok' | 'warn' | 'error'`.
enum FlareConnectionTone { ok, warn, error }

/// The conversation info/settings panel — counts, connection state, and
/// per-conversation actions. Spec: Conversation/ConversationDetails
/// (`FlareConversationDetails`). Pure: raises one callback per action.
class FlareConversationDetails extends StatelessWidget {
  const FlareConversationDetails({
    super.key,
    required this.conversation,
    this.labels = const FlareConversationDetailsLabels(),
    this.connectionText,
    this.connectionTone = FlareConnectionTone.ok,
    this.tone,
    this.messageCount,
    this.onMute,
    this.onPin,
    this.onArchive,
    this.onClearHistory,
    this.onDelete,
    this.onMarkRead,
    this.onMarkUnread,
    this.onSync,
  });

  final FlareConversationSummary conversation;

  /// Explicit row labels take precedence over the kit copy.
  final FlareConversationDetailsLabels labels;
  final String? connectionText;
  final FlareConnectionTone connectionTone;
  final FlareStatusTone? tone;
  final int? messageCount;

  final ValueChanged<bool>? onMute;
  final ValueChanged<bool>? onPin;
  final VoidCallback? onArchive;
  final VoidCallback? onClearHistory;
  final VoidCallback? onDelete;
  final VoidCallback? onMarkRead;
  final VoidCallback? onMarkUnread;
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) {
    final colors = FlareColors.of(context);
    final c = conversation;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingLg),
      children: [
        Center(
          child: Column(
            children: [
              FlareAvatar(
                userId: c.id,
                displayName: c.title,
                avatarUrl: c.avatarUrl,
                size: 64,
              ),
              const SizedBox(height: FlareSizes.spacingSm),
              Text(
                c.title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: FlareSizes.fontSize4xl,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (c.kind == FlareConversationKind.group &&
                  c.memberCount != null)
                Text(
                  '${c.memberCount} members',
                  style: TextStyle(
                    color: colors.textTertiary,
                    fontSize: FlareSizes.fontSizeSm,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: FlareSizes.spacingLg),

        if (connectionText != null && connectionText!.isNotEmpty)
          _connectionChip(colors),
        if (messageCount != null)
          _infoRow(labels.messages, '$messageCount', colors),

        _sectionGap(colors),
        if (onMute != null)
          _switchRow(
            labels._mute ?? FlareStrings.of(context).conversationDetailsMute,
            Icons.notifications_off_outlined,
            c.muted,
            onMute!,
            colors,
          ),
        if (onPin != null)
          _switchRow(
            labels.pin,
            Icons.push_pin_outlined,
            c.pinned,
            onPin!,
            colors,
          ),

        _sectionGap(colors),
        if (onMarkRead != null)
          _actionRow(
            labels.markRead,
            flareIconGlyph('read'),
            onMarkRead!,
            colors,
          ),
        if (onMarkUnread != null)
          _actionRow(
            labels.markUnread,
            flareIconGlyph('mark-unread'),
            onMarkUnread!,
            colors,
          ),
        if (onSync != null)
          _actionRow(labels.sync, Icons.sync_rounded, onSync!, colors),

        _sectionGap(colors),
        if (onArchive != null)
          _actionRow(
            c.archived ? labels.unarchive : labels.archive,
            flareIconGlyph(c.archived ? 'unarchive' : 'archive'),
            onArchive!,
            colors,
          ),
        if (onClearHistory != null)
          _actionRow(
            labels.clearHistory,
            flareIconGlyph('clear-history'),
            onClearHistory!,
            colors,
          ),
        if (onDelete != null)
          _actionRow(
            labels.delete,
            Icons.delete_outline,
            onDelete!,
            colors,
            danger: true,
          ),
      ],
    );
  }

  Widget _connectionChip(FlareColors colors) {
    final resolvedTone = tone == null
        ? switch (connectionTone) {
            FlareConnectionTone.ok => colors.success,
            FlareConnectionTone.warn => colors.warning,
            FlareConnectionTone.error => colors.error,
          }
        : _statusToneColor(colors, tone!);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingLg,
        vertical: FlareSizes.spacingXs,
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: resolvedTone,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: FlareSizes.spacingSm),
          Text(
            connectionText!,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeMd,
            ),
          ),
        ],
      ),
    );
  }

  Color _statusToneColor(FlareColors colors, FlareStatusTone tone) {
    switch (tone) {
      case FlareStatusTone.info:
        return colors.primary;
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

  Widget _infoRow(String label, String value, FlareColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FlareSizes.spacingLg,
        vertical: FlareSizes.spacingSm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: FlareSizes.fontSizeLg,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: FlareSizes.fontSizeLg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(
    String label,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
    FlareColors colors,
  ) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      activeTrackColor: colors.primary,
      secondary: Icon(icon, color: colors.textSecondary),
      title: Text(
        label,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: FlareSizes.fontSizeLg,
        ),
      ),
    );
  }

  Widget _actionRow(
    String label,
    IconData icon,
    VoidCallback onTap,
    FlareColors colors, {
    bool danger = false,
  }) {
    final color = danger ? colors.error : colors.textPrimary;
    return ListTile(
      leading: Icon(
        icon,
        color: danger ? colors.errorText : colors.textSecondary,
      ),
      title: Text(
        label,
        style: TextStyle(color: color, fontSize: FlareSizes.fontSizeLg),
      ),
      onTap: onTap,
    );
  }

  Widget _sectionGap(FlareColors colors) => Padding(
    padding: const EdgeInsets.symmetric(vertical: FlareSizes.spacingSm),
    child: Divider(height: 1, color: colors.borderSecondary),
  );
}

/// Localizable row copy for [FlareConversationDetails].
class FlareConversationDetailsLabels {
  const FlareConversationDetailsLabels({
    this.messages = '消息',
    String? mute,
    this.pin = '置顶会话',
    this.markRead = '标为已读',
    this.markUnread = '标为未读',
    this.sync = '同步会话',
    this.archive = '归档会话',
    this.unarchive = '取消归档',
    this.clearHistory = '清空聊天记录',
    this.delete = '删除会话',
  }) : _mute = mute;

  final String messages;
  final String? _mute;
  String get mute => _mute ?? const FlareStrings().conversationDetailsMute;
  final String pin;
  final String markRead;
  final String markUnread;
  final String sync;
  final String archive;
  final String unarchive;
  final String clearHistory;
  final String delete;
}
