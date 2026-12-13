package com.flare.im.ui

import androidx.compose.ui.unit.IntRect
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ComposerLayoutTest {
    @Test fun exactFitIsInlineAndAFractionBeyondMovesTheWholeToolbar() {
        assertFalse(composerNeedsTwoRows(0f, 906, 272, false))
        assertFalse(composerNeedsTwoRows(634f, 906, 272, false))
        assertTrue(composerNeedsTwoRows(634.01f, 906, 272, false))
        assertTrue(composerNeedsTwoRows(0f, 906, 272, true))
    }

    @Test fun changingTheWindowOrAvailableButtonsReflowsInEitherDirection() {
        val widths = listOf(906, 905, 905, 906)
        assertEquals(listOf(false, true, true, false), widths.map { composerNeedsTwoRows(634f, it, 272, false) })
        assertFalse(composerNeedsTwoRows(635f, 906, 238, false))
        assertTrue(composerNeedsTwoRows(635f, 906, 272, false))
        assertTrue(composerNeedsTwoRows(1f, 270, 272, false))
    }

    @Test fun pointerAndKeyboardUseDifferentTopEdgesInBothThemes() {
        for (colors in listOf(FlareColors.Light, FlareColors.Dark)) {
            val idle = composerEdge(ComposerFocus.None, colors)
            val pointer = composerEdge(ComposerFocus.Pointer, colors)
            val keyboard = composerEdge(ComposerFocus.Keyboard, colors)
            assertEquals(colors.borderPrimary, idle.color)
            assertEquals(colors.borderHover, pointer.color)
            assertEquals(idle.width, pointer.width)
            assertEquals(colors.primary, keyboard.color)
            assertEquals(FlareSizes.componentFocusRingWidth, keyboard.width)
        }
    }

    @Test fun thePanelTouchesItsOwnTriggerAndFitsInsideBothWindowEdges() {
        val safe = IntRect(20, 40, 980, 740)
        val emoji = IntRect(100, 680, 134, 714)
        val more = IntRect(900, 630, 934, 664)
        assertEquals(IntRect(20, 380, 420, 680), composerPanelBounds(emoji, safe, 400, 300))
        assertEquals(IntRect(560, 330, 980, 630), composerPanelBounds(more, safe, 420, 300))
        assertEquals(IntRect(307, 300, 707, 600), composerPanelBounds(IntRect(490, 600, 524, 634), safe, 400, 300))
    }

    @Test fun panelsShrinkForInsetsShortWindowsAndTheKeyboard() {
        val safe = IntRect(12, 48, 324, 260)
        for (width in listOf(400, 420)) {
            assertEquals(safe, composerPanelBounds(IntRect(280, 280, 314, 314), safe, width, 300))
            assertEquals(IntRect(12, 48, 324, 170), composerPanelBounds(IntRect(60, 170, 94, 204), safe, width, 300))
        }
    }

    @Test fun theOpenPanelDoesNotReorderWhenTheHostPublishesAnInsertion() {
        val recent = mutableListOf("heart")
        val opened = ComposerPanel.Emoji(recent)
        recent.add(0, "smile")
        assertEquals(listOf("heart"), opened.recent)
        assertEquals(listOf("smile", "heart"), ComposerPanel.Emoji(recent).recent)
    }

    @Test fun emojiReplacesTheSelectionAndNeverTruncatesTheDraftOrTheToken() {
        val edit = composerEmojiEdit("abcef", 1 to 3, "ok", 7)
        assertEquals(ComposerMarkdownEdit("a[ok]ef", 5, 5), edit)
        assertEquals(ComposerMarkdownEdit("a[ok][ok]ef", 9, 9), composerEmojiEdit("a[ok]ef", 5 to 5, "ok", null))
        assertNull(composerEmojiEdit("abcef", 1 to 3, "ok", 6))
    }
}
