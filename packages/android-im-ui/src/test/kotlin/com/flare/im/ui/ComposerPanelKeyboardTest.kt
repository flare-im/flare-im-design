package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ComposerPanelKeyboardTest {
    private val actions = List(10) { FlareComposerAction(id = "tool-$it", icon = "file", enabled = it != 1) }
    private val enabled = actions.indices.filter { actions[it].enabled }

    private fun press(key: Key, at: Int, rtl: Boolean = false) =
        composerPanelKey(key, at, enabled, columns = 4, rtl)

    @Test fun leftAndRightRespectTheVisualRowAndSkipDisabledTiles() {
        assertEquals(ComposerPanelKey.Focus(2), press(Key.DirectionRight, 0))
        assertEquals(ComposerPanelKey.Focus(0), press(Key.DirectionLeft, 2))
        assertEquals(ComposerPanelKey.Stay, press(Key.DirectionRight, 3))
        assertEquals(ComposerPanelKey.Stay, press(Key.DirectionLeft, 4))
        assertEquals(ComposerPanelKey.Focus(2), press(Key.DirectionLeft, 0, rtl = true))
        assertEquals(ComposerPanelKey.Focus(0), press(Key.DirectionRight, 2, rtl = true))
    }

    @Test fun upAndDownCrossPagesAndReachTheShortFinalRow() {
        assertEquals(ComposerPanelKey.Stay, press(Key.DirectionUp, 0))
        assertEquals(ComposerPanelKey.Focus(4), press(Key.DirectionDown, 0))
        assertEquals(ComposerPanelKey.Focus(8), press(Key.DirectionDown, 4))
        assertEquals(ComposerPanelKey.Focus(4), press(Key.DirectionUp, 8))
        assertEquals(ComposerPanelKey.Focus(9), press(Key.DirectionDown, 7))
        assertEquals(ComposerPanelKey.Stay, press(Key.DirectionDown, 9))
        assertEquals(ComposerPanelKey.Focus(0), press(Key.DirectionUp, 5))
    }

    @Test fun enterActivatesOnlyAnEnabledActionAndEscapeAlwaysDismisses() {
        assertEquals(ComposerPanelKey.Activate, press(Key.Enter, 3))
        assertEquals(ComposerPanelKey.Activate, press(Key.NumPadEnter, 0))
        assertEquals(ComposerPanelKey.Stay, press(Key.Enter, 1))
        assertEquals(ComposerPanelKey.Stay, press(Key.Enter, actions.size))
        assertEquals(ComposerPanelKey.Dismiss, composerPanelKey(Key.Escape, 0, emptyList(), 4, rtl = false))
        assertNull(press(Key.Tab, 0))
    }

    @Test fun refreshTracksTheActionByIdAndFallsBackOnTheVisiblePage() {
        val refreshed = actions.drop(1)
        assertEquals(1, composerPanelCursor(refreshed, id = null, page = 0, pageSize = 8))
        assertEquals(2, composerPanelCursor(refreshed, actions[3].id, page = 0, pageSize = 8))
        assertEquals(1, composerPanelCursor(refreshed, actions[0].id, page = 0, pageSize = 8))
        assertEquals(8, composerPanelCursor(actions, actions[2].id, page = 1, pageSize = 8))
        assertNull(composerPanelCursor(actions.take(8), id = null, page = 1, pageSize = 8))
        assertNull(composerPanelCursor(actions.map { it.copy(enabled = false) }, id = null, page = 0, pageSize = 8))
    }
}
