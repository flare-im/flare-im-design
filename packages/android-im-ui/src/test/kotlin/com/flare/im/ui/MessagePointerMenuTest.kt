package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class MessagePointerMenuTest {
    private val strings = FlareStrings()
    private val entries = listOf("report", "recall", "forward", "reply", "pin", "multiSelect", "copy", "deleteSelf")
        .map { FlareMessageMenuEntry(it, it, it) }
    private val menu = FlareMessageMenu(entries, onAction = {}, onReact = {})

    @Test fun toolbarUsesTheWindowThresholdAndTheActualFreeSpace() {
        val threshold = FlareSizes.appShellCompactMinWidth
        val room = 104.dp
        val compact = listOf(MessageTool.More)
        assertEquals(compact, messageToolbarTools(menu, threshold - 1.dp, room))
        assertEquals(compact, messageToolbarTools(menu, threshold, room - 1.dp))
        assertEquals(MessageTool.entries.toList(), messageToolbarTools(menu, threshold, room))
        assertEquals(compact, messageToolbarTools(null, threshold, room))
        val disabled = FlareMessageMenu(listOf(entries.first { it.id == "reply" }.copy(enabled = false)), {})
        assertEquals(compact, messageToolbarTools(disabled, threshold, room))
    }

    @Test fun anOpenMenuHidesOnlyItsOwnToolbarUntilDismissal() {
        val state = MessagePointerState()
        val other = MessagePointerState()
        assertFalse(state.showsToolbar(hovered = false))
        assertTrue(state.showsToolbar(hovered = true))
        state.focusWithin = true
        assertTrue(state.showsToolbar(hovered = false))
        for (point in listOf(null, IntOffset(24, 12))) {
            state.open(MessagePointerPanel.Menu, point)
            assertFalse(state.showsToolbar(hovered = true))
            assertTrue(other.showsToolbar(hovered = true))
            state.navigate(MessagePointerPanel.MenuReactions)
            assertFalse(state.showsToolbar(hovered = true))
            state.navigate(state.panel.back())
            assertFalse(state.showsToolbar(hovered = false))
            state.navigate(state.panel.back())
            assertTrue(state.showsToolbar(hovered = false))
        }
        state.open(MessagePointerPanel.QuickReactions)
        assertFalse(state.showsToolbar(hovered = true))
        state.commit()
        assertTrue(state.showsToolbar(hovered = true))
    }

    @Test fun keyboardMenuHasTheSheetsSectionsAndExactlyOneReactionsRow() {
        val rows = messageContextRows(menu, strings)
        assertEquals(
            listOf("reply", "forward", "copy", "multiSelect", "reactions", "|", "pin", "report", "|", "recall", "deleteSelf"),
            rows.flatMap { if (it.separatorBefore) listOf("|", it.item.id) else listOf(it.item.id) },
        )
        assertEquals(strings.messageActionReactions, rows.single { it.opensSubmenu }.item.label)
        assertEquals("smile", rows.single { it.opensSubmenu }.item.icon)
        assertEquals("flag", FlareMessageHostAction.Report.entry(strings).icon)
        assertEquals(listOf("recall", "deleteSelf"), rows.filter { it.item.danger }.map { it.item.id })
        assertEquals(flareQuickReactions.size, flareQuickReactions.distinct().size)
        assertEquals(6, flareQuickReactions.size)
    }

    @Test fun absentPermissionRemovesBothReactionEntrancesAndClosesAnOpenPicker() {
        val noReaction = FlareMessageMenu(entries, {})
        assertFalse(messageContextRows(noReaction, strings).any { it.opensSubmenu })
        assertEquals(listOf(MessageTool.Reply, MessageTool.More), messageToolbarTools(
            noReaction, FlareSizes.appShellCompactMinWidth, FlareSizes.chatMinWidth,
        ))
        assertEquals(MessagePointerPanel.Closed, MessagePointerPanel.QuickReactions.available(false))
        assertEquals(MessagePointerPanel.ReturnToMenu, MessagePointerPanel.MenuReactions.available(false))
    }

    @Test fun noActionsShowsOnlyADisabledNoticeAndDangerHasNoLeadingDivider() {
        assertEquals(strings.loading, messageContextRows(null, strings).single().item.label)
        assertFalse(messageContextRows(null, strings).single().item.enabled)
        val empty = messageContextRows(FlareMessageMenu(emptyList(), {}), strings).single()
        assertFalse(empty.item.enabled)
        assertEquals(strings.messageActionSheetEmpty, empty.item.label)
        val danger = messageContextRows(FlareMessageMenu(listOf(entries.last()), {}), strings).single()
        assertTrue(danger.item.danger)
        assertFalse(danger.separatorBefore)
    }

    @Test fun pickerEscapePreservesTheReactionRowAndToolbarEscapeClosesDirectly() {
        val rows = messageContextRows(menu, strings)
        val enabled = rows.indices.filter { rows[it].item.enabled }
        val submenu = rows.indexOfFirst { it.opensSubmenu }
        assertEquals(submenu, verticalFocusTarget(Key.DirectionDown, enabled, submenu - 1))
        assertEquals(submenu, verticalFocusTarget(Key.DirectionUp, enabled, submenu + 1))
        val restored = MessagePointerPanel.MenuReactions.back()
        assertEquals(MessagePointerPanel.ReturnToMenu, restored)
        assertEquals(MessagePointerPanel.Closed, restored.back())
        assertEquals(MessagePointerPanel.Closed, MessagePointerPanel.Menu.back())
        assertEquals(MessagePointerPanel.Closed, MessagePointerPanel.QuickReactions.back())
    }

    @Test fun cancellationRestoresMessageFocusButAChosenActionCanMoveItElsewhere() {
        val state = MessagePointerState()
        val anchor = IntOffset(100, 24)
        state.open(MessagePointerPanel.Menu, anchor)
        state.navigate(MessagePointerPanel.MenuReactions)
        state.navigate(state.panel.back())
        assertEquals(anchor, state.point)
        assertFalse(state.restoreFocus)
        state.navigate(state.panel.back())
        assertTrue(state.restoreFocus)
        state.open(MessagePointerPanel.Menu)
        state.commit()
        assertFalse(state.restoreFocus)
        assertEquals(MessagePointerPanel.Closed, state.panel)
    }

    @Test fun rightClickUsesRowCoordinatesAndKeepsTheWholeCardOnAShortScreen() {
        val row = IntRect(40, 20, 440, 88)
        val popup = MessagePopupPosition(IntOffset(35, 28), margin = 8)
        val card = IntSize(184, 260)
        assertEquals(IntOffset(75, 48), popup.calculatePosition(row, IntSize(500, 600), LayoutDirection.Ltr, card))
        val edge = MessagePopupPosition(IntOffset(396, 28), margin = 8)
        assertEquals(IntOffset(252, 0), edge.calculatePosition(row, IntSize(440, 260), LayoutDirection.Ltr, card))
        val trigger = MessagePopupPosition(null, margin = 8)
        assertEquals(IntOffset(256, 88), trigger.calculatePosition(row, IntSize(500, 600), LayoutDirection.Rtl, card))
    }

    @Test fun shadowRoomDoesNotDisplaceTheMessageCard() {
        val row = IntRect(40, 20, 440, 88)
        val popup = MessagePopupPosition(IntOffset(35, 28), margin = 8, shadowRoom = 30)
        assertEquals(IntOffset(45, 18), popup.calculatePosition(row, IntSize(500, 600), LayoutDirection.Ltr, IntSize(244, 320)))
        val layers = messageMenuShadowLayers(FlareShadows.Light)
        assertEquals(listOf(24.dp, 4.dp), layers.map { it.blur })
        assertEquals(listOf(6f, 1f), layers.map { it.offset.y })
        assertEquals(listOf(23, 10), layers.map { (it.color.alpha * 255).toInt() })
        assertEquals(FlareShadows.Dark.lg, messageMenuShadowLayers(FlareShadows.Dark))
    }

    @Test fun rowActionsOperateTheOriginalMessageAndNeverEscapeSelectionMode() {
        val calls = mutableListOf<String>()
        val actions = messageRowActions(strings, false, {}, {}, { calls += "retry" }, null)
        assertEquals(listOf(strings.messageActionReply, strings.actionMenuLabel, strings.retry), actions.map { it.label })
        assertTrue(actions.last().action())
        val ring = messageRowActions(strings, false, null, null, null) { calls += "list" }.single()
        assertEquals(strings.messageReadRingOpen, ring.label)
        assertTrue(ring.action())
        assertEquals(listOf("retry", "list"), calls)
        assertTrue(messageRowActions(strings, true, {}, {}, {}, {}).isEmpty())
    }
}
