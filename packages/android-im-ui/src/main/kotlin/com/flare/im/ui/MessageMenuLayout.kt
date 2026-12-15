package com.flare.im.ui

/** One message's actions in the sheet's and pointer menu's three sections (spec/message-menu-layout-vectors.json). */
data class FlareMessageMenuLayout(
    /** The icon row: at most four ids. */
    val quick: List<String>,
    /** Neutral rows. */
    val list: List<String>,
    /** The red section at the bottom. */
    val danger: List<String>,
)

private const val quickActionLimit = 4
private val quickPriority = listOf("resend", "reply", "forward", "save", "locate", "copy", "multiSelect", "pin", "unpin")
private val listOrder = listOf(
    "edit", "save", "cancelSave", "locate", "copy", "selectText", "multiSelect", "preview", "mark", "pin", "pinSelf", "unpin", "scan", "report",
)
private val dangerIds = listOf("recall", "deleteSelf", "deleteForMembers")

/**
 * Lays out the legal action ids (any order): the first four of the quick priority, the danger ids at the bottom,
 * every other id in list order and then unknown host or plugin ids in their input order. Nothing is added.
 */
fun flareLayoutMessageMenu(actions: List<String>): FlareMessageMenuLayout {
    val present = actions.toSet()
    val danger = dangerIds.filter { it in present }
    val quick = quickPriority.filter { it in present }.take(quickActionLimit)
    val placed = (quick + danger).toSet()
    val list = listOrder.filter { it in present && it !in placed } +
        present.filter { it !in placed && it !in listOrder && it !in quickPriority }
    return FlareMessageMenuLayout(quick, list, danger)
}

/** Keep the label, glyph and enabled state supplied with each id on both input surfaces. */
internal data class FlareMessageMenuSections(
    val quick: List<FlareMessageMenuEntry>,
    val list: List<FlareMessageMenuEntry>,
    val danger: List<FlareMessageMenuEntry>,
) {
    val isEmpty: Boolean get() = quick.isEmpty() && list.isEmpty() && danger.isEmpty()
}

internal fun messageMenuSections(entries: List<FlareMessageMenuEntry>): FlareMessageMenuSections {
    // An extra with the same id must not replace an earlier disabled action.
    val byId = entries.distinctBy { it.id }.associateBy { it.id }
    val layout = flareLayoutMessageMenu(byId.keys.toList())
    return FlareMessageMenuSections(
        layout.quick.map(byId::getValue),
        layout.list.map(byId::getValue),
        layout.danger.map(byId::getValue),
    )
}
