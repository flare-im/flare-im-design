package com.flare.im.ui

import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class CallDeviceMenuTest {
    private val group = FlareCallDeviceGroup(
        kind = FlareCallDeviceKind.Speaker,
        label = FlareStrings().speaker,
        devices = listOf(
            FlareCallDevice("", "Missing"),
            FlareCallDevice("default", "System"),
            FlareCallDevice("usb", "USB"),
            FlareCallDevice("usb", "Duplicate"),
            FlareCallDevice("headset", "Headset", disabled = true),
        ),
    )

    @Test fun hardwareRowsKeepTheFirstDevicePerIdAndOnlyReportEnabledChoices() {
        val selected = mutableListOf<Pair<FlareCallDeviceKind, String>>()
        val rows = callDeviceChoices(group, FlareCapabilityState.Available) { kind, id -> selected += kind to id }
        assertEquals(listOf("System", "USB", "Headset"), rows.map { it.device.label })
        assertEquals(listOf(true, false, false), rows.map { it.selected })
        assertEquals(listOf(true, true, false), rows.map { it.choose != null })
        rows[1].choose?.invoke()
        assertEquals(listOf(FlareCallDeviceKind.Speaker to "usb"), selected)
        assertFalse(rows[1].selected, "The request must not change the confirmed selection.")
    }

    @Test fun missingSelectionShowsNoCheckAndAnUnavailableDeviceKeepsItsConfirmedCheck() {
        fun selected(id: String) =
            callDeviceChoices(group.copy(selectedId = id), FlareCapabilityState.Available, null)
                .filter { it.selected }.map { it.device.id }
        assertTrue(selected("gone").isEmpty())
        assertEquals(listOf("headset"), selected("headset"))
    }

    @Test fun revocationBusyAndMissingCallbackKeepTheListReadOnly() {
        val unexpected = { _: FlareCallDeviceKind, _: String -> error("No changes allowed") }
        for (state in FlareCapabilityState.entries.filterNot { it == FlareCapabilityState.Available }) {
            assertTrue(callDeviceChoices(group, state, unexpected).all { it.choose == null })
        }
        assertTrue(callDeviceChoices(group.copy(busy = true), FlareCapabilityState.Available, unexpected).all { it.choose == null })
        assertTrue(callDeviceChoices(group, FlareCapabilityState.Available, null).all { it.choose == null })
    }

    @Test fun shortWindowsKeepEvenATallDeviceListOnScreen() {
        val position = CallDeviceListPosition(gap = 8, margin = 12)
        val anchor = IntRect(170, 240, 226, 296)
        val window = IntSize(280, 320)
        assertEquals(IntOffset.Zero, position.calculatePosition(anchor, window, LayoutDirection.Ltr, window))
        assertEquals(IntOffset(4, 6), position.calculatePosition(anchor, window, LayoutDirection.Rtl, IntSize(272, 308)))
    }
}
