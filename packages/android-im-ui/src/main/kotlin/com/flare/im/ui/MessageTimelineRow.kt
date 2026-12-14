package com.flare.im.ui

import androidx.compose.foundation.lazy.LazyListState
import java.time.ZoneId

/** Where a quote tap in [MessageList] goes. */
internal sealed interface MessageLocateTarget {
    /** The quoted message is loaded: scroll to its row. */
    data class Row(val index: Int) : MessageLocateTarget

    /** Not loaded: the host finds it (it may load older messages). */
    data object Host : MessageLocateTarget
}

/**
 * A loaded quoted row is scrolled to without asking the host; an unloaded one is the host's
 * when it locates messages; otherwise the quote locates nothing (null). [quotedId] is the quoted
 * message's core id, and [rowIndexById] is [messageRowIndexByAnyId], which is what makes a row this
 * device sent — keyed by its client id — answer to the core id the quote carries.
 */
internal fun messageLocateTarget(quotedId: String, rowIndexById: Map<String, Int>, hostLocates: Boolean): MessageLocateTarget? =
    rowIndexById[quotedId]?.let { MessageLocateTarget.Row(it) } ?: MessageLocateTarget.Host.takeIf { hostLocates }

/** Hidden rows can anchor reading position, but a quote tap or programmatic jump must not locate them. */
internal fun messageLocatableRows(ids: Map<String, Int>, canLocate: ((String) -> Boolean)?): Map<String, Int> =
    if (canLocate == null) ids else ids.filterKeys(canLocate)

/**
 * Every id a row answers to, mapped to the row it is: the row's own [FlareMessageData.id], plus the id the
 * core knows that message by ([FlareMessageData.serverId]) whenever the two differ.
 *
 * A quote carries one id — the quoted message's core id — while a message this device sent is drawn on a row
 * keyed by its client id. Matching only the row id is what makes a quote of your own message read as "that
 * message is gone" while it is on screen. A row's own id always wins: a core id never displaces one.
 *
 * This is the whole matching rule, written once. The tap inside the list ([messageLocateTarget]) and the host
 * outside it ([FlareMessageListState.scrollToMessage]) both read this one map, so they cannot disagree.
 */
internal fun messageRowIndexByAnyId(rows: List<MessageTimelineRow>, messages: List<FlareMessageData>): Map<String, Int> =
    buildMap {
        rows.forEachIndexed { index, row ->
            if (row is MessageTimelineRow.Message) put(row.key, index)
        }
        rows.forEachIndexed { index, row ->
            if (row !is MessageTimelineRow.Message) return@forEachIndexed
            val coreId = messages.getOrNull(row.index)?.serverId
            if (!coreId.isNullOrEmpty() && !containsKey(coreId)) put(coreId, index)
        }
    }

/**
 * Where a located row sits: in the middle of the viewport, which is where the other three kits put it
 * (`scrollIntoView({ block: "center" })`, `ensureVisible(alignment: 0.5)`, `scrollTo(anchor: .center)`).
 * A lazy list is told the offset from the viewport's start, so centring is a negative one: the row's top
 * sits that far below the top edge. A row at least as tall as the viewport starts at the top — there is
 * nothing to centre, and pushing it down would only hide its beginning.
 */
internal fun centeredRowOffset(viewportSize: Int, rowSize: Int): Int =
    if (rowSize <= 0 || viewportSize <= rowSize) 0 else -((viewportSize - rowSize) / 2)

/**
 * How tall the row at a locate target is: its own height when the list is already drawing it, otherwise
 * the average of the rows it is drawing, otherwise nothing. The estimate only aims the first scroll; the
 * row's real height is known once it is laid out, and [scrollToLocatedRow] corrects from there.
 */
internal fun estimatedRowSize(visibleSizes: List<Int>, exact: Int?): Int = when {
    exact != null && exact > 0 -> exact
    visibleSizes.isEmpty() -> 0
    else -> visibleSizes.sum() / visibleSizes.size
}

/**
 * The one scroll a located message gets, whoever asked for it — a tapped quote inside the list or the host
 * through [FlareMessageListState.scrollToMessage]. Animated, and at once when the reader asked for reduced
 * motion; scrolling away from the bottom is what stops the list following the newest message.
 */
internal suspend fun LazyListState.scrollToLocatedRow(index: Int, reducedMotion: Boolean) {
    val visible = layoutInfo.visibleItemsInfo
    val aimed = centeredRowOffset(
        viewportSizeOf(layoutInfo),
        estimatedRowSize(visible.map { it.size }, visible.firstOrNull { it.index == index }?.size),
    )
    if (reducedMotion) scrollToItem(index, aimed) else animateScrollToItem(index, aimed)
    // Now that the row is laid out its height is known: correct silently rather than animate twice.
    val laidOut = layoutInfo.visibleItemsInfo.firstOrNull { it.index == index } ?: return
    val exact = centeredRowOffset(viewportSizeOf(layoutInfo), laidOut.size)
    if (exact != aimed) scrollToItem(index, exact)
}

/** The viewport's own length, without the content padding a lazy list reports around it. */
internal fun viewportSizeOf(info: androidx.compose.foundation.lazy.LazyListLayoutInfo): Int =
    info.viewportEndOffset - info.viewportStartOffset

/** One row of the timeline: a day's date label, the unread divider, or a message. [contentType] lets the lazy list reuse rows of a kind. */
internal sealed interface MessageTimelineRow {
    val key: String
    val contentType: String

    data class Day(override val key: String, val label: String) : MessageTimelineRow {
        override val contentType get() = "day"
    }

    data class Unread(override val key: String) : MessageTimelineRow {
        override val contentType get() = "unread"
    }

    data class Message(
        override val key: String,
        val index: Int,
        val surface: FlareMessageSurface = FlareMessageSurface.Bubble,
    ) : MessageTimelineRow {
        override val contentType get() = "message"
    }
}

/** A date label starts each local day. At the unread boundary its divider follows that label. */
internal fun messageTimelineRows(
    messages: List<FlareMessageData>,
    unreadFromId: String?,
    zone: ZoneId,
    surfaces: List<FlareMessageSurface>? = null,
    dayLabel: (epochMs: Long) -> String,
): List<MessageTimelineRow> = buildList(messages.size + 2) {
    var previousDay: Long? = null
    messages.forEachIndexed { index, message ->
        if (message.sentAtMs > 0) {
            val day = flareLocalEpochDay(message.sentAtMs, zone)
            if (day != previousDay) add(MessageTimelineRow.Day("day:${message.id}", dayLabel(message.sentAtMs)))
            previousDay = day
        }
        if (message.id == unreadFromId) add(MessageTimelineRow.Unread("unread:${message.id}"))
        add(MessageTimelineRow.Message(message.id, index, surfaces?.get(index) ?: flareMessageSurface(message)))
    }
}
