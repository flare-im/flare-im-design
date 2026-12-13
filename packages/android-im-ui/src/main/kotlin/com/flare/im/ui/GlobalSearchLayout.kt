package com.flare.im.ui

/** A section of the global search page (spec/global-search-layout-vectors.json). */
enum class FlareSearchSectionKind { Recent, Friends, Groups, Messages, Services }

data class FlareSearchSection(val kind: FlareSearchSectionKind, val ids: List<String>)

data class FlareGlobalSearchLayout(
    val sections: List<FlareSearchSection>,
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

/** Show recent queries for blank input. Otherwise preserve the host's ranking within each local section. */
fun flareLayoutGlobalSearch(
    query: String,
    results: Map<FlareSearchSectionKind, List<String>>,
    recent: List<String>,
): FlareGlobalSearchLayout {
    if (query.isBlank()) {
        val sections = if (recent.isEmpty()) emptyList() else listOf(FlareSearchSection(FlareSearchSectionKind.Recent, recent))
        return FlareGlobalSearchLayout(sections, lookup = false, localEmpty = false)
    }
    val sections = resultOrder.mapNotNull { kind ->
        results[kind]?.takeIf { it.isNotEmpty() }?.let { FlareSearchSection(kind, it) }
    }
    return FlareGlobalSearchLayout(sections, lookup = true, localEmpty = sections.isEmpty())
}
