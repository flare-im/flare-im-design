package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.window.PopupPositionProvider

/**
 * The host's current legal actions for one message, including its own entries. [onReact] is present
 * only when reactions are allowed. Both the sheet and the pointer controls consume this snapshot.
 */
class FlareMessageMenu(
    val actions: List<FlareMessageMenuEntry>,
    val onAction: (String) -> Unit,
    val onReact: ((String) -> Unit)? = null,
    val selectedReactions: Set<String> = emptySet(),
)

/** Keep the two routes to reactions distinct. Only the menu route has a parent to return to. */
internal enum class MessagePointerPanel {
    Closed, Menu, QuickReactions, MenuReactions, ReturnToMenu;

    fun back() = if (this == MenuReactions) ReturnToMenu else Closed

    fun available(canReact: Boolean) = when {
        canReact -> this
        this == QuickReactions || this == MenuReactions -> back()
        else -> this
    }
}

/** The reaction row is a submenu, so an extension with the same id remains an ordinary action. */
internal fun messageContextRows(menu: FlareMessageMenu?, strings: FlareStrings): List<FlareActionMenuRow> {
    if (menu == null) return listOf(messageMenuNotice(strings.loading))
    val sections = messageMenuSections(menu.actions)
    return buildList {
        fun section(entries: List<FlareMessageMenuEntry>, danger: Boolean = false) {
            entries.forEachIndexed { index, entry ->
                add(FlareActionMenuRow(
                    FlareActionItem(entry.id, entry.label, entry.icon, enabled = entry.enabled, danger = danger),
                    separatorBefore = index == 0 && isNotEmpty(),
                ))
            }
        }
        section(sections.quick)
        if (menu.onReact != null) add(FlareActionMenuRow(
            FlareActionItem("reactions", strings.messageActionReactions, "smile"),
            separatorBefore = false, opensSubmenu = true,
        ))
        section(sections.list)
        section(sections.danger, danger = true)
        if (isEmpty()) add(messageMenuNotice(strings.messageActionSheetEmpty))
    }
}

private fun messageMenuNotice(label: String) = FlareActionMenuRow(
    FlareActionItem("notice", label, enabled = false), separatorBefore = false,
)

/** Secondary clicks use a point within the row. Keyboard and toolbar invocations anchor to the tools. */
internal class MessagePopupPosition(
    private val point: IntOffset?,
    private val margin: Int,
    private val shadowRoom: Int = 0,
) : PopupPositionProvider {
    override fun calculatePosition(
        anchorBounds: IntRect,
        windowSize: IntSize,
        layoutDirection: LayoutDirection,
        popupContentSize: IntSize,
    ): IntOffset {
        val anchor = point?.let { IntRect(anchorBounds.topLeft + it, IntSize.Zero) } ?: anchorBounds
        val size = IntSize(
            (popupContentSize.width - 2 * shadowRoom).coerceAtLeast(0),
            (popupContentSize.height - 2 * shadowRoom).coerceAtLeast(0),
        )
        val card = actionMenuCardBounds(anchor, windowSize, size, layoutDirection, margin)
        // A short window may have no room for either the below or above candidate.
        return IntOffset(
            card.left.coerceIn(0, (windowSize.width - size.width).coerceAtLeast(0)) - shadowRoom,
            card.top.coerceIn(0, (windowSize.height - size.height).coerceAtLeast(0)) - shadowRoom,
        )
    }
}

@Composable
internal fun MessagePointerPopup(menu: FlareMessageMenu?, state: MessagePointerState) {
    val panel = state.panel
    if (panel == MessagePointerPanel.Closed) return
    val point = state.point
    val available = if (menu == null) panel else panel.available(menu.onReact != null)
    LaunchedEffect(available, panel) {
        if (available != panel) state.navigate(available)
    }
    if (available == MessagePointerPanel.Closed) return
    val picker = menu != null &&
        (available == MessagePointerPanel.QuickReactions || available == MessagePointerPanel.MenuReactions)
    val margin = with(LocalDensity.current) { FlareSizes.spacingSm.roundToPx() }
    val shadowRoom = with(LocalDensity.current) { messageMenuShadowRoom.roundToPx() }
    val placement = remember(point, margin, shadowRoom) { MessagePopupPosition(point, margin, shadowRoom) }
    val back = { state.navigate(available.back()) }
    AnchoredMenuPopup(position = placement, onDismiss = back, clippingEnabled = false) {
        val shape = RoundedCornerShape(FlareSizes.radiusCard)
        val strings = flareStrings()
        val title = if (picker) strings.messageActionReactions else strings.actionMenuLabel
        val width = if (picker) FlareSizes.componentMessageReactionPickerWidth else FlareSizes.componentMessageContextMenuWidth
        val colors = flareColors()
        Box(
            Modifier.menuShadowRoom(messageMenuShadowRoom, back).width(width)
                .messageMenuShadow(flareShadows()).border(1.dp, colors.borderPrimary, shape)
                .background(colors.bgElevated, shape).clip(shape).semantics { paneTitle = title }
                .then(if (picker) Modifier else Modifier.padding(1.dp)),
        ) {
            if (picker && menu?.onReact != null) {
                MessageReactionPicker(menu.selectedReactions, back) { emoji ->
                    state.commit()
                    menu.onReact.invoke(emoji)
                }
            } else {
                ActionMenuRows(
                    rows = messageContextRows(menu, strings), active = true,
                    onDismiss = back, onSelect = { item -> state.commit(); menu?.onAction?.invoke(item.id) },
                    onSubmenu = { state.navigate(MessagePointerPanel.MenuReactions) },
                    layout = ActionMenuLayout.Context,
                    focusSubmenu = available == MessagePointerPanel.ReturnToMenu,
                    modifier = Modifier,
                )
            }
        }
    }
}

/** All six keys share the picker width. Tab and horizontal arrows use Compose's spatial focus order. */
@Composable
private fun MessageReactionPicker(
    selected: Set<String>,
    onBack: () -> Unit,
    onSelect: (String) -> Unit,
) {
    val keyboard = LocalInputModeManager.current.inputMode == InputMode.Keyboard
    val focus = remember { FocusRequester() }
    val first = remember { FocusRequester() }
    Row(
        Modifier.onPreviewKeyEvent {
            if (it.key != Key.Escape) return@onPreviewKeyEvent false
            if (it.type == KeyEventType.KeyDown) onBack()
            true
        }.focusRequester(focus).focusProperties { canFocus = !keyboard }.focusable(),
    ) {
        flareQuickReactions.forEachIndexed { index, emoji ->
            val cell = Modifier.weight(1f)
            MessageReactionButton(emoji, emoji in selected, { onSelect(emoji) },
                if (index == 0) cell.focusRequester(first) else cell)
        }
    }
    LaunchedEffect(keyboard) { if (keyboard) first.requestFocus() else focus.requestFocus() }
}
