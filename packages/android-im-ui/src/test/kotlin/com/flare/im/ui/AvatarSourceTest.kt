package com.flare.im.ui

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals

class AvatarSourceTest {
    @Test fun imageSlotWinsOverUrl() {
        assertEquals(AvatarSource.Slot, avatarSource(hasImageSlot = true, avatarUrl = "https://x/a.png"))
    }

    @Test fun urlUsedWhenNoSlot() {
        assertEquals(AvatarSource.Url, avatarSource(hasImageSlot = false, avatarUrl = "https://x/a.png"))
    }

    @Test fun blankUrlFallsBackToInitials() {
        assertEquals(AvatarSource.Initials, avatarSource(hasImageSlot = false, avatarUrl = null))
        assertEquals(AvatarSource.Initials, avatarSource(hasImageSlot = false, avatarUrl = "  "))
    }

    @Test fun localCopyLoadsBeforeTheAddress() {
        assertEquals(listOf(File("/cache/a.png"), "https://x/a.png"), avatarModels("https://x/a.png", " /cache/a.png "))
        assertEquals(AvatarSource.Url, avatarSource(hasImageSlot = false, avatarUrl = null, localPath = "/cache/a.png"))
    }

    @Test fun anAddressIsNeverReadFromTheDevice() {
        for (address in listOf("/data/a.png", "file:///data/a.png", "content://media/1")) {
            assertEquals(emptyList(), avatarModels(address, null))
            assertEquals(AvatarSource.Initials, avatarSource(hasImageSlot = false, avatarUrl = address))
        }
    }

    @Test fun aRowsLocalCopyIsItsAvatarsFirstSource() {
        val row = ConversationRowData(id = "c1", title = "Ann", avatarUrl = "https://x/a.png", avatarLocalPath = "/cache/a.png")
        assertEquals("/cache/a.png", row.copy(typing = true).avatarLocalPath)
        assertEquals(File("/cache/a.png"), avatarModels(row.avatarUrl, row.avatarLocalPath).first())
    }
}
