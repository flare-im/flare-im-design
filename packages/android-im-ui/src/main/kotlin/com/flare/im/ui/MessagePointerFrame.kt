package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.hoverable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.isPrimaryPressed
import androidx.compose.ui.input.pointer.isSecondaryPressed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.round

internal fun messageRowInset(compact: Boolean): Dp = if (compact) 11.dp else FlareSizes.spacingLg

private val toolbarKeySize = 34.dp
private val toolbarBorder = 1.dp
private fun toolbarExtent(count: Int) = toolbarKeySize * count + toolbarBorder * 2

internal enum class MessageTool { React, Reply, More }

/** Observe before nested media controls. Only a completed hold takes the release away from them. */
@Composable
internal fun Modifier.messageLongPress(id: String, album: AlbumMenuInput?, open: ((Int?) -> Unit)?): Modifier {
    if (open == null) return this
    val currentOpen by rememberUpdatedState(open)
    val label = flareStrings().actionMenuLabel
    return semantics { onLongClick(label) { currentOpen(null); true } }.pointerInput(id, album) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            if (!currentEvent.buttons.isSecondaryPressed) album?.index = null
            if (down.isConsumed || currentEvent.buttons.isSecondaryPressed ||
                (down.type == PointerType.Mouse && !currentEvent.buttons.isPrimaryPressed)
            ) return@awaitEachGesture
            val cancelled = withTimeoutOrNull(viewConfiguration.longPressTimeoutMillis) {
                do {
                    val change = awaitPointerEvent(PointerEventPass.Initial).changes.singleOrNull() ?: break
                    if (change.id != down.id || !change.pressed || change.isConsumed) break
                } while ((change.position - down.position).getDistance() <= viewConfiguration.touchSlop)
                true
            }
            if (cancelled != null) return@awaitEachGesture
            currentOpen(album?.index)
            do {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                event.changes.forEach { it.consume() }
            } while (event.changes.any { it.pressed })
        }
    }
}

internal fun messageToolbarTools(menu: FlareMessageMenu?, window: Dp, room: Dp): List<MessageTool> {
    val tools = buildList {
        if (menu?.onReact != null) add(MessageTool.React)
        if (menu?.actions?.firstOrNull { it.id == "reply" }?.enabled == true) add(MessageTool.Reply)
        add(MessageTool.More)
    }
    return if (window >= FlareSizes.appShellCompactMinWidth && room >= toolbarExtent(tools.size)) {
        tools
    } else listOf(MessageTool.More)
}

internal class MessagePointerState {
    var panel by mutableStateOf(MessagePointerPanel.Closed)
    var point by mutableStateOf<IntOffset?>(null)
    var rowFocused by mutableStateOf(false)
    var focusWithin by mutableStateOf(false)
    var restoreFocus by mutableStateOf(false)
    val focus = FocusRequester()
    val interaction = MutableInteractionSource()

    fun showsToolbar(hovered: Boolean) = panel == MessagePointerPanel.Closed && (hovered || focusWithin)

    fun open(next: MessagePointerPanel, click: IntOffset? = null) {
        point = click
        panel = next
    }

    fun navigate(next: MessagePointerPanel) {
        panel = next
        if (next == MessagePointerPanel.Closed) restoreFocus = true
    }

    /** A chosen command can move focus to the composer or a dialog. Leave that decision to the host. */
    fun commit() {
        panel = MessagePointerPanel.Closed
        restoreFocus = false
    }
}

/** Consume secondary clicks before an image, a link or a reaction underneath can activate. */
private fun Modifier.messagePointerInput(state: MessagePointerState, album: AlbumMenuInput?) = hoverable(state.interaction)
    .pointerInput(state, album) {
        awaitPointerEventScope {
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                if (event.type == PointerEventType.Press && event.buttons.isSecondaryPressed) {
                    album?.index = null
                    event.changes.forEach { it.consume() }
                    state.open(MessagePointerPanel.Menu, event.changes.first().position.round())
                }
            }
        }
    }
    .focusRequester(state.focus)
    .onFocusChanged {
        state.focusWithin = it.hasFocus
        state.rowFocused = it.isFocused
    }
    .onPreviewKeyEvent { event ->
        if (!state.rowFocused || event.key !in listOf(Key.Enter, Key.NumPadEnter, Key.Spacebar, Key.Menu)) {
            return@onPreviewKeyEvent false
        }
        if (event.type == KeyEventType.KeyDown) state.open(MessagePointerPanel.Menu)
        true
    }

/**
 * Measure the message independently of the tools. Reserve only enough outside space for More,
 * even on the longest row. The entire row (including the gap) keeps hover alive.
 */
@Composable
internal fun MessagePointerFrame(
    message: FlareMessageData,
    self: Boolean,
    menu: (@Composable FlareMessageMenuScope.(FlareMessageData) -> FlareMessageMenu?)?,
    onLongPress: ((Int?) -> Unit)?,
    modifier: Modifier,
    content: @Composable BoxScope.(Modifier) -> Unit,
) {
    val album = if (message.content is FlareImageGroupContent && (menu != null || onLongPress != null)) {
        remember(message.id, message.content) { AlbumMenuInput() }
    } else null
    val hold = Modifier.messageLongPress(message.id, album, onLongPress)
    val row: @Composable BoxScope.(Modifier) -> Unit = { rowModifier ->
        if (album == null) content(rowModifier.then(hold))
        else CompositionLocalProvider(LocalAlbumMenuInput provides album, LocalAlbumLongPress provides onLongPress) {
            content(rowModifier.then(hold))
        }
    }
    if (menu == null) {
        Box(modifier) { row(Modifier.fillMaxWidth()) }
        return
    }
    val state = remember(message.id) { MessagePointerState() }
    val hovered by state.interaction.collectIsHoveredAsState()
    val rowWidth = remember(message.id) { mutableIntStateOf(0) }
    val pane = LocalFlareTimelinePaneWidth.current ?: FlareSizes.bubbleMaxWidth
    val compact = flareCompactOverlays()
    val insetX = messageRowInset(compact)
    val extra = if (compact) 0.dp else toolbarExtent(1) + FlareSizes.spacingSm - insetX
    val input = Modifier.messagePointerInput(state, album).focusable()
    Box(input.then(modifier), contentAlignment = if (self) Alignment.TopEnd else Alignment.TopStart) {
        row(Modifier.widthIn(max = (pane - extra).coerceAtLeast(Dp.Hairline)).onSizeChanged { rowWidth.intValue = it.width })
        val showToolbar = state.showsToolbar(hovered)
        if (showToolbar || state.panel != MessagePointerPanel.Closed) {
            val target = FlareMessageMenuScope(if (!showToolbar && state.point != null) album?.index else null)
            val snapshot = menu(target, message)
            val width = with(LocalDensity.current) { rowWidth.intValue.toDp() }
            val inset = (width - insetX + FlareSizes.spacingSm).coerceAtLeast(Dp.Hairline)
            MessagePointerControls(state, snapshot, showToolbar, self, inset)
        }
    }
    if (state.restoreFocus) LaunchedEffect(state) {
        state.restoreFocus = false
        state.focus.requestFocus()
    }
}

@Composable
private fun BoxScope.MessagePointerControls(
    state: MessagePointerState,
    menu: FlareMessageMenu?,
    showToolbar: Boolean,
    self: Boolean,
    inset: Dp,
) {
    if (!showToolbar && state.point != null) {
        MessagePointerPopup(menu, state)
        return
    }
    val pad = if (self) Modifier.padding(end = inset) else Modifier.padding(start = inset)
    BoxWithConstraints(
        Modifier.matchParentSize().then(pad),
        contentAlignment = if (self) Alignment.TopEnd else Alignment.TopStart,
    ) {
        val tools = messageToolbarTools(menu, LocalConfiguration.current.screenWidthDp.dp, maxWidth)
        if (showToolbar) {
            MessageToolbar(tools, state, menu)
        } else {
            // Keyboard and button invocations keep the toolbar's anchor without its interactive keys.
            Box(Modifier.size(toolbarExtent(tools.size), toolbarExtent(1))) {
                MessagePointerPopup(menu, state)
            }
        }
    }
}

@Composable
private fun MessageToolbar(tools: List<MessageTool>, state: MessagePointerState, menu: FlareMessageMenu?) {
    val colors = flareColors()
    val strings = flareStrings()
    val shape = RoundedCornerShape(9.dp)
    Row(
        Modifier.shadow(flareShadowElevation(flareShadows().sm), shape)
            .background(colors.bgPrimary).border(toolbarBorder, colors.borderPrimary, shape).padding(toolbarBorder),
    ) {
        for (tool in tools) key(tool) {
            val (icon, label) = when (tool) {
                MessageTool.React -> "smile" to strings.messageActionReactions
                MessageTool.Reply -> "reply" to strings.messageActionReply
                MessageTool.More -> "more" to strings.more
            }
            FlareIconControl(
                label = label, minSize = toolbarKeySize,
                modifier = Modifier.navigationFocusRing(),
                onClick = {
                    when (tool) {
                        MessageTool.React -> state.open(MessagePointerPanel.QuickReactions)
                        MessageTool.Reply -> menu?.onAction?.invoke("reply")
                        MessageTool.More -> state.open(MessagePointerPanel.Menu)
                    }
                },
            ) { FlareIcon(icon, size = FlareSizes.iconSizeMd, tint = colors.textSecondary) }
        }
    }
}
