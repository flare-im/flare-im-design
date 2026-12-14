package com.flare.im.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.LayoutDirection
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

    @Test fun bothPanelsAlignInsideTheConversationAndClearTheComposer() {
        val safe = IntRect(20, 40, 1400, 900)
        val composer = IntRect(400, 839, 1400, 900)
        with(Density(1f)) {
            assertEquals(IntRect(990, 40, 1390, 833), composerPanelBounds(composer, safe, false, LayoutDirection.Ltr))
            assertEquals(IntRect(950, 40, 1350, 833), composerPanelBounds(composer, safe, true, LayoutDirection.Ltr))
            assertEquals(IntRect(410, 40, 810, 833), composerPanelBounds(composer, safe, false, LayoutDirection.Rtl))
            assertEquals(IntRect(450, 40, 850, 833), composerPanelBounds(composer, safe, true, LayoutDirection.Rtl))
        }
    }

    @Test fun theGapFollowsTheTopOfAnExpandedComposerAtDisplayDensity() {
        val safe = IntRect(0, 0, 2800, 1800)
        val composer = IntRect(300, 1270, 2300, 1800)
        with(Density(2f)) {
            val emoji = composerPanelBounds(composer, safe, true, LayoutDirection.Ltr)
            val more = composerPanelBounds(composer, safe, false, LayoutDirection.Ltr)
            assertEquals(12, composer.top - emoji.bottom)
            assertEquals(emoji.bottom, more.bottom)
            assertEquals(20, composer.right - more.right)
        }
    }

    @Test fun panelsShrinkForInsetsShortWindowsAndTheKeyboard() {
        val safe = IntRect(12, 48, 324, 260)
        for (direction in LayoutDirection.entries) {
            fun panel(top: Int) = Density(1f).composerPanelBounds(IntRect(0, top, 336, top + 34), safe, false, direction)
            assertEquals(IntRect(22, 48, 314, 260), panel(280))
            assertEquals(IntRect(22, 48, 314, 164), panel(170))
            assertEquals(0, panel(50).height)
        }
    }

    @Test fun onlyTheOpenDesktopPanelKeyGetsAFillAndItsGlyphStaysMute() {
        for (colors in listOf(FlareColors.Light, FlareColors.Dark)) {
            for (open in listOf("emoji", "more", "richText")) {
                val keys = composerToolKeys(
                    FlareStrings(), disabled = false, canEmoji = true, canVoice = true, canImage = true, canMore = true,
                    richMode = open == "richText", panelOpen = open == "more", emojiOpen = open == "emoji",
                )
                for (key in keys) {
                    val desktop = composerToolColors(key, compact = false, colors)
                    assertEquals(if (key.id == open) colors.bgHover else Color.Transparent, desktop.fill)
                    assertEquals(colors.textSecondary, desktop.glyph)
                    val phone = composerToolColors(key, compact = true, colors)
                    assertEquals(Color.Transparent, phone.fill)
                    assertEquals(if (key.id == open && open != "more") colors.primary else colors.textSecondary, phone.glyph)
                }
                val disabled = composerToolColors(keys.single { it.id == open }.copy(enabled = false), false, colors)
                assertEquals(ComposerToolColors(colors.textDisabled, Color.Transparent), disabled)
            }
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
