package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ClassBCallsTest {
    private val strings = FlareStrings()

    @Test fun answeredSingleCallsHaveDirection() {
        fun label(outgoing: Boolean) = callRecordMediaLabel("Voice", FlareCallRecordStatus.Duration, outgoing, strings)
        assertEquals("Voice · ${strings.callRecordDirectionOutgoing}", label(true))
        assertEquals("Voice · ${strings.callRecordDirectionIncoming}", label(false))
        assertEquals("Voice", callRecordMediaLabel("Voice", FlareCallRecordStatus.Missed, true, strings))
    }

    @Test fun peerDetailsPrecedeCallbackConfirmation() {
        val info = FlareCallRecordDetails("Peer", null)
        val action = FlareCallRecordAction.CallBack
        assertEquals(CallPrompt.Details, callRecordPrompt(action, true, info))
        assertEquals(CallPrompt.Confirm, callRecordPrompt(action, true, null))
        assertNull(callRecordPrompt(action, false, info))
    }

    @Test fun groupJoinAlwaysRequiresConfirmationAndACurrentAction() {
        assertEquals(CallPrompt.Confirm, callRecordPrompt(FlareCallRecordAction.Join, true, null))
        assertNull(callRecordPrompt(FlareCallRecordAction.Join, false, null))
        assertNull(callRecordPrompt(null, true, null))
    }
}
