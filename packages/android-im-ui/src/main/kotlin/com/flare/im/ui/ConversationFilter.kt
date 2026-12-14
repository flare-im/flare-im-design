package com.flare.im.ui

/** The conversation tabs' stable values, independent of the displayed language. */
enum class ConversationFilter(val id: String) {
    All("all"),
    Unread("unread"),
    Mentioned("mentioned");

    companion object {
        fun fromId(id: String?): ConversationFilter = entries.firstOrNull { it.id == id } ?: All
    }
}

/** A muted conversation still belongs to Unread. Muting changes notifications, not reading state. */
private fun ConversationRowData.matches(filter: ConversationFilter): Boolean = when (filter) {
    ConversationFilter.All -> true
    ConversationFilter.Unread -> hasUnread
    ConversationFilter.Mentioned -> mentioned
}

/**
 * Preserve the source order, including the open [retainedId] even after reading it changes its filter match.
 * The host replaces that id on opening another conversation and clears it on every filter selection.
 */
fun filterConversations(
    rows: List<ConversationRowData>,
    filter: ConversationFilter,
    retainedId: String? = null,
): List<ConversationRowData> =
    if (filter == ConversationFilter.All) rows else rows.filter { it.id == retainedId || it.matches(filter) }

/** Count actual matches, never a retained read row. All and zero counts have no badge. */
fun conversationFilterBadge(rows: List<ConversationRowData>, filter: ConversationFilter): Int? =
    if (filter == ConversationFilter.All) null else rows.count { it.matches(filter) }.takeIf { it > 0 }

/** Scope is applied before the tabs, so tab counts and retained rows come from the same subset. */
enum class ConversationScope { All, Direct, Groups, Muted }

fun ConversationScope.rows(rows: List<ConversationRowData>): List<ConversationRowData> = when (this) {
    ConversationScope.All -> rows
    ConversationScope.Groups -> rows.filter { it.kind == FlareConversationKind.Group }
    ConversationScope.Direct -> rows.filter { it.kind == FlareConversationKind.Single }
    ConversationScope.Muted -> rows.filter { it.muted }
}
