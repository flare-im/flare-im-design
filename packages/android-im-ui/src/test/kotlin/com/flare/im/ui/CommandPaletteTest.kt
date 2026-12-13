package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class CommandPaletteTest {
    private val reply = FlareCommandPaletteCommand("reply", "Reply", "Send an answer", listOf("respond"), "Ctrl R")
    private val locked = FlareCommandPaletteCommand("delete", "Delete", disabled = true)
    private val copy = FlareCommandPaletteCommand("copy", "Copy")
    private val groups = listOf(
        FlareCommandPaletteGroup("chat", "Chat", listOf(reply, locked)),
        FlareCommandPaletteGroup("edit", "Edit", listOf(copy)),
    )

    @Test fun queryChecksLabelDescriptionAndKeywordsAndKeepsTheShortcutOnTheAction() {
        for (term in listOf(" reply ", "answer", "RESPOND")) {
            val results = CommandPaletteResults(groups, term, busy = false)
            assertEquals(PaletteLine.Heading(groups.first()), results.lines.first())
            val choice = results.lines.last() as PaletteLine.Choice
            assertEquals(2, results.lines.size)
            assertEquals(reply, choice.command)
            assertEquals(FlareSettingKind.Action, choice.item.kind)
            assertEquals(reply.label, choice.item.label)
            assertEquals(reply.description, choice.item.description)
            assertEquals(reply.shortcut, choice.item.detail)
            assertEquals(reply, results.command(results.active(copy.id)))
        }
        assertTrue(CommandPaletteResults(groups, "Ctrl R", false).lines.isEmpty())
    }

    @Test fun arrowsAndHomeEndSkipGroupHeadersAndDisabledCommandsAndEnterChoosesTheSameRowAsTap() {
        val results = CommandPaletteResults(groups, "", false)
        val first = results.active(locked.id)
        val last = results.active(copy.id)
        assertEquals(reply, results.command(first))
        assertEquals(copy, results.command(last))
        assertEquals(last, results.keyTarget(Key.DirectionDown, first, false))
        assertEquals(last, results.keyTarget(Key.DirectionUp, first, false))
        assertEquals(first, results.keyTarget(Key.DirectionDown, last, false))
        assertEquals(first, results.keyTarget(Key.MoveHome, last, false))
        assertEquals(last, results.keyTarget(Key.MoveEnd, first, false))
        for (enter in listOf(Key.Enter, Key.NumPadEnter)) {
            assertEquals(copy, results.command(results.keyTarget(enter, last, false)))
        }
    }

    @Test fun busyOrDisabledRowsHaveNoInvocationAndTheImeOwnsCompositionKeys() {
        val disabled = CommandPaletteResults(groups, "delete", false)
        assertNull(disabled.active(null))
        assertNull(disabled.command(disabled.lines.lastIndex))
        val busy = CommandPaletteResults(groups, "", true)
        assertEquals(3, busy.lines.filterIsInstance<PaletteLine.Choice>().count { it.item.disabled })
        assertNull(busy.command(busy.active(null)))
        assertNull(busy.keyTarget(Key.Enter, busy.active(null), false))
        val ready = CommandPaletteResults(groups, "", false)
        for (key in listOf(Key.DirectionDown, Key.Enter, Key.MoveHome, Key.MoveEnd)) {
            assertNull(ready.keyTarget(key, ready.active(null), composing = true))
        }
    }
}
