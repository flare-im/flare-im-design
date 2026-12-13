package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class EmojiRecentVectorsTest {
    private fun strs(value: Any?): List<String> = (value as List<*>).map { it as String }

    @Test fun emojiRecent() {
        val table = SpecTables.table("emoji-recent-vectors.json")
        assertEquals(FLARE_EMOJI_RECENT_MAX, table.int("max"))
        val insertions = table.items("cases")
        val visibility = table.items("visibleCases")
        assertTrue(insertions.isNotEmpty() && visibility.isNotEmpty())
        for (case in insertions) {
            assertEquals(
                strs(case["expected"]),
                flareRecordEmojiUse(strs(case["recent"]), case.str("key")!!),
                case.str("id"),
            )
        }
        for (case in visibility) {
            assertEquals(
                strs(case["expected"]),
                flareVisibleRecentEmoji(strs(case["recent"]), strs(case["available"])),
                case.str("id"),
            )
        }
    }
}
