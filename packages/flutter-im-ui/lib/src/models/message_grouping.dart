import 'package:flutter/foundation.dart';

import 'message_data.dart';
import 'message_surface.dart';

/// Row presentation, date labels and the unread divider of a timeline
/// (`spec/message-grouping-vectors.json`, docs/message-surface-and-meta.md
/// C4). Split draws each row with its own avatar. Leading alignment groups
/// consecutive messages from the same sender.

enum FlareMessageAlignment { split, leading }

enum FlareAvatarPlacement { leading, trailing }

class FlareMessageRowPresentation {
  const FlareMessageRowPresentation({
    this.showAvatar = false,
    this.reserveAvatarSpace = false,
    this.showSenderName = false,
    FlareAvatarPlacement? avatarPlacement,
    this.tail = false,
  }) : _avatarPlacement = avatarPlacement;

  final bool showAvatar;
  final bool reserveAvatarSpace;
  final bool showSenderName;
  final FlareAvatarPlacement? _avatarPlacement;
  FlareAvatarPlacement get avatarPlacement =>
      _avatarPlacement ?? FlareAvatarPlacement.leading;

  /// A stand-alone bubble can omit placement and use the sender's side.
  bool isTrailing({required bool self}) => _avatarPlacement == null
      ? self
      : _avatarPlacement == FlareAvatarPlacement.trailing;

  /// Draw the bubble tail: every bubble surface has one.
  final bool tail;
}

/// The facts a row reads about one message.
@immutable
class FlareTimelineItem {
  const FlareTimelineItem({
    required this.id,
    required this.senderId,
    required this.atMs,
    this.surface = FlareMessageSurface.bubble,
  });

  /// [message] on [surface].
  FlareTimelineItem.of(FlareMessageData message, FlareMessageSurface surface)
    : this(
        id: message.id,
        senderId: message.senderId,
        atMs: message.sentAtMs,
        surface: surface,
      );

  final String id;
  final String senderId;

  /// The send time (epoch ms); 0 when unknown (starts no day).
  final int atMs;
  final FlareMessageSurface surface;
}

/// The row’s avatar, sender name and logical side. Centered rows draw none
/// of that chrome. A continuation keeps the avatar gutter.
FlareMessageRowPresentation flareMessageRowPresentation({
  required FlareTimelineItem item,
  required String currentUserId,
  required bool groupConversation,
  FlareMessageAlignment alignment = FlareMessageAlignment.split,
  FlareTimelineItem? previous,
  bool showIncomingAvatar = true,
  bool showSelfAvatar = true,
  bool showGroupSenderName = true,
}) {
  final self = item.senderId == currentUserId;
  final placement = self && alignment == FlareMessageAlignment.split
      ? FlareAvatarPlacement.trailing
      : FlareAvatarPlacement.leading;
  if (item.surface == FlareMessageSurface.centered) {
    return FlareMessageRowPresentation(avatarPlacement: placement);
  }
  final avatar = self ? showSelfAvatar : showIncomingAvatar;
  final grouped =
      alignment == FlareMessageAlignment.leading &&
      previous?.surface != FlareMessageSurface.centered &&
      previous?.senderId == item.senderId;
  return FlareMessageRowPresentation(
    showAvatar: avatar && !grouped,
    reserveAvatarSpace: avatar,
    showSenderName:
        placement == FlareAvatarPlacement.leading &&
        !grouped &&
        groupConversation &&
        showGroupSenderName,
    avatarPlacement: placement,
    tail: item.surface == FlareMessageSurface.bubble,
  );
}

/// The tier of a date pill's label (rules.datePill): the kit's today and
/// yesterday words, month and day this year, or the full date.
enum FlareTimelineDateLabel { today, yesterday, monthDay, yearMonthDay }

/// One row of a timeline: a date pill, the unread divider or a message.
sealed class FlareTimelineRow {
  const FlareTimelineRow();
}

final class FlareTimelineDateRow extends FlareTimelineRow {
  const FlareTimelineDateRow({required this.label, required this.atMs});
  final FlareTimelineDateLabel label;

  /// The first message of the day, which the label is formatted from.
  final int atMs;
}

/// The unread divider: the kit's unreadDivider words, no count.
final class FlareTimelineUnreadRow extends FlareTimelineRow {
  const FlareTimelineUnreadRow();
}

final class FlareTimelineMessageRow extends FlareTimelineRow {
  const FlareTimelineMessageRow({
    required this.index,
    required this.id,
    required this.presentation,
  });
  final int index;
  final String id;
  final FlareMessageRowPresentation presentation;
}

/// A local calendar day as one number (yyyymmdd): the device zone, or a fixed
/// offset ([utcOffsetMinutes], tests).
int flareLocalDayKey(int atMs, {int? utcOffsetMinutes}) {
  final at = utcOffsetMinutes == null
      ? DateTime.fromMillisecondsSinceEpoch(atMs)
      : DateTime.fromMillisecondsSinceEpoch(
          atMs + utcOffsetMinutes * 60000,
          isUtc: true,
        );
  return at.year * 10000 + at.month * 100 + at.day;
}

/// The label tier of a pill for a message sent at [atMs], seen at [nowMs].
FlareTimelineDateLabel flareTimelineDateLabel(
  int atMs,
  int nowMs, {
  int? utcOffsetMinutes,
}) {
  DateTime wall(int ms) => utcOffsetMinutes == null
      ? DateTime.fromMillisecondsSinceEpoch(ms)
      : DateTime.fromMillisecondsSinceEpoch(
          ms + utcOffsetMinutes * 60000,
          isUtc: true,
        );
  final at = wall(atMs);
  final now = wall(nowMs);
  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  if (sameDay(at, now)) return FlareTimelineDateLabel.today;
  final yesterday = utcOffsetMinutes == null
      ? DateTime(now.year, now.month, now.day - 1)
      : DateTime.utc(now.year, now.month, now.day - 1);
  if (sameDay(at, yesterday)) return FlareTimelineDateLabel.yesterday;
  return at.year == now.year
      ? FlareTimelineDateLabel.monthDay
      : FlareTimelineDateLabel.yearMonthDay;
}

/// The rows of a timeline (rules of the grouping vectors): a date label
/// before the first message and wherever the local day changes, the unread
/// divider right before [unreadFromId] (after that day's label), and every
/// message with its presentation.
List<FlareTimelineRow> flareTimelineRows(
  List<FlareTimelineItem> items, {
  required String currentUserId,
  required bool groupConversation,
  String? unreadFromId,
  bool showIncomingAvatar = true,
  bool showSelfAvatar = true,
  bool showGroupSenderName = true,
  int? nowMs,
  int? utcOffsetMinutes,
}) {
  final layout = flareTimelineLayout(
    items,
    unreadFromId: unreadFromId,
    utcOffsetMinutes: utcOffsetMinutes,
  );
  final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final rows = <FlareTimelineRow>[];
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    if (layout.dayStarts.contains(i)) {
      rows.add(
        FlareTimelineDateRow(
          label: flareTimelineDateLabel(
            item.atMs,
            now,
            utcOffsetMinutes: utcOffsetMinutes,
          ),
          atMs: item.atMs,
        ),
      );
    }
    if (i == layout.unreadIndex) rows.add(const FlareTimelineUnreadRow());
    rows.add(
      FlareTimelineMessageRow(
        index: i,
        id: item.id,
        presentation: flareMessageRowPresentation(
          item: item,
          currentUserId: currentUserId,
          groupConversation: groupConversation,
          showIncomingAvatar: showIncomingAvatar,
          showSelfAvatar: showSelfAvatar,
          showGroupSenderName: showGroupSenderName,
        ),
      ),
    );
  }
  return rows;
}

/// Where the separators of a timeline fall: the rows that open a local day
/// and the row the unread divider is drawn above (-1 for none).
({Set<int> dayStarts, int unreadIndex}) flareTimelineLayout(
  List<FlareTimelineItem> items, {
  String? unreadFromId,
  int? utcOffsetMinutes,
}) {
  final starts = <int>{};
  var previousDay = 0;
  for (var i = 0; i < items.length; i++) {
    final at = items[i].atMs;
    if (at <= 0) continue;
    final day = flareLocalDayKey(at, utcOffsetMinutes: utcOffsetMinutes);
    if (day != previousDay) starts.add(i);
    previousDay = day;
  }
  final unreadIndex = unreadFromId == null
      ? -1
      : items.indexWhere((item) => item.id == unreadFromId);
  return (dayStarts: starts, unreadIndex: unreadIndex);
}
