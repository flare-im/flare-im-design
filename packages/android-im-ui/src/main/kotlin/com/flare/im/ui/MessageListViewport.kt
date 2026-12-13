package com.flare.im.ui

import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.lazy.LazyListLayoutInfo
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.unit.dp

/*
 * The reading position (Vue `MessageList.vue` tail following). The list opens at the newest message, at the
 * bottom, and follows new messages while the reader is at the bottom or when a new message is their own. A
 * reader who scrolled up keeps their place and sees how many messages arrived below. Older messages loading
 * keep the visible message where it is. The list growing or shrinking keeps a reader at the bottom there.
 * Every scroll is instant: nothing animates, so reduced motion needs no exception.
 */

/** How far above the end still counts as "at the bottom" (`spec/message-list-paging-vectors.json` `atBottom`). */
internal val MessageListBottomSlack = MESSAGE_LIST_BOTTOM_WITHIN_DP.dp

/**
 * How the loaded messages changed since the last render (Vue `countPrependedItems` / `countAppendedItems`):
 * [prepended] messages came before the first one still loaded, [appended] after the last one still loaded.
 */
internal data class MessageListGrowth(val prepended: Int, val appended: List<FlareMessageData>)

/**
 * The change from the messages rendered before ([previousIds]) to [messages], or null when none is left in
 * common: the first render, another conversation, or a window replaced as a whole. Those open at the newest.
 */
internal fun messageListGrowth(previousIds: Set<String>, messages: List<FlareMessageData>): MessageListGrowth? {
    if (previousIds.isEmpty()) return null
    val first = messages.indexOfFirst { it.id in previousIds }
    if (first < 0) return null
    val last = messages.indexOfLast { it.id in previousIds }
    return MessageListGrowth(prepended = first, appended = messages.subList(last + 1, messages.size).toList())
}

/**
 * Whether messages added at the end take the reader to the newest one (Vue `shouldFollowAppendedBatch`): the
 * reader follows the tail or sits at the bottom, or one of the new messages is the reader's own.
 */
internal fun messageListFollowsAppend(followTail: Boolean, atBottom: Boolean, appended: List<FlareMessageData>, currentUserId: String): Boolean =
    appended.isNotEmpty() && (followTail || atBottom || appended.any { it.senderId == currentUserId })

/** How many loaded messages are newer than [anchorId], the newest message when the reader left the bottom. */
internal fun messageListBelowCount(messages: List<FlareMessageData>, anchorId: String?): Int {
    if (anchorId == null) return 0
    val index = messages.indexOfLast { it.id == anchorId }
    return if (index < 0) 0 else messages.size - 1 - index
}

/** What the reading position reads from one layout of the list. */
internal data class MessageListViewport(
    val firstKey: Any?,
    val firstOffset: Int,
    val lastIndex: Int,
    val lastKey: Any?,
    val lastEnd: Int,
    val lastSize: Int,
    val totalRows: Int,
    val viewportEnd: Int,
    val viewportSize: Int,
    val scrolling: Boolean,
) {
    /** The last row is laid out and ends inside the viewport. */
    val atEnd: Boolean get() = totalRows == 0 || (lastIndex == totalRows - 1 && lastEnd <= viewportEnd)

    /** The last row is laid out and ends within [slackPx] of the viewport's end. */
    fun atBottom(slackPx: Int): Boolean = totalRows == 0 || (lastIndex == totalRows - 1 && lastEnd <= viewportEnd + slackPx)

    /** How far the end of the list is below the viewport's end, in pixels: unknown (infinite) while the last row is not laid out. */
    val fromBottomPx: Float
        get() = when {
            totalRows == 0 -> 0f
            lastIndex == totalRows - 1 -> maxOf(0, lastEnd - viewportEnd).toFloat()
            else -> Float.POSITIVE_INFINITY
        }
}

/** The first row moved between two layouts. */
internal fun messageListViewportMoved(previous: MessageListViewport?, current: MessageListViewport): Boolean =
    previous != null && (previous.firstKey != current.firstKey || previous.firstOffset != current.firstOffset)

internal fun messageListViewport(info: LazyListLayoutInfo, scrolling: Boolean): MessageListViewport {
    val first = info.visibleItemsInfo.firstOrNull()
    val last = info.visibleItemsInfo.lastOrNull()
    return MessageListViewport(
        firstKey = first?.key,
        firstOffset = first?.offset ?: 0,
        lastIndex = last?.index ?: -1,
        lastKey = last?.key,
        lastEnd = last?.let { it.offset + it.size } ?: 0,
        lastSize = last?.size ?: 0,
        totalRows = info.totalItemsCount,
        viewportEnd = info.viewportEndOffset - info.afterContentPadding,
        viewportSize = info.viewportSize.height,
        scrolling = scrolling,
    )
}

/** What one new layout of the list asks of the reading position. */
internal enum class MessageListTailAction {
    None,
    /** The reader scrolled to the bottom: follow new messages again. */
    Follow,
    /** The reader scrolled away from the bottom: keep the place and count what arrives below. */
    Browse,
    /** The list grew or shrank (a taller last message, the keyboard, a resize) under a reader at the bottom: back to the end. */
    SettleAtEnd,
}

/**
 * The action for the layout [current] after [previous]. A scroll the reader makes (the first row moved while a
 * scroll is in progress) decides between following and browsing; the kit's own jumps move without a scroll in
 * progress and decide nothing. A jump to a [located] message is the reader's move all the same: animated it is a
 * scroll in progress, but with animations off it lands at once, and it must still leave the bottom rather than be
 * pulled back to it. A change of the list's size, its rows or its last row keeps a following reader at the end;
 * the reader letting go of a scroll does not.
 */
internal fun messageListTailAction(
    previous: MessageListViewport?,
    current: MessageListViewport,
    followTail: Boolean,
    slackPx: Int,
    located: Boolean = false,
): MessageListTailAction {
    val moved = messageListViewportMoved(previous, current)
    if (moved && (current.scrolling || located)) return if (current.atBottom(slackPx)) MessageListTailAction.Follow else MessageListTailAction.Browse
    val resized = previous == null || previous.totalRows != current.totalRows || previous.viewportSize != current.viewportSize ||
        previous.lastKey != current.lastKey || previous.lastSize != current.lastSize
    return if (resized && followTail && !current.atEnd && !current.scrolling) MessageListTailAction.SettleAtEnd else MessageListTailAction.None
}

/**
 * The row to keep in place while older messages load: of the rows laid out before ([visible], key and offset
 * from the viewport's top, in order), the first message row that is still loaded, as its new row index and
 * that offset. Null when none of them is.
 */
internal fun messageListReadingAnchor(visible: List<Pair<Any, Int>>, rowIndexById: Map<String, Int>): Pair<Int, Int>? {
    for ((key, offset) in visible) {
        val index = (key as? String)?.let(rowIndexById::get) ?: continue
        return index to offset
    }
    return null
}

/** The reading position of one open conversation. */
@Stable
internal class MessageListTail {
    /** Follow new messages: the reader is at the bottom, or the conversation just opened. */
    var followTail by mutableStateOf(true)

    /** The newest message when the reader left the bottom; the messages after it are counted below. */
    var anchorId by mutableStateOf<String?>(null)

    /** The messages of the last render and their ids. */
    var rendered: List<FlareMessageData>? = null
    var renderedIds: Set<String> = emptySet()

    /** The reader asked for older messages (the kit's load-older control); the next prepend keeps their place. */
    var olderRequested = false

    /** The window has been detached since the rows last changed: rows appended now are a newer page. */
    var detached = false

    /** The reader asked for the latest messages: the window the host replaces this one with opens at its newest. */
    var jumpRequested = false

    /** The list is about to jump to a located message; the move that lands it decides like the reader's scroll. */
    var located = false

    /** The host's name for the window of the last render ([MessageList]'s `windowId`). */
    var renderedWindowId: String? = null

    /**
     * The window was replaced and the reader has not dragged since: the list asks for no page by itself. Neither the
     * list placing the new window nor a locate landing near an end is the reader moving (`locateAfterReplace`).
     */
    var requestsHeld = false

    /**
     * The row a locate took the reader to, until the reader drags: a page that lands meanwhile keeps it where the
     * locate put it, in the middle.
     */
    var locatedId: String? = null

    /** Pixels to scroll back once the list has [shiftRows] rows: an anchor that sat below the viewport's top. */
    var shift = 0
    var shiftRows = -1

    fun follow() { followTail = true; anchorId = null; locatedId = null }

    fun browse(newestId: String?) { followTail = false; if (anchorId == null) anchorId = newestId }

    /**
     * The host handed a new window ([messageListWindowReplaced]): it opens at its newest row, nothing of the reader's
     * place in the old one applies, and the list asks for nothing by itself until the reader drags it.
     */
    fun openReplaced(messages: List<FlareMessageData>, hasNewer: Boolean) {
        jumpRequested = false
        rendered = messages
        renderedIds = messages.mapTo(HashSet(messages.size)) { it.id }
        detached = hasNewer
        olderRequested = false
        shift = 0
        shiftRows = -1
        requestsHeld = true
        follow()
        // The bottom of a detached window is not the latest message: nothing arrives there to follow.
        if (hasNewer) followTail = false
    }

    /** A move of the list may ask for pages: always, except in a replaced window the reader has not dragged yet. */
    fun mayAsk(): Boolean = !requestsHeld

    /** The reader's own drag: their place is theirs again, not the located row's, and so is paging. */
    fun readerDragged() {
        requestsHeld = false
        locatedId = null
    }

    /**
     * The row to keep in place while older rows land above: the located row while a locate holds the reader there
     * (in the middle, where the locate puts it, even if the scroll is still on its way), else [readerRowId], the
     * first row the reader sees. Null when neither is still loaded.
     */
    fun prependAnchorId(readerRowId: String?, loaded: (String) -> Boolean): String? =
        locatedId?.takeIf(loaded) ?: readerRowId?.takeIf(loaded)
}

/** The lazy list key of the `footer` slot's item. */
internal const val MESSAGE_LIST_FOOTER_KEY = "flare-timeline-footer"

/** Scrolls to the very end of [rows] rows: the last row's bottom at the viewport's bottom, even when it is taller than the viewport. */
internal suspend fun LazyListState.scrollToMessageListEnd(rows: Int) {
    if (rows <= 0) return
    scrollToItem(rows - 1)
    val info = layoutInfo
    val last = info.visibleItemsInfo.lastOrNull() ?: return
    val overflow = last.offset + last.size - (info.viewportEndOffset - info.afterContentPadding)
    if (last.index == rows - 1 && overflow > 0) scrollBy(overflow.toFloat())
}
