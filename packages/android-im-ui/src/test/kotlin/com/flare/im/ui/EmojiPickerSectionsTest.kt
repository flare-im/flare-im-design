package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals

class EmojiPickerSectionsTest {
    private val keys = listOf("two_hearts", "wave_hand", "smiling_face_with_hearts")
    private val recent = listOf("wave_hand", "removed", "two_hearts")

    @Test fun clearingSearchShowsOnlyAvailableRecentsAndKeepsCatalogOrder() {
        val shown = emojiPickerSections(recent, keys, "  ")
        assertEquals(listOf("wave_hand", "two_hearts"), shown.recent)
        assertEquals(keys, shown.keys)
        val overLimit = (0..FLARE_EMOJI_RECENT_MAX).map { "emoji_$it" }
        assertEquals(overLimit.take(FLARE_EMOJI_RECENT_MAX), emojiPickerSections(overLimit, overLimit, "").recent)
    }

    @Test fun searchMatchesEnglishKeyFragmentsIgnoringCaseAndHidesRecents() {
        val shown = emojiPickerSections(recent, keys, "  _HeArTs  ")
        assertEquals(EmojiPickerSections(emptyList(), listOf("two_hearts", "smiling_face_with_hearts")), shown)
        assertEquals(EmojiPickerSections(emptyList(), emptyList()), emojiPickerSections(recent, keys, "removed"))
    }

    @Test fun searchFindsTheChineseNameEvenWhenItIsUnrelatedToTheKey() {
        val asset = FlareEmojiAssetRegistration(
            key = "wave_hand",
            animatedUri = "file:///wave_hand.webp",
            labels = mapOf("en" to "Waving", "zh-Hans" to "挥手问好"),
        )
        FlareEmojiStickerCatalog.registerEmojiAssets(listOf(asset))
        try {
            assertEquals(listOf(asset.key), emojiPickerSections(recent, keys, "问好").keys)
            assertEquals(emptyList(), emojiPickerSections(recent, keys - asset.key, "问好").keys)
        } finally {
            FlareEmojiStickerCatalog.unregisterEmojiAsset(asset.key)
        }
    }
}
