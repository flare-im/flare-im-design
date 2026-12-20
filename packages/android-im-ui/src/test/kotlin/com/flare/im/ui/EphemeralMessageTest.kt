package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class EphemeralMessageTest {
    private val strings = FlareStrings()
    private val message = FlareMessageData("id", "peer", "Peer", FlareTextContent("residual body"))

    @Test fun retainedAndExpiredQuotesNeverExposeStoredTextOrPhotos() {
        val notices = mapOf(
            FlareMessageEphemeralState.ReadOnce to strings.messageReadOnce,
            FlareMessageEphemeralState.BurnAfterRead to strings.messageBurnAfterRead,
            FlareMessageEphemeralState.Expired to strings.messageExpired,
        )
        for ((state, notice) in notices) {
            val retained = message.copy(lifecycle = FlareMessageLifecycle(ephemeral = state))
            assertTrue(retained.isEphemeral)
            assertEquals(notice, flareReplyTarget(retained, strings).summary)
            assertFalse(flareLocatedAnnouncement(retained, strings).contains("residual"))
            val photo = retained.copy(content = FlareImageContent("https://example.org/image"))
            assertTrue(flareImageGalleryItems(listOf(photo)).isEmpty())
            assertNull(flareMediaDownloadStateKey(photo, photo.content))
        }
        assertFalse(message.isEphemeral)
        assertEquals("residual body", flareReplyTarget(message, strings).summary)
    }

    @Test fun senderEphemeralCopyIsDistinctFromRecipientHintsInBothLocales() {
        for (localeStrings in listOf(FlareStrings(), flareStringsEnglish())) {
            assertTrue(localeStrings.messageReadOnceSentHint.isNotBlank())
            assertTrue(localeStrings.messageBurnSentHint.isNotBlank())
            assertTrue(localeStrings.messageEphemeralSentExpired.isNotBlank())
            assertTrue(localeStrings.messageEphemeralSentExpiredDetail.isNotBlank())
            assertFalse(localeStrings.messageReadOnceSentHint == localeStrings.messageReadOnceHint)
            assertFalse(localeStrings.messageBurnSentHint == localeStrings.messageBurnHint)
            assertFalse(localeStrings.messageEphemeralSentExpired == localeStrings.messageExpired)
        }
    }
}
