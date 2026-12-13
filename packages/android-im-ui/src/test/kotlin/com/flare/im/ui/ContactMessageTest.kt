package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ContactMessageTest {
    @Test fun localizedFootersDistinguishContactsFromApplicationCards() {
        val zh = FlareStrings()
        val en = flareStringsEnglish()
        assertEquals("个人名片", FlareCardKind.Personal.footer(zh))
        assertEquals("群名片 · 仅供查看", FlareCardKind.Group.footer(zh))
        assertEquals("Contact card", FlareCardKind.Personal.footer(en))
        assertEquals("Group card · view only", FlareCardKind.Group.footer(en))
        assertNull(FlareCardKind.Generic.footer(zh))
        assertEquals(FlareSizes.componentPersonalCardWidth, FlareCardKind.Personal.width)
        assertEquals(FlareSizes.componentRichCardWidth, FlareCardKind.Generic.width)
    }

    @Test fun groupsNeverOfferAProfileOrMediaTapEvenWithAnId() {
        val group = FlareCardContent("Weekend", userId = "group-id", kind = FlareCardKind.Group)
        assertFalse(group.acceptsTap)
        assertNull(contactCardOpener(group, { error("profile") }, { error("media") }))
        assertNull(flareContentTap(group, hasMediaHandler = true, hasFileHandler = true))
    }

    @Test fun aPersonalCardNeedsAResolvedTargetAndAHandler() {
        val unresolved = FlareCardContent("Ann", userId = " ", kind = FlareCardKind.Personal)
        assertNull(contactCardOpener(unresolved, { error("profile") }, { error("media") }))
        val resolved = unresolved.copy(userId = "ann")
        assertTrue(resolved.acceptsTap)
        assertNull(contactCardOpener(resolved, null, null))
        var target: String? = null
        contactCardOpener(resolved, { target = it }, null)!!.invoke("other")
        assertEquals("ann", target)
    }

    @Test fun cardAvatarsOnlyUseExplicitWebAddresses() {
        assertEquals("https://cdn.example/avatar", cardAvatarUrl(" https://cdn.example/avatar "))
        for (url in listOf(null, "", "relative/path", "file:///private/avatar", "content://local/photo", "https://")) {
            assertNull(cardAvatarUrl(url))
        }
    }
}
