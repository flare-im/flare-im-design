package com.flare.im.ui

import androidx.compose.ui.graphics.Color
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ClassBMessagesTest {
    private val strings = FlareStrings()

    @Test fun storedPlaceholderNeverRevealsSenderText() {
        val raw = """{"k":"im.preview.placeholder","a":{"t":"secret"}}"""
        assertEquals(strings.previewPlaceholder, flareStoredPreviewText(raw, strings))
    }

    @Test fun copyOffersOnlyOriginalTitles() {
        val copy = FlareMessageActionAvailability(canCopy = true)
        val card = FlareCardContent("Title", userId = "user")
        assertEquals(strings.messageActionCopyTitle, messageMenuActions(copy, strings, content = card).single().label)
        assertEquals("Title", flareMessageCopyText(card))
        assertNull(flareMessageCopyText(card.copy(title = "user")))
        assertNull(flareMessageCopyText(card.copy(titleIsFallback = true)))
        assertNull(flareMessageCopyText(FlareLinkCardContent("https://example.org", "https://example.org")))
        assertNull(flareMessageCopyText(FlareAnnouncementContent("id", " ")))
        assertTrue(messageMenuActions(copy.copy(canCopy = false), strings, content = card).isEmpty())
    }

    @Test fun codeSelectionRequiresAnEnabledVisibleCopyAction() {
        val entry = FlareMessageMenuEntry("copy", "Copy", "copy")
        fun menu(vararg actions: FlareMessageMenuEntry) = FlareMessageMenu(actions.toList(), {})
        assertFalse(null.allowsCopy())
        assertFalse(menu().allowsCopy())
        assertFalse(menu(entry.copy(enabled = false)).allowsCopy())
        assertTrue(menu(entry).allowsCopy())
    }

    @Test fun spoilerCollapsesToItsLabelAgain() {
        val runs = listOf(FlareRichRun("secret", listOf(FlareRichMark.Spoiler)))
        val paint = FlareRichPaint(Color.Black, Color.Blue, Color.Red, false, false, strings.messageSpoilerReveal)
        assertEquals("secret", flareRichSpokenText(runs, paint.copy(revealed = true)))
        assertEquals(strings.messageSpoilerReveal, flareRichSpokenText(runs, paint))
    }

    @Test fun forwardSearchMatchesOnlyVisibleSenderOrPreviewAndClears() {
        val first = FlareForwardItem("Anna", plainText = "Tea")
        val second = FlareForwardItem("Bob", plainText = "Coffee")
        val record = FlareForwardContent(listOf(first, second), title = "Private")
        fun match(query: String) = record.searchVisible(query, strings, Locale.ENGLISH)
        assertEquals(listOf(first), match(" aNn "))
        assertEquals(listOf(second), match("coFFee"))
        assertTrue(match("Private").isEmpty())
        assertEquals(record.items, match(" "))
    }

    @Test fun bothMotionBadgesRetainOriginalDescription() {
        assertEquals("1/3 · ${strings.imageAnimated}", imageMotionLabel("1/3", true, strings))
        assertEquals(strings.imageAnimated, imageMotionLabel(null, true, strings))
        assertEquals("Picture", imageMotionLabel("Picture", false, strings))
    }

    @Test fun receiptHintsFollowTheirOwnFocusAndHover() {
        assertTrue(showMessageHint(true, false, true, false))
        assertTrue(showMessageHint(true, true, false, false))
        assertFalse(showMessageHint(true, false, false, false))
        assertFalse(showMessageHint(false, true, true, false))
    }

    @Test fun stickerExhaustsLocalAndRemoteSourcesBeforeFailure() {
        val remote = "https://example.org/sticker"
        val sources = flareStickerSources("a", null, remote)
        assertEquals(remote, sources.last())
        assertNull(sources.getOrNull(sources.size))
        assertTrue(flareStickerSources("", null, "file:///a").isEmpty())
        assertTrue(strings.stickerLoadFailed.isNotBlank())
    }
}
