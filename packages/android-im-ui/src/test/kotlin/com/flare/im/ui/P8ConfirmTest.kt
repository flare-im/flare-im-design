package com.flare.im.ui

import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.yield
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull

class P8ConfirmTest {
    @Test fun dismissalAfterFailureCancelsWithoutRepeatingTheActionAndTheNextRequestStartsClean() = runBlocking {
        val dialogs = FlareDialogState()
        val strings = FlareStrings()
        var calls = 0
        val request = FlareConfirmOptions(
            title = strings.groupDetailLeave, description = strings.groupDetailLeaveConfirmText,
            action = { calls++; error(strings.retry) },
        )
        val first = async(start = CoroutineStart.UNDISPATCHED) { dialogs.confirm(request) }
        dialogs.accept()
        withTimeout(2_000) { while (dialogs.request?.error == null) yield() }
        assertEquals(strings.retry, dialogs.request?.error)
        assertEquals(request, dialogs.request?.confirm)
        dialogs.cancel()
        assertFalse(first.await())
        assertNull(dialogs.request)
        val next = async(start = CoroutineStart.UNDISPATCHED) { dialogs.confirm(request) }
        assertNull(dialogs.request?.error)
        dialogs.cancel()
        assertFalse(next.await())
        assertEquals(1, calls)
    }
}
