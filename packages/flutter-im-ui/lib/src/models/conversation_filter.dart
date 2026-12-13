import 'conversation_row_data.dart';

/// The conversation list filter: all, unread or mentioning me.
///
/// Unread counts muted conversations too: the navigation badge asks what is
/// calling me, the filter asks what I have not read.
enum FlareConversationFilter {
  all,
  unread,
  mentioned;

  bool matches(ConversationRowData row) => switch (this) {
    FlareConversationFilter.all => true,
    FlareConversationFilter.unread => row.unreadCount > 0,
    FlareConversationFilter.mentioned => row.mentioned,
  };
}

/// The rows [filter] keeps, in their order, plus the row [retainedId] names
/// even when it no longer matches (`spec/conversation-filter-vectors.json`,
/// the same rule in the four kits).
///
/// The host sets [retainedId] to the conversation it opens while a filter is
/// on, replaces it when another one opens and clears it when the person picks
/// a filter again, so a row read in the Unread view stays until they move on.
List<ConversationRowData> filterConversations(
  List<ConversationRowData> rows,
  FlareConversationFilter filter,
  String? retainedId,
) => [
  for (final row in rows)
    if (filter.matches(row) || row.id == retainedId) row,
];
