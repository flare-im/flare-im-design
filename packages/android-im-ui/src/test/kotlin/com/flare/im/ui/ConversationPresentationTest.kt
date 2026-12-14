package com.flare.im.ui

import androidx.compose.ui.text.font.FontWeight
import kotlin.test.Test
import kotlin.test.assertEquals

class ConversationPresentationTest {
    @Test fun scopeSheetListsDirectBeforeGroupsAndChecksOnlyTheActiveScope() {
        val items = conversationScopeChoices(ConversationScope.Direct) { it.name }
        assertEquals(listOf("All", "Direct", "Groups", "Muted"), items.map { it.id })
        assertEquals(listOf("chats", "user-round", "people", "mute"), items.map { it.icon })
        assertEquals(listOf(false, true, false, false), items.map { it.pressed })
    }

    @Test fun canonicalStateCombinations() {
        // The four-bit truth table is frozen by spec/conversation-state-vectors.json.
        val expected = listOf("normal", "failed", "draft", "failed", "typing", "failed", "draft", "failed",
            "mention", "failed", "draft", "failed", "typing", "failed", "draft", "failed")
        for (mask in 0 until 64) {
            val row = ConversationRowData(id = "$mask", title = "Chat", failed = mask and 1 != 0,
                draftPreview = if (mask and 2 != 0) "Review checklist" else " ", typing = mask and 4 != 0,
                mentioned = mask and 8 != 0, pinned = mask and 16 != 0, muted = mask and 32 != 0)
            assertEquals(expected[mask % 16], row.previewKind, "mask=$mask")
            assertEquals(when { row.muted -> "mute"; row.pinned -> "pin"; else -> null }, row.statusIcon)
            val prefix = row.previewPrefix(FlareStrings())
            when (row.previewKind) {
                "mention" -> {
                    assertEquals("[有人@我] ", prefix)
                    assertEquals("[Mentioned you] ", row.previewPrefix(flareStringsEnglish()))
                }
                "draft" -> assertEquals("[草稿] ", prefix)
                "failed" -> assertEquals("[${FlareStrings().messageFailed}] ", prefix)
                else -> assertEquals("", prefix)
            }
        }
    }

    @Test fun onlySelectionOnDesktopEmphasizesTheTitle() {
        for (active in listOf(false, true)) assertEquals(FontWeight.SemiBold, conversationTitleWeight(true, active))
        assertEquals(FontWeight.SemiBold, conversationTitleWeight(false, false))
        assertEquals(FontWeight.Bold, conversationTitleWeight(false, true))
    }

    @Test fun unreadCountBounds() {
        for ((count, label) in listOf(-1 to "0", 0 to "0", 1 to "1", 99 to "99", 100 to "100", 999 to "999", 1000 to "999+")) {
            assertEquals(label, ConversationRowData(id = "one", title = "Chat", unreadCount = count).unreadLabel)
        }
    }
}
