package com.flare.im.ui

import android.view.KeyEvent
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ComposerParityTest {
    @Test fun enterBelongsToHardwareWithoutShiftOrAnImeCandidate() {
        for (key in listOf(KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER)) {
            assertTrue(composerHardwareSubmit(key, shift = false, composing = false, software = false))
            assertFalse(composerHardwareSubmit(key, shift = true, composing = false, software = false))
            assertFalse(composerHardwareSubmit(key, shift = false, composing = true, software = false))
            assertFalse(composerHardwareSubmit(key, shift = false, composing = false, software = true))
        }
        assertFalse(composerHardwareSubmit(KeyEvent.KEYCODE_SPACE, false, false, false))
    }

    @Test fun textEditHidesRichFormatting() {
        val keys = composerToolKeys(
            FlareStrings(), disabled = false, canEmoji = true, canVoice = false, canImage = true,
            canMore = false, richMode = false, panelOpen = null, editing = true,
        )
        assertFalse(keys.any { it.id == "richText" })
    }

    @Test fun onlyImagesAndVideosAskForCaptions() {
        val zh = FlareStrings()
        val en = flareStringsEnglish()
        assertEquals("添加图片说明", FlareMediaKind.Image.captionPlaceholder(zh))
        assertEquals("Add a video caption", FlareMediaKind.Video.captionPlaceholder(en))
        assertNull(FlareMediaKind.File.captionPlaceholder(zh))
    }

    @Test fun scrubbingClampsToDurationAndUsesWholeSeconds() {
        assertEquals(0, videoSeekPosition(-1f, 1000))
        assertEquals(0, videoSeekPosition(570f, 0))
        assertEquals(331, videoSeekPosition(331f, 1999))
        assertEquals(1999, videoSeekPosition(2400f, 1999))
        assertEquals("1:00", videoClock(60999))
    }
}
