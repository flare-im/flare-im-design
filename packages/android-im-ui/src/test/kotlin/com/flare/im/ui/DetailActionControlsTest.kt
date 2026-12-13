package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class DetailActionControlsTest {
    @Test
    fun joinChoicesKeepTheHostsLabelsAndAnswersInOrder() {
        val labels = flareGroupDetailLabels(flareStringsEnglish())
        val decisions = GroupJoinDecision.entries
        assertEquals(listOf(labels.approve, labels.reject), decisions.map { it.label(labels) })
        assertEquals(listOf(FlareButtonVariant.Primary, FlareButtonVariant.Secondary), decisions.map { it.variant })
        assertEquals(listOf(true, false), decisions.map { it.approved })
    }

    @Test
    fun busyPermissionPromptKeepsDismissVisibleButDisabledUntilIdle() {
        for (state in FlarePermissionState.entries) {
            val busy = permissionActions(state, hasRequest = true, hasOpenSettings = true, hasDismiss = true, busy = true)
            val idle = permissionActions(state, hasRequest = true, hasOpenSettings = true, hasDismiss = true)
            assertEquals(state != FlarePermissionState.Granted, busy.dismiss)
            assertFalse(busy.enabled)
            assertTrue(idle.enabled)
            assertEquals(idle, busy.copy(enabled = true))
        }
    }

    @Test
    fun unknownMessageRequiresBothLabelAndHandlerAndOnlyActsOnTap() {
        var calls = 0
        val handler: () -> Unit = { calls++ }
        assertNull(unknownMessageAction("  ", handler))
        assertNull(unknownMessageAction("Open", null))
        val action = assertNotNull(unknownMessageAction("Open", handler))
        assertEquals(0, calls)
        action()
        assertEquals(1, calls)
    }
}
