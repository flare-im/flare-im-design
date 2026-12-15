package com.flare.im.ui

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals

class EmojiPickerSectionsTest {
    private val keys = listOf("two_hearts", "wave_hand", "smiling_face_with_hearts")
    private val recent = listOf("wave_hand", "removed", "two_hearts")

    @Test fun bundledCatalogStartsWithSmilingFaceAndRetainsEveryEntry() {
        val manifest = FlareJson.parse(File("src/main/assets/emoji-sticker/manifest.json").readText()) as Map<*, *>
        val bundled = (manifest.obj("emoji")!!["keys"] as List<*>).map { it as String }
        val ordered = emojiPickerSections(emptyList(), bundled + "custom").keys
        assertEquals(157, bundled.size)
        assertEquals(listOf("smiling_face", "face_with_tears_of_joy", "grinning_face_with_big_eyes"), ordered.take(3))
        assertEquals("grinning_cat", ordered[23])
        assertEquals("alien", ordered[24])
        assertEquals("custom", ordered.last())
        assertEquals(bundled.sorted(), ordered.dropLast(1).sorted())
    }

    @Test fun showsOnlyAvailableRecentsAndKeepsCatalogOrder() {
        val shown = emojiPickerSections(recent, keys)
        assertEquals(listOf("wave_hand", "two_hearts"), shown.recent)
        assertEquals(listOf("smiling_face_with_hearts", "two_hearts", "wave_hand"), shown.keys)
        val overLimit = (0..FLARE_EMOJI_RECENT_MAX).map { "emoji_$it" }
        assertEquals(overLimit.take(FLARE_EMOJI_RECENT_MAX), emojiPickerSections(overLimit, overLimit).recent)
    }
}
