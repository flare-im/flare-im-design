package com.flare.im.ui

/** A section of the global search page (spec/global-search-layout-vectors.json). */
enum class FlareSearchSectionKind { RecentConversations, Friends, Groups, Messages, Services }

data class FlareSearchSection(val kind: FlareSearchSectionKind, val ids: List<String>)

internal const val RECENT_CONVERSATION_LIMIT = 6

data class FlareGlobalSearchLayout(
    val sections: List<FlareSearchSection>,
    /** The add-friend and service-center shortcuts follow recent conversations on a blank query. */
    val quickAccess: Boolean,
    /** Show the directory lookup row. Only activating it starts a remote search. */
    val lookup: Boolean,
    /** A non-empty query with no local hit. Say only this device was searched. */
    val localEmpty: Boolean,
)

private val resultOrder = listOf(
    FlareSearchSectionKind.Friends,
    FlareSearchSectionKind.Groups,
    FlareSearchSectionKind.Messages,
    FlareSearchSectionKind.Services,
)

/** Preserve the host's ranking. A blank query shows at most six conversations and the shortcuts. */
fun flareLayoutGlobalSearch(
    query: String,
    results: Map<FlareSearchSectionKind, List<String>>,
    recentConversations: List<String>,
): FlareGlobalSearchLayout {
    if (query.isBlank()) {
        val sections = if (recentConversations.isEmpty()) emptyList() else listOf(
            FlareSearchSection(FlareSearchSectionKind.RecentConversations, recentConversations.take(RECENT_CONVERSATION_LIMIT)),
        )
        return FlareGlobalSearchLayout(sections, quickAccess = true, lookup = false, localEmpty = false)
    }
    val sections = resultOrder.mapNotNull { kind ->
        results[kind]?.takeIf { it.isNotEmpty() }?.let { FlareSearchSection(kind, it) }
    }
    return FlareGlobalSearchLayout(sections, quickAccess = false, lookup = true, localEmpty = sections.isEmpty())
}
