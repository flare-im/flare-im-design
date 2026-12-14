package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ChatParityTest {
    @Test fun inviteSelectionPreservesOrderAndRespondsToRetractionsAndLowerLimits() {
        val current = FlareContactPickerGroup("members", entries = listOf(
            FlareContactPickerEntry("a", "A"), FlareContactPickerEntry("b", "B"),
        ))
        val selected = listOf("gone", "b", "a")
        assertEquals(listOf("b"), contactPickerSelection(selected, listOf(current), 1, remote = false))
        assertEquals(selected, contactPickerSelection(selected, listOf(current), null, remote = true))
        assertEquals(selected, contactPickerToggled(selected, "new", 3))
        assertEquals(listOf("gone", "a"), contactPickerToggled(selected, "b", 3))
        assertEquals("OK (3/11)", contactPickerConfirm("OK", 3, 11))
        assertEquals("OK", contactPickerConfirm("OK", 0, 11))
    }

    @Test fun latePhotosUpdateTheAvatarWithoutReplacingTheMessage() {
        val row = FlareMessageData("m", "user", "Sender", FlareTextContent("hello"), senderAvatarUrl = "snapshot")
        assertEquals("snapshot", timelineAvatar(row, mapOf("other" to "unrelated")))
        assertEquals("snapshot", timelineAvatar(row, mapOf("user" to " ")))
        assertEquals("current", timelineAvatar(row, mapOf("user" to "current")))
        assertEquals("snapshot", row.senderAvatarUrl)
    }

    @Test fun mobileGridPagesEightActionsAtATimeAndRetainsOrder() {
        val actions = (1..17).toList()
        val rows = FlareComposerPanelFormFactor.Mobile.defaultRows()
        val pages = composerPanelPages(actions, rows, composerPanelColumns)
        assertEquals(2, rows)
        assertEquals(4, composerPanelColumns)
        assertEquals(listOf(8, 8, 1), pages.map { it.size })
        assertEquals(actions, pages.flatten())
        assertEquals(0, composerPanelPage(2, pages.take(1).size))
    }

    private val gift = PluginViewModel(
        true, "gift",
        actions = listOf(PluginViewAction("show", "Open")),
        presentation = mapOf("renderer" to "redPacket.card", "actions" to mapOf("open" to "show")),
    )

    @Test fun copiesCannotStartAnActionOrLookLikeTheyAreOpening() {
        val strings = FlareStrings()
        val copy = gift.copy(unavailableReason = PluginUnavailableReason.UnboundCopy)
        val action = resolvedPacketAction(copy, pending = true, offline = false)
        assertFalse(action.busy)
        assertEquals(null, action.id)
        assertEquals(strings.packetUnavailable, redPacketCardStatus(
            FlareRedPacketCardState.Unopened, null, action.busy, action.id == null, strings,
        ))
        assertEquals(strings.packetStateExpired, redPacketCardStatus(
            FlareRedPacketCardState.Expired, null, action.busy, action.id == null, strings,
        ))
    }

    @Test fun onlyARealPendingActionShowsTheBusyLabel() {
        val strings = FlareStrings()
        val pending = resolvedPacketAction(gift, pending = true, offline = false)
        assertTrue(pending.busy)
        assertEquals("show", pending.id)
        assertEquals(strings.packetBusy, redPacketCardStatus(
            FlareRedPacketCardState.Unopened, null, pending.busy, pending.id == null, strings,
        ))
        val unavailable = ResolvedPacketAction(busy = false, id = null)
        assertEquals(unavailable, resolvedPacketAction(gift, pending = false, offline = true))
        assertEquals(unavailable, resolvedPacketAction(gift.copy(actions = emptyList()), pending = true, offline = false))
        assertEquals(unavailable, resolvedPacketAction(gift.copy(available = false), pending = true, offline = false))
    }

    @Test fun onlyStockBrandFollowsTheDisplayLanguage() {
        val localized = FlareStrings { packetBrand = "Gift" }
        assertEquals("Gift", redPacketBrandLabel(FlareStrings().packetBrand, localized))
        assertEquals("Custom", redPacketBrandLabel("Custom", localized))
    }
}
