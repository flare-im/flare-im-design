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

    @Test fun directoryProfileMomentAndMessageModelsCarryOptionalAvatarLocalPath() {
        val profile = UserProfile(id = "u1", name = "Me", avatarUrl = "https://x/me.png", avatarLocalPath = "/cache/me.png")
        val contact = Contact(id = "c1", name = "Ann", avatarUrl = "https://x/ann.png", avatarLocalPath = "/cache/ann.png")
        val group = GroupSummary(id = "g1", name = "Team", avatarUrl = "https://x/team.png", avatarLocalPath = "/cache/team.png")
        val author = MomentAuthor(id = "a1", name = "Bob", avatarUrl = "https://x/bob.png", avatarLocalPath = "/cache/bob.png")
        val msg = FlareMessageData(
            id = "m1", senderId = "u2", senderName = "Carl", content = FlareTextContent("hi"),
            senderAvatarUrl = "https://x/carl.png", senderAvatarLocalPath = "/cache/carl.png",
        )
        assertEquals(File("/cache/me.png"), avatarModels(profile.avatarUrl, profile.avatarLocalPath).first())
        assertEquals(File("/cache/ann.png"), avatarModels(contact.avatarUrl, contact.avatarLocalPath).first())
        assertEquals(File("/cache/team.png"), avatarModels(group.avatarUrl, group.avatarLocalPath).first())
        assertEquals(File("/cache/bob.png"), avatarModels(author.avatarUrl, author.avatarLocalPath).first())
        assertEquals(File("/cache/carl.png"), avatarModels(msg.senderAvatarUrl, msg.senderAvatarLocalPath).first())
        // Default null preserves zero-breaking-change compatibility for existing callers.
        assertEquals(null, UserProfile(id = "u0", name = "Default").avatarLocalPath)
        assertEquals(null, Contact(id = "c0", name = "Default").avatarLocalPath)
        assertEquals(null, GroupSummary(id = "g0", name = "Default").avatarLocalPath)
        assertEquals(null, MomentAuthor("a0", "Default").avatarLocalPath)
    }
}
