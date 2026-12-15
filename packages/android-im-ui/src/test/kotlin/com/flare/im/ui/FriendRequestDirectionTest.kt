package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals

/** Friend requests carry their direction; an outgoing one reads as pending with a withdraw label. */
class FriendRequestDirectionTest {
    @Test fun onlyPendingRequestsOfferActionsInsteadOfAResult() {
        val pending = FriendRequest("r1", "Ann", direction = FriendRequestDirection.Outgoing)
        assertEquals(FriendRequestState.Pending, pending.state)
        for ((app, strings) in listOf(FlareAppStrings.zhCN to FlareStrings(), FlareAppStrings.enUS to flareStringsEnglish())) {
            for (state in FriendRequestState.entries) {
                val expected = if (state == FriendRequestState.Pending) null else strings.newFriendRequestsProcessed
                assertEquals(expected, requestOutcome(state, app, strings, pending.direction))
            }
            assertEquals(null, requestOutcome(pending.state, app, strings))
            assertEquals(strings.messageSending, requestOutcome(FriendRequestState.Sending, app, strings))
            assertEquals(app.contactsAccepted, requestOutcome(FriendRequestState.Accepted, app, strings))
            assertEquals(app.contactsRejected, requestOutcome(FriendRequestState.Rejected, app, strings))
            assertEquals(app.contactsCancelled, requestOutcome(FriendRequestState.Cancelled, app, strings))
            assertEquals(strings.messageExpired, requestOutcome(FriendRequestState.Expired, app, strings))
            assertEquals(app.previewUnknown, requestOutcome(FriendRequestState.Unknown, app, strings))
        }
    }

    @Test fun requestsAreIncomingUnlessSaidOtherwise() {
        assertEquals(FriendRequestDirection.Incoming, FriendRequest("r1", "Ann").direction)
        assertEquals(FriendRequestDirection.Outgoing, FriendRequest("r2", "Kai", direction = FriendRequestDirection.Outgoing).direction)
    }

    @Test fun outgoingCopyIsLocalizable() {
        val zh = FlareStrings()
        assertEquals("等待验证", zh.newFriendRequestsPending)
        assertEquals("撤回", zh.newFriendRequestsWithdraw)
        val en = FlareStrings {
            newFriendRequestsPending = "Pending"
            newFriendRequestsWithdraw = "Withdraw"
            bottomSheetLabel = "Bottom sheet"
        }
        assertEquals("Pending", en.newFriendRequestsPending)
        assertEquals("Withdraw", en.newFriendRequestsWithdraw)
        assertEquals("Bottom sheet", en.bottomSheetLabel)
        assertEquals("底部面板", zh.bottomSheetLabel)
    }
}
