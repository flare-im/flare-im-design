package com.flare.im.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.unit.dp
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.IntOffset
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import kotlinx.coroutines.launch
import kotlin.math.roundToInt
import java.time.ZoneId

/**
 * Long-press opens the message menu only outside multi-select mode (in
 * multi-select the whole row is tap-to-toggle instead) — same as Flutter.
 */
internal fun messageListLongPressEnabled(multiSelectMode: Boolean, hasLongPress: Boolean): Boolean =
    hasLongPress && !multiSelectMode

/**
 * The message thread — grouping, media state. Spec: Message/MessageList
 * (`MessageList`). `LazyColumn` is virtualised (O(visible)); order is
 * oldest→newest. The host feeds [messages] from the timeline view.
 *
 * Reading position: the list opens at the newest message, at the bottom (a short conversation sits at the
 * bottom too), also when [conversationId] changes. New messages keep a reader at the bottom there, and take the
 * reader to the newest when one of them is their own; a reader who scrolled up keeps their place and sees
 * [ScrollToLatest] with the number of messages below (tap: the newest). Loading older messages keeps the visible
 * message in place, and a keyboard, a resize or a growing last message keeps a reader at the bottom there. No
 * scroll animates.
 *
 * Paging (`spec/message-list-paging-vectors.json`): the older end above the timeline and, for a window detached from
 * the latest ([hasNewer]), the newer end below it draw a spinner while loading, else the error and the load or retry
 * button. The list asks for a page by itself ([onLoadOlder], [onLoadNewer]) when the reader moves within 160 dp of
 * that edge. A detached window shows [ScrollToLatest] without a count, which asks the host for the latest window
 * ([onJumpToLatest]); that window opens at its newest message. A newer page read into a detached window keeps the
 * reader on the rows they are reading. A window the host replaces as a whole (`windows`: [windowId] changed, the
 * latest window the reader asked for, or no row left in common) opens at its newest row, keeps nothing of the
 * reader's place in the old one, and asks for no page by itself until the reader drags it. A located row stays where
 * the locate put it until the reader drags: a page that lands meanwhile keeps it in the middle (`locateAfterReplace`).
 *
 * Multi-select (names shared with Flutter/iOS): [multiSelectMode] + [selectedIds]
 * are host state; [onToggleSelect] receives the message id. While in
 * multi-select mode [onMessageLongPress] and [messageMenu] are suppressed.
 *
 * Quotes: a quote names its original by that message's core id ([FlareReplyTarget.messageId]). Tapping it
 * scrolls a loaded original into view (animated, at once under reduced motion) and calls [onLocateMessage]
 * if the original is missing or [canLocateMessage] rejects it. A row counts as loaded when the quoted id is
 * its [FlareMessageData.id] **or** its [FlareMessageData.serverId], so a message this device sent — drawn
 * on a row keyed by its client id — is recognised without the host translating anything. A quote locates
 * nothing — and is plain text — when neither applies. A host that reads the missing history then asks this
 * list to show it, through the same scroll and the same two-id rule, with
 * [FlareMessageListState.scrollToMessage] on the [state] it passed here.
 *
 * Days: a [DatePill] (today, yesterday, then the locale date) opens the first dated message and
 * each new local calendar day. [unreadFromId] draws the [UnreadDivider] above that message, after
 * its date pill; keep it fixed while the conversation stays open.
 *
 * Media: [onMediaAction] takes every media tap. Without it the list previews images and plays videos
 * full screen and plays voice messages in their bubbles, one at a time; playback stops when the list
 * leaves composition or the screen stops. A file tap goes to [onOpenFile]. [onMediaDownload] is the download key of the
 * image preview, the video player and a file card; without it none has one. A tapped picture opens the conversation's
 * gallery — every picture of [messages] in timeline order — and the key downloads the picture on screen with the message
 * it belongs to; a video's key downloads that video, a file card's key that file.
 *
 * Download state: [mediaDownloadStates] (by [flareMediaDownloadStateKey]) is where each message's media stands on this device, and every
 * key follows it — in the bubble and in a preview or player that is open, which never has to close to catch up: a
 * download key, its progress while the download runs, and once the media is saved a folder that calls [onMediaReveal]
 * with the message and the content (the host shows the file in its folder, or passes Moved if it is gone).
 *
 * Links: a link in a text message and a link card go to [onOpenLink]; without it the kit opens only a safe
 * web address ([safeExternalUrl]) with the platform opener, and never another scheme.
 */
@Suppress("NAME_SHADOWING")
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun MessageList(
    messages: List<FlareMessageData>,
    currentUserId: String,
    conversationKind: FlareConversationKind = FlareConversationKind.Single,
    loading: Boolean = false,
    loadingOlder: Boolean = false,
    mediaDownloadStates: Map<String, FlareMediaDownloadState> = emptyMap(),
    emptyText: String? = null,
    /**
     * Replaces the whole empty state, for a timeline that is empty for a reason only the host knows.
     * [emptyText] stays the shorthand for changing only the line.
     */
    empty: (@Composable () -> Unit)? = null,
    onMessageLongPress: (FlareMessageMenuScope.(FlareMessageData) -> Unit)? = null,
    onMediaAction: ((FlareMessageData, FlareMessageContent) -> Unit)? = null,
    onResend: ((FlareMessageData) -> Unit)? = null,
    hasOlder: Boolean = false,
    olderError: String? = null,
    loadOlderText: String? = null,
    onLoadOlder: (() -> Unit)? = null,
    /**
     * The window is detached from the latest messages (it was opened around a message): there is newer history past
     * its last row. The list then draws its newer end below the timeline, asks for newer pages as the reader nears the
     * bottom ([onLoadNewer]) and offers the way back to the latest ([onJumpToLatest]). Left at the defaults the list
     * draws no newer end, never asks for newer and keeps only the new-messages key.
     */
    hasNewer: Boolean = false,
    loadingNewer: Boolean = false,
    newerError: String? = null,
    onLoadNewer: (() -> Unit)? = null,
    /** The back-to-latest key of a detached window: the host replaces the window with the latest messages. */
    onJumpToLatest: (() -> Unit)? = null,
    /**
     * The host's name for the window it hands the list (the core timeline view's `viewId`). When it changes from one
     * name to another the window was replaced as a whole, even where the two share rows. Without it a window is
     * replaced when no row is left in common.
     */
    windowId: String? = null,
    /**
     * Whether the reader is at the bottom of the window (`spec/message-list-paging-vectors.json` `atBottom`): the end of
     * the timeline at most 80 dp below the viewport. Called when the answer changes and once after the first layout of
     * each conversation. A window replaced without the reader asking for it and a locate answer false until the reader
     * drags the list, goes to the newest row (the new-messages key, a message of their own) or gets the latest window
     * they asked for. It is the bottom of the window shown, attached to the latest or not (Vue `atBottomChange`).
     */
    onAtBottomChange: ((Boolean) -> Unit)? = null,
    conversationId: String? = null,
    state: FlareMessageListState = rememberFlareMessageListState(),
    multiSelectMode: Boolean = false,
    selectedIds: Set<String> = emptySet(),
    onToggleSelect: ((String) -> Unit)? = null,
    onSwipeReply: ((FlareMessageData) -> Unit)? = null,
    showIncomingAvatar: Boolean = true,
    showSelfAvatar: Boolean = true,
    showGroupSenderName: Boolean = true,
    /** Reaction pill tap (toggle the current user's reaction). */
    onReact: ((FlareMessageData, String) -> Unit)? = null,
    /** Which ids the host can still show in this revision, including for a programmatic locate. */
    canLocateMessage: ((String) -> Boolean)? = null,
    onLocateMessage: ((String) -> Unit)? = null,
    onOpenFile: ((FlareMessageData, FlareFileContent) -> Unit)? = null,
    unreadFromId: String? = null,
    onOpenLink: ((String) -> Unit)? = null,
    /** A tapped poll option (message, option index); without it polls are read-only. */
    onVote: ((FlareMessageData, Int) -> Unit)? = null,
    /** A tapped task checkbox (message, the done state asked for); without it tasks are read-only. */
    onTaskToggle: ((FlareMessageData, Boolean) -> Unit)? = null,
    /** A tapped contact card (message, the user id it shares), for the host to open the profile; before [onMediaAction]. */
    onCardOpen: ((FlareMessageData, String) -> Unit)? = null,
    /** A tapped location (message, the location); before [onMediaAction]. Without either the card opens the map app. */
    onLocationOpen: ((FlareMessageData, FlareLocationContent) -> Unit)? = null,
    /**
     * The download key of the image preview (the message a picture belongs to, and the picture), of the video player
     * (the message, and the video) and of a file card (the message, and the file); without it none has one.
     */
    onMediaDownload: ((FlareMessageData, FlareMessageContent) -> Unit)? = null,
    /**
     * The folder key the download key becomes once [mediaDownloadStates] says a message's media is saved: the message,
     * and the content (the picture on screen in the gallery); the host shows the file in its folder.
     */
    onMediaReveal: ((FlareMessageData, FlareMessageContent) -> Unit)? = null,
    onRetryImage: (suspend (FlareImageGalleryItem) -> FlareImageContent?)? = null,
    /**
     * The timeline gallery shows the picture at [index] of message [messageId]: called when it opens and each time it
     * pages to another picture, so the host asks the core to prefetch around it (`view.timeline.prefetch_gallery`).
     */
    onGalleryShow: ((messageId: String, index: Int) -> Unit)? = null,
    /**
     * Host content under the newest message, scrolling with the timeline — the contract's `footer` slot,
     * as on Vue. The typing indicator lives here: it belongs to the conversation, not to the composer, and
     * a reader scrolled up must not be told someone is typing at a row they are not looking at.
     */
    footer: (@Composable () -> Unit)? = null,
    /** The read summary key of an own group message: the message's core id, for the host to open its read list. */
    onReadReceiptOpen: ((String) -> Unit)? = null,
    /** A tapped avatar: the host opens the sender's profile. */
    onAvatarTap: ((FlareMessageData) -> Unit)? = null,
    /** The same legal actions as long press. Composed only for the active pointer or keyboard row. */
    messageMenu: (@Composable FlareMessageMenuScope.(FlareMessageData) -> FlareMessageMenu?)? = null,
    /** A reason blocks the failed badge and row retry action even if a callback is present. */
    resendDisabledReason: String? = null,
    /** Fresh profile photos by sender id. Actions and media always receive the original message. */
    senderAvatars: Map<String, String> = emptyMap(),
    /** Null while offline. Only an explicit tap on an incoming, active card can request the body. */
    onOpenEphemeral: ((FlareMessageData) -> Unit)? = null,
) {
    val listState = state.listState
    // The `footer` slot is an item of its own, so every count that means "how many items does the list
    // have" must include it. `LazyListLayoutInfo.totalItemsCount` already does; the two places that count
    // rows by hand did not, and a scroll-to-newest that stops one item short is invisible until a footer
    // exists to stop short of.
    val footerRows = if (footer == null) 0 else 1
    val strings = flareStrings()
    val emptyText = emptyText ?: strings.messageListEmpty
    val loadOlderText = loadOlderText ?: strings.messageListLoadOlder
    val colors = flareColors()
    val reducedMotion = flareReducedMotion()
    val haptics = LocalHapticFeedback.current
    val view = LocalView.current
    val keyboard = LocalSoftwareKeyboardController.current
    val scope = rememberCoroutineScope()
    // Date pills speak the kit's language, not the device's.
    val locale = flareLocale()
    // Resolve every row's surface once, including the host's registered content.
    val registered = flareContentSurfaces()
    val mayHoldEmoji = remember(messages) { messages.any { (it.content as? FlareTextContent)?.text?.let(::flareMayHoldEmojiTokens) == true } }
    val catalogLoaded = if (mayHoldEmoji) rememberCatalogLoaded() else false
    val surfaces = remember(messages, registered, catalogLoaded) {
        val known: (String) -> Boolean = if (catalogLoaded) FlareEmojiStickerCatalog::hasEmojiKey else { _ -> false }
        messages.map { flareMessageSurface(it, registered, known) }
    }
    val rows = remember(messages, surfaces, unreadFromId, strings.today, strings.yesterday, locale) {
        val zone = ZoneId.systemDefault()
        val now = System.currentTimeMillis()
        messageTimelineRows(messages, unreadFromId, zone, surfaces) { epochMs ->
            FlareTimeFormat.timelineDateLabel(epochMs, strings.today, strings.yesterday, locale, now, zone)
        }
    }
    // Both ids of every row, so a quote that names the core id and one that names the row id find the same row.
    val rowIndexById = remember(rows, messages) { messageRowIndexByAnyId(rows, messages) }
    val locatable = remember(rowIndexById, canLocateMessage) { messageLocatableRows(rowIndexById, canLocateMessage) }
    // The host's handle answers `scrollToMessage` from the rows of the composition that just ran, and answers
    // false once this list is gone. Attaching in a side effect keeps it in step with what was actually laid out.
    val handleOwner = remember(state) { Any() }
    // The mark a located row wears (`spec/locate-highlight-vectors.json`): the list owns the clock, and the
    // row it names draws the ring. One row at a time — a second jump restarts the clock on the new row, and
    // the first row's window ends with it rather than clearing the second.
    var locatedRowId by remember(state) { mutableStateOf<String?>(null) }
    val locateClock = remember(state) { Animatable(LOCATE_HIGHLIGHT_DURATION_MS.toFloat()) }
    val markLocated: (String) -> Unit = { rowId ->
        // What a screen reader is told when a jump lands. The ring tells everyone else; a reader who
        // cannot see it gets the same fact in words — which row, and what it says — from the one summary
        // a reply strip would show.
        messages.firstOrNull { it.id == rowId || it.serverId == rowId }?.let { message ->
            view.announceForAccessibility(flareLocatedAnnouncement(message, strings))
        }
        locatedRowId = rowId
        scope.launch {
            locateClock.snapTo(0f)
            locateClock.animateTo(
                LOCATE_HIGHLIGHT_DURATION_MS.toFloat(),
                tween(LOCATE_HIGHLIGHT_DURATION_MS, easing = LinearEasing),
            )
            locatedRowId = null
        }
    }
    // Reading position: decide what this change of the messages does before the new rows are measured.
    val tail = remember(conversationId) { MessageListTail() }
    // Whether the reader is at the bottom (`atBottom`): one report per conversation, so another one answers again.
    val bottom = remember(conversationId) { MessageListBottomReport() }
    val currentOnAtBottomChange by rememberUpdatedState(onAtBottomChange)
    val tellBottom: (Boolean?) -> Unit = { answer -> if (answer != null) currentOnAtBottomChange?.invoke(answer) }
    val markLocatedRow: (Int) -> Unit = { index ->
        tail.located = true
        (rows.getOrNull(index) as? MessageTimelineRow.Message)?.let {
            tail.locatedId = it.key
            markLocated(it.key)
        }
        tellBottom(bottom.located())
    }
    val media = key(conversationId) { rememberFlareMediaHost() }
    SideEffect {
        state.attach(handleOwner, locatable, reducedMotion, markLocatedRow, media.voice, hasNewer,
            serverId = { index -> (rows.getOrNull(index) as? MessageTimelineRow.Message)?.let { messages[it.index].serverId } },
            onRestore = {
                tail.readerDragged()
                tail.browse(messages.lastOrNull()?.id)
                tellBottom(bottom.located())
            },
        )
    }
    DisposableEffect(state, handleOwner) { onDispose { state.detach(handleOwner) } }
    var requested by remember(conversationId) { mutableStateOf(false) }
    var requestedNewer by remember(conversationId) { mutableStateOf(false) }
    // A page that settles, a first or last row that changes, or a new error lets that end ask again. Settled as the
    // composition is applied, before the layout that follows: the layout of a page that just landed may ask for the
    // next one (`fill`), and an effect launched for it could run after that layout.
    val settle = remember(conversationId) { MessageListRequestSettle() }
    SideEffect {
        if (settle.older(loadingOlder, messages.firstOrNull()?.id, olderError) && !loadingOlder) requested = false
        if (settle.newer(loadingNewer, messages.lastOrNull()?.id, newerError) && !loadingNewer) requestedNewer = false
    }
    // The two ends of the window (spec/message-list-paging-vectors.json): one rule above and below the timeline.
    val olderEnd = MessageListEnd(hasOlder, loadingOlder, olderError, handled = onLoadOlder != null)
    val newerEnd = MessageListEnd(hasNewer, loadingNewer, newerError, handled = onLoadNewer != null)
    // Each answers whether it asked: one already asked and not settled asks nothing.
    val askOlder: (Boolean) -> Boolean = { retry ->
        val asks = !requested && !loadingOlder && hasOlder && onLoadOlder != null && (retry || !olderEnd.failed)
        if (asks) { requested = true; tail.olderRequested = true; onLoadOlder?.invoke() }
        asks
    }
    val askNewer: (Boolean) -> Boolean = { retry ->
        val asks = !requestedNewer && !loadingNewer && hasNewer && onLoadNewer != null && (retry || !newerEnd.failed)
        if (asks) { requestedNewer = true; onLoadNewer?.invoke() }
        asks
    }
    val currentOlderEnd by rememberUpdatedState(olderEnd)
    val currentNewerEnd by rememberUpdatedState(newerEnd)
    val currentAskOlder by rememberUpdatedState(askOlder)
    val currentAskNewer by rememberUpdatedState(askNewer)
    val currentHasNewer by rememberUpdatedState(hasNewer)

    val density = LocalDensity.current
    val slackPx = with(density) { MessageListBottomSlack.roundToPx() }
    SideEffect {
        if (hasNewer) tail.detached = true
        val previousWindowId = tail.renderedWindowId
        tail.renderedWindowId = windowId
        val previousRows = tail.rendered
        if ((previousRows !== messages || previousWindowId != windowId || (tail.jumpRequested && !hasNewer)) &&
            messageListWindowReplaced(
                previousRows.orEmpty().map { it.id }, messages.map { it.id },
                jumpRequested = tail.jumpRequested, hasNewer = hasNewer,
                previousWindowId = previousWindowId, windowId = windowId,
            )
        ) {
            // A new window (`windows`), and the latest one the reader asked for is one. The reader is not at the bottom
            // of a window they did not ask for (`atBottom`) until they move it.
            tellBottom(if (tail.jumpRequested && !hasNewer) bottom.jumpedToLatest() else bottom.replaced())
            tail.openReplaced(messages, hasNewer)
            if (rows.isNotEmpty()) listState.requestScrollToItem(rows.lastIndex)
            return@SideEffect
        }
        if (tail.jumpRequested && !hasNewer) {
            // The latest window the reader asked for: it opens at its newest message, wherever the old window was.
            tellBottom(bottom.jumpedToLatest())
            tail.jumpRequested = false
            tail.detached = false
            tail.rendered = messages
            tail.renderedIds = messages.mapTo(HashSet(messages.size)) { it.id }
            tail.follow()
            if (rows.isNotEmpty()) listState.requestScrollToItem(rows.lastIndex)
            return@SideEffect
        }
        if (tail.rendered === messages) return@SideEffect
        val previousIds = tail.renderedIds
        val previousNewest = tail.rendered?.lastOrNull()?.id
        tail.rendered = messages
        tail.renderedIds = messages.mapTo(HashSet(messages.size)) { it.id }
        val wasDetached = tail.detached
        tail.detached = hasNewer
        if (messages.isEmpty()) {
            tail.follow(); tail.olderRequested = false
            // An empty list is at its bottom.
            tellBottom(bottom.emptied())
            return@SideEffect
        }
        val before = Snapshot.withoutReadObservation { listState.layoutInfo }
        val growth = messageListGrowth(previousIds, messages)
        val keepPlace = growth != null && growth.prepended > 0 && (tail.olderRequested || !tail.followTail)
        when {
            // A newer page read into a detached window grows under the reader, who stays on the rows they are reading
            // even when it ends in one of their own messages; what arrives later is counted from its last row.
            messageListNewerPage(growth, wasDetached) -> { tail.followTail = false; tail.anchorId = messages.last().id }
            growth == null -> {
                // A window of its own opens at its newest row; a detached one has nothing arriving there to follow.
                tail.follow()
                if (hasNewer) tail.followTail = false
                listState.requestScrollToItem(rows.lastIndex)
            }
            growth.prepended > 0 && !keepPlace -> listState.requestScrollToItem(rows.lastIndex)
            keepPlace -> {
                tail.browse(previousNewest)
                // Under a locate the located row is the anchor, in the middle where the locate puts it, even while the
                // scroll that takes it there is still running: the row on screen at this instant is only on the way.
                val located = tail.prependAnchorId(null, rowIndexById::containsKey)?.let { id ->
                    val laidOut = before.visibleItemsInfo.firstOrNull { it.key == id }?.size
                    rowIndexById.getValue(id) to
                        -centeredRowOffset(viewportSizeOf(before), estimatedRowSize(before.visibleItemsInfo.map { it.size }, laidOut))
                }
                (located ?: messageListReadingAnchor(before.visibleItemsInfo.map { it.key to it.offset }, rowIndexById))?.let { (index, offset) ->
                    listState.requestScrollToItem(index, maxOf(0, -offset))
                    if (offset > 0) { tail.shift = offset; tail.shiftRows = rows.size + footerRows }
                }
            }
            messageListFollowsAppend(tail.followTail, messageListViewport(before, scrolling = false).atBottom(slackPx), growth.appended, currentUserId) -> {
                tail.follow()
                // A message of the reader's own, added at the end, takes them to the newest row: the reader arriving there.
                if (growth.appended.any { it.senderId == currentUserId }) tellBottom(bottom.wentToLatest())
                listState.requestScrollToItem(rows.lastIndex)
            }
        }
        if (growth != null && growth.prepended > 0) tail.olderRequested = false
    }
    val currentMessages by rememberUpdatedState(messages)
    // The reader's own drag: their place is theirs again, not the located row's, and so is paging.
    LaunchedEffect(listState, tail, bottom) {
        listState.interactionSource.interactions.collect { interaction ->
            if (interaction is DragInteraction.Start) {
                tail.readerDragged()
                tellBottom(bottom.readerMoved())
            }
        }
    }
    // The rows a layout must hold to be this list's: the list state outlives a conversation, and its first layout
    // after a switch can still be the last one of the conversation before.
    val rowKeys = remember(rows) { rows.mapTo(HashSet(rows.size + 1)) { it.key }.apply { add(MESSAGE_LIST_FOOTER_KEY) } }
    val currentRowKeys by rememberUpdatedState(rowKeys)
    LaunchedEffect(listState, tail, bottom) {
        var previous: MessageListViewport? = null
        // The window a fill last asked for: its first and last rows and how far it overflowed.
        var fillAskedFor: String? = null
        snapshotFlow { messageListViewport(listState.layoutInfo, listState.isScrollInProgress) }.collect { viewport ->
            val last = previous
            previous = viewport
            if (tail.shift > 0 && viewport.totalRows == tail.shiftRows) {
                val shift = tail.shift
                tail.shift = 0
                // The layout after the scroll carries on; a list that cannot scroll (its rows fit) lays out nothing
                // new, so this one does.
                if (listState.scrollBy(-shift.toFloat()) != 0f) return@collect
            }
            val located = tail.located
            val moved = messageListViewportMoved(last, viewport)
            if (located && moved) tail.located = false
            // Pages are asked for within the shared distance of either edge, when the reader moves (never on the
            // first layout of a window, and not in a replaced one before the reader drags it). A window that barely
            // overflows the viewport cannot move far enough to ask, and one that fits does not move at all, so a layout
            // of this list's rows asks by itself while it does (`fill`), once per window: a page that brings no rows
            // does not ask again.
            val ownLayout = currentMessages.isNotEmpty() &&
                (viewport.lastKey as? String)?.let(currentRowKeys::contains) == true
            if (tail.mayAsk() && (moved || ownLayout)) {
                val (fromTop, fromBottom) = messageListEdgeDistances(listState.layoutInfo)
                val topDp = fromTop / density.density
                val bottomDp = fromBottom / density.density
                val fill = !moved && messageListFillsViewport(topDp, bottomDp)
                val shown = if (fill) {
                    "${currentMessages.first().id}|${currentMessages.last().id}|${(topDp + bottomDp).roundToInt()}"
                } else null
                if (moved || (fill && shown != fillAskedFor)) {
                    val wanted = messageListRequests(topDp, bottomDp, currentOlderEnd, currentNewerEnd)
                    val askedOlder = wanted.older && currentAskOlder(false)
                    val askedNewer = wanted.newer && currentAskNewer(false)
                    if (fill && (askedOlder || askedNewer)) fillAskedFor = shown
                }
            }
            val action = messageListTailAction(last, viewport, tail.followTail, slackPx, located)
            when (action) {
                // The bottom of a detached window is not the latest message: nothing arrives there to follow.
                MessageListTailAction.Follow -> if (currentHasNewer) tail.browse(currentMessages.lastOrNull()?.id) else tail.follow()
                MessageListTailAction.Browse -> tail.browse(currentMessages.lastOrNull()?.id)
                MessageListTailAction.SettleAtEnd -> listState.scrollToMessageListEnd(viewport.totalRows)
                MessageListTailAction.None -> Unit
            }
            // Where the reader is (`atBottom`), from a layout of this list's rows. A list settling back at its end has
            // not left the bottom: the layout after the settle answers.
            if (action != MessageListTailAction.SettleAtEnd && currentMessages.isNotEmpty() &&
                (viewport.lastKey as? String)?.let(currentRowKeys::contains) == true
            ) {
                tellBottom(bottom.layout(viewport.fromBottomPx / density.density))
            }
        }
    }
    val atBottom by remember(listState, slackPx) {
        derivedStateOf { messageListViewport(listState.layoutInfo, scrolling = false).atBottom(slackPx) }
    }
    val below = if (atBottom) 0 else messageListBelowCount(messages, tail.anchorId)

    val locateHost = remember(locatedRowId, reducedMotion, locateClock) {
        LocateHighlightHost(locatedRowId, locateClock.asState(), reducedMotion)
    }
    val gallery = rememberTimelineGallery(messages, onMediaDownload, onMediaReveal, onRetryImage, onGalleryShow)
    CompositionLocalProvider(
        LocalFlareMediaHost provides media, LocalLocateHighlight provides locateHost, LocalFlareImageGallery provides gallery,
        LocalFlareConversationId provides conversationId, LocalMediaDownloadStates provides mediaDownloadStates,
        LocalFlareSenderAvatars provides senderAvatars,
    ) {
        // The chat canvas the four kits share (Vue `--flare-component-chat-window-bg`): the incoming bubble is drawn by its
        // fill against this surface, so it has to be the one the bubble's colour was chosen for.
        Column(Modifier.fillMaxSize().background(colors.messageCanvas).pointerInput(keyboard, view) {
            detectTapGestures {
                val editor = view.findFocus() as? android.widget.EditText ?: return@detectTapGestures
                keyboard?.hide()
                editor.clearFocus()
            }
        }) {
            MessageListEndBand(messageListEdge(olderEnd), olderError, loadOlderText, enabled = !requested) { askOlder(true) }
            if (messages.isEmpty()) {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    if (loading) BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
                    else if (empty != null) empty()
                    else EmptyState(title = emptyText)
                }
            } else BoxWithConstraints(
                // Desktop rows carry 16 dp in the 912 dp column. Leave another 5 dp at narrow pane edges.
                Modifier.weight(1f).fillMaxWidth().padding(horizontal = if (flareCompactOverlays()) 0.dp else 5.dp),
                contentAlignment = Alignment.TopCenter,
            ) {
                // Bubbles size against this pane (the timeline column), not the screen.
                val pane = minOf(maxWidth, FlareSizes.messageTimelineContentMaxWidth)
                // Top arrangement: a conversation shorter than the screen starts under the header, as on Vue.
                CompositionLocalProvider(LocalFlareTimelinePaneWidth provides pane) { LazyColumn(
                    Modifier.fillMaxHeight().widthIn(max = FlareSizes.messageTimelineContentMaxWidth),
                    state = listState,
                    contentPadding = PaddingValues(vertical = if (flareCompactOverlays()) 11.dp else FlareSizes.spacingMd),
                    verticalArrangement = Arrangement.Top,
                ) {
                    val longPress = messageListLongPressEnabled(multiSelectMode, onMessageLongPress != null)
                    items(rows, key = { row -> row.key }, contentType = { row -> row.contentType }) { row ->
                        when (row) {
                            is MessageTimelineRow.Day -> DatePill(row.label)
                            is MessageTimelineRow.Unread -> UnreadDivider()
                            is MessageTimelineRow.Message -> {
                                val msg = messages[row.index]
                                val presentation = messageRowPresentation(
                                    message = msg,
                                    surface = row.surface,
                                    currentUserId = currentUserId,
                                    groupConversation = conversationKind == FlareConversationKind.Group,
                                    showIncomingAvatar = showIncomingAvatar,
                                    showSelfAvatar = showSelfAvatar,
                                    showGroupSenderName = showGroupSenderName,
                                )
                                val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
                                // Notices (system lines, recalled and deleted messages) carry no message actions.
                                val actionable = row.surface != FlareMessageSurface.Centered && !msg.isEphemeral
                                val swipeable = onSwipeReply != null && !multiSelectMode && actionable
                                var dragging by remember(msg.id) { mutableStateOf(false) }
                                var gesture by remember(msg.id) { mutableStateOf(SwipeReplyGesture.None) }
                                val swipe = if (swipeable) {
                                    Modifier.pointerInput(msg.id, rtl) {
                                        var dragX = 0f
                                        var dragY = 0f
                                        fun rest() { dragX = 0f; dragY = 0f; dragging = false; gesture = SwipeReplyGesture.None }
                                        detectHorizontalDragGestures(
                                            onDragStart = { rest() },
                                            onHorizontalDrag = { change, amount ->
                                                change.consume()
                                                dragX += amount
                                                dragY += change.positionChange().y
                                                dragging = true
                                                // The rule works in dp; a pointer reports pixels.
                                                val next = swipeReplyGesture(dragX.toDp().value, dragY.toDp().value, rtl)
                                                // Crossing the arming distance changes what letting go
                                                // means, so it is felt as well as seen.
                                                if (flareHapticCrossed(gesture.armed, next.armed)) haptics.flareHapticTick()
                                                gesture = next
                                            },
                                            onDragCancel = { rest() },
                                            onDragEnd = {
                                                val armed = gesture.armed
                                                rest()
                                                if (armed) onSwipeReply!!(msg)
                                            },
                                        )
                                    }
                                } else Modifier
                                // Following a finger is direct manipulation, not an animation; only the
                                // spring back to rest is animated, and not under Reduce Motion.
                                val travel by animateFloatAsState(
                                    targetValue = gesture.travel,
                                    animationSpec = if (dragging || reducedMotion) snap() else tween(FlareMotion.fast, easing = FlareMotion.fastEasing),
                                    label = "swipe-reply-travel",
                                )
                                val locate = msg.replyTo?.messageId
                                    ?.let { quotedId -> messageLocateTarget(quotedId, locatable, hostLocates = onLocateMessage != null) }
                                    ?.let { target ->
                                        { quotedId: String ->
                                            when (target) {
                                                is MessageLocateTarget.Row -> {
                                                    markLocatedRow(target.index)
                                                    scope.launch { listState.scrollToLocatedRow(target.index, reducedMotion) }
                                                }
                                                MessageLocateTarget.Host -> onLocateMessage?.invoke(quotedId)
                                            }
                                            Unit
                                        }
                                    }
                                Box(swipe) {
                                    if (swipeable) Box(
                                        Modifier.align(Alignment.CenterStart)
                                            .padding(horizontal = FlareSizes.spacingMd)
                                            // Full strength exactly at the arming distance: the reader sees
                                            // that one more millimetre replies before letting go.
                                            .alpha((travel / SWIPE_REPLY_ARM_DISTANCE).coerceIn(0f, 1f)),
                                    ) { FlareIcon("reply", tint = colors.textTertiary) }
                                    Box(Modifier.offset { IntOffset(with(density) { (if (rtl) -travel else travel).dp.roundToPx() }, 0) }) {
                                        MessageBubbleRow(message = msg, currentUserId = currentUserId, conversationKind = conversationKind,
                                            rowPresentation = presentation, surface = row.surface,
                                            mediaState = mediaDownloadStates[msg.id], onMediaAction = onMediaAction, onResend = onResend,
                                            messageMenu = messageMenu, resendDisabledReason = resendDisabledReason,
                                            multiSelectMode = multiSelectMode, selected = msg.id in selectedIds, onToggleSelect = onToggleSelect,
                                            onReact = onReact, onLocateMessage = locate, onOpenFile = onOpenFile, onOpenLink = onOpenLink,
                                            onVote = onVote, onTaskToggle = onTaskToggle, onMediaDownload = onMediaDownload,
                                            onMediaReveal = onMediaReveal, onCardOpen = onCardOpen, onLocationOpen = onLocationOpen,
                                            onReadReceiptOpen = onReadReceiptOpen, onAvatarTap = onAvatarTap,
                                            onOpenEphemeral = onOpenEphemeral,
                                            // The menu and the reply are row actions too, for a reader who cannot long-press or swipe.
                                            onLongPress = if (longPress && actionable) ({ index ->
                                                onMessageLongPress?.invoke(FlareMessageMenuScope(index), msg)
                                            }) else null,
                                            onReply = if (swipeable) ({ onSwipeReply?.invoke(msg); Unit }) else null)
                                    }
                                }
                            }
                        }
                    }
                    // The `footer` slot: its own item so it stays under the newest row and scrolls with it.
                    if (footer != null) item(key = MESSAGE_LIST_FOOTER_KEY, contentType = "footer") { footer() }
                } }
                val latest = messageListLatestEntry(hasNewer, handled = onJumpToLatest != null, belowCount = below)
                if (latest.shown) {
                    Box(Modifier.align(Alignment.BottomEnd).padding(FlareSizes.spacingMd)) {
                        ScrollToLatest(count = latest.count, onTap = {
                            if (latest.action == MessageListLatestAction.JumpToLatest) {
                                tail.jumpRequested = true
                                onJumpToLatest?.invoke()
                            } else {
                                tellBottom(bottom.wentToLatest())
                                tail.follow()
                                scope.launch { listState.scrollToMessageListEnd(rows.size + footerRows) }
                            }
                        })
                    }
                }
            }
            MessageListEndBand(messageListEdge(newerEnd), newerError, strings.messageListLoadNewer, enabled = !requestedNewer) { askNewer(true) }
        }
    }
    // The open preview or player reads the states of this composition, so its key follows them.
    FlareMediaOverlay(media, gallery) { id -> id?.let { mediaDownloadStates[it] } }
}

/**
 * One end of the window ([messageListEdge]): the spinner while a page loads, else the error and the load or retry
 * button. The older end sits above the timeline and the newer end below it; both draw the same way.
 */
@Composable
private fun MessageListEndBand(edge: MessageListEdge, error: String?, label: String, enabled: Boolean, onLoad: () -> Unit) {
    if (!edge.visible) return
    val colors = flareColors()
    // A docked search panel can leave less height than a single paging control.
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = FlareSizes.spacingMd),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (edge.error && error != null) Text(error, color = colors.textPrimary)
        if (edge.spinner) {
            Box(Modifier.defaultMinSize(minHeight = FlareSizes.touchTarget), contentAlignment = Alignment.Center) {
                BusySpinner(FlareSizes.iconSizeXl, colors.primaryText, flareStrings().loading)
            }
        } else if (edge.button) {
            TextButton(
                onClick = onLoad, enabled = enabled,
                modifier = Modifier.defaultMinSize(minWidth = 48.dp, minHeight = 48.dp),
            ) { Text(label) }
        }
    }
}
