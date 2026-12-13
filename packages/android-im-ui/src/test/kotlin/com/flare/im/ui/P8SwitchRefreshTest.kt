package com.flare.im.ui

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.unit.Velocity
import kotlinx.coroutines.runBlocking
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class P8SwitchRefreshTest {
    @Test fun conversationSwitchesUseTheActiveKitsLabels() {
        assertEquals(FlareConversationDetailsLabels(), conversationDetailLabels(FlareStrings()))
        val strings = flareStringsEnglish()
        val labels = conversationDetailLabels(strings)
        assertEquals(strings.conversationDetailsMute, labels.mute)
        assertEquals(strings.conversationDetailsPin, labels.pin)
    }

    @Test fun notificationPreferencesUseKitToggleRowsWithHostLabelsAndSelection() {
        val preference = FlareNotificationPreference("message", "title", "detail", value = true, enabled = true)
        val row = preference.toggleRow(FlareCapabilityState.Available, handled = true)
        assertEquals(FlareSettingKind.Toggle, row.kind)
        assertEquals(preference.id, row.key)
        assertEquals(preference.title, row.label)
        assertEquals(preference.detail, row.description)
        assertTrue(row.value)
        assertFalse(row.disabled)
    }

    @Test fun everyNotificationGateDisablesItsSwitchWithoutLosingTheValue() {
        val preference = FlareNotificationPreference("message", "title", "detail", value = true, enabled = true)
        val allowed = FlareCapabilityState.Available
        for (permission in FlareCapabilityState.entries.filterNot { it == allowed }) {
            val row = preference.toggleRow(permission, handled = true)
            assertTrue(row.disabled)
            assertTrue(row.value)
        }
        assertTrue(preference.copy(enabled = false).toggleRow(allowed, handled = true).disabled)
        assertTrue(preference.copy(busy = true).toggleRow(allowed, handled = true).disabled)
        assertTrue(preference.toggleRow(allowed, handled = false).disabled)
    }

    private val user = NestedScrollSource.UserInput
    private val threshold = FlareSizes.touchTarget.value
    private val drag = Offset(0f, threshold)

    @Test fun aPullOnlySeesUnusedVerticalFingerMotionAtTheTop() = runBlocking {
        val pull = PullRefreshGesture(threshold) { error("unexpected refresh") }
        assertEquals(Offset.Zero, pull.onPreScroll(drag, user))
        assertEquals(Offset.Zero, pull.onPostScroll(drag, Offset.Zero, user))
        assertEquals(Offset.Zero, pull.onPostScroll(Offset.Zero, drag, NestedScrollSource.SideEffect))
        assertEquals(Offset.Zero, pull.onPostScroll(Offset.Zero, -drag, user))
        assertEquals(Offset.Zero, pull.onPostScroll(Offset.Zero, Offset(threshold, 0f), user))
        assertEquals(0f, pull.progress)
        assertEquals(Velocity.Zero, pull.onPreFling(Velocity(threshold, threshold)))
    }

    @Test fun aShortPullAndAnArmedPullRetractedBeforeReleaseBothCancel() = runBlocking {
        val pull = PullRefreshGesture(threshold) { error("unexpected refresh") }
        pull.onPostScroll(drag / 2f, drag / 2f, user)
        assertEquals(0.5f, pull.progress)
        pull.onPreFling(Velocity.Zero)
        assertEquals(0f, pull.progress)
        pull.onPostScroll(Offset.Zero, drag, user)
        assertEquals(1f, pull.progress)
        // Negating the whole Offset produces a negative-zero x, which differs in its packed bits.
        assertEquals(Offset(0f, -threshold), pull.onPreScroll(Offset(0f, -threshold * 2f), user))
        assertEquals(0f, pull.progress)
        assertEquals(Velocity.Zero, pull.onPreFling(Velocity(0f, -threshold)))
    }

    @Test fun releaseAtOrPastTheThresholdAsksOnceAndLeavesHorizontalVelocityAlone() = runBlocking {
        var pulls = 0
        val pull = PullRefreshGesture(threshold) { pulls++ }
        for (number in 1..2) {
            val vertical = drag * number.toFloat()
            val diagonal = Offset(threshold, vertical.y)
            assertEquals(vertical, pull.onPostScroll(Offset.Zero, diagonal, user))
            assertEquals(1f, pull.progress)
            assertEquals(number - 1, pulls)
            assertEquals(Velocity(0f, threshold), pull.onPreFling(Velocity(threshold, threshold)))
            assertEquals(0f, pull.progress)
            pull.onPreFling(Velocity.Zero)
            assertEquals(number, pulls)
        }
    }
}
