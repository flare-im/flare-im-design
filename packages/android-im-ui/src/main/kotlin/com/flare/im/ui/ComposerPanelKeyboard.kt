package com.flare.im.ui

import androidx.compose.foundation.focusable
import androidx.compose.foundation.pager.PagerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import kotlin.math.abs
import kotlinx.coroutines.launch

internal sealed interface ComposerPanelKey {
    data class Focus(val index: Int) : ComposerPanelKey
    data object Activate : ComposerPanelKey
    data object Dismiss : ComposerPanelKey
    data object Stay : ComposerPanelKey
}

/** Preserve the focused id across a menu refresh, but never activate a tile on a different page. */
internal fun composerPanelCursor(
    actions: List<FlareComposerAction>, id: String?, page: Int, pageSize: Int,
): Int? {
    val first = page * pageSize
    val range = first until minOf(first + pageSize, actions.size)
    return range.firstOrNull { actions[it].enabled && actions[it].id == id }
        ?: range.firstOrNull { actions[it].enabled }
}

/** Horizontal movement stays in the row. Vertical movement prefers the same column, including across phone pages. */
internal fun composerPanelKey(
    key: Key, current: Int, enabled: List<Int>, columns: Int, rtl: Boolean,
): ComposerPanelKey? {
    val row = current / columns
    val target = when (key) {
        Key.Escape -> return ComposerPanelKey.Dismiss
        Key.Enter, Key.NumPadEnter -> return if (current in enabled) ComposerPanelKey.Activate else ComposerPanelKey.Stay
        Key.DirectionLeft, Key.DirectionRight -> {
            if ((key == Key.DirectionRight) != rtl) enabled.firstOrNull { it > current && it / columns == row }
            else enabled.lastOrNull { it < current && it / columns == row }
        }
        Key.DirectionUp, Key.DirectionDown -> {
            val neighbor = if (key == Key.DirectionUp) enabled.lastOrNull { it / columns < row }
            else enabled.firstOrNull { it / columns > row }
            // For a short last row or a disabled cell, choose the closest available column.
            neighbor?.let { index ->
                enabled.filter { it / columns == index / columns }.minByOrNull { abs(it % columns - current % columns) }
            }
        }
        else -> return null // Let Tab traverse actual buttons in visual order.
    }
    return if (target == null) ComposerPanelKey.Stay else ComposerPanelKey.Focus(target)
}

internal class ComposerPanelKeyboard(
    val panel: Modifier,
    private val target: String?,
    private val onFocused: (String) -> Unit,
) {
    @Composable
    fun tile(id: String): Modifier {
        val focus = remember { FocusRequester() }
        // A paged tile can be requested only once its page has entered composition.
        if (id == target) LaunchedEffect(focus) { focus.requestFocus() }
        return Modifier.focusRequester(focus).onFocusChanged { if (it.isFocused) onFocused(id) }
    }
}

@Composable
internal fun composerPanelKeyboard(
    actions: List<FlareComposerAction>,
    columns: Int,
    rows: Int,
    pager: PagerState?,
    pageCount: Int,
    onAction: ((FlareComposerAction) -> Unit)?,
    onDismiss: (() -> Unit)?,
): ComposerPanelKeyboard {
    val keyboard = LocalInputModeManager.current.inputMode == InputMode.Keyboard
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val scope = rememberCoroutineScope()
    val card = remember { FocusRequester() }
    // Use the same count as the grid. Reading PagerState's changing supplier here invalidates composition.
    val page = if (pager == null) 0 else composerPanelPage(pager.currentPage, pageCount)
    val pageSize = if (pager == null) actions.size else rows * columns
    val enabled = actions.indices.filter { actions[it].enabled }
    var focused by remember { mutableStateOf<String?>(null) }
    fun cursor() = composerPanelCursor(actions, focused, page, pageSize)
    val target = if (keyboard && (onDismiss != null || focused != null)) cursor()?.let { actions[it].id } else null
    // In touch mode, or while no tile is enabled, keep Escape and the first physical key inside the panel.
    val focusCard = onDismiss != null && target == null
    if (focusCard) LaunchedEffect(card) { card.requestFocus() }
    val panel = Modifier.onPreviewKeyEvent { event ->
        val current = cursor() ?: page * pageSize
        val command = composerPanelKey(event.key, current, enabled, columns, rtl) ?: return@onPreviewKeyEvent false
        if (command == ComposerPanelKey.Dismiss && onDismiss == null) return@onPreviewKeyEvent false
        if (event.type == KeyEventType.KeyDown) {
            when (command) {
                ComposerPanelKey.Activate -> if (event.nativeKeyEvent.repeatCount == 0) onAction?.invoke(actions[current])
                ComposerPanelKey.Dismiss -> if (event.nativeKeyEvent.repeatCount == 0) onDismiss?.invoke()
                ComposerPanelKey.Stay -> Unit
                is ComposerPanelKey.Focus -> {
                    val id = actions[command.index].id
                    if (pager == null || command.index / pageSize == page) focused = id
                    else scope.launch {
                        pager.scrollToPage(command.index / pageSize)
                        focused = id
                    }
                }
            }
        }
        true
    }.focusRequester(card).focusProperties { canFocus = focusCard }.focusable()
    return ComposerPanelKeyboard(panel, target) { focused = it }
}
