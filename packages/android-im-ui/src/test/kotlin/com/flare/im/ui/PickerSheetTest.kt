package com.flare.im.ui

import androidx.compose.ui.unit.dp
import java.time.LocalTime
import java.time.YearMonth
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class PickerSheetTest {
    @Test fun aPickerUsesItsOwnFieldWidthRegardlessOfTheSelectedText() {
        assertEquals(FlareSizes.componentSelectFieldMinWidth, PickerFieldKind.Select.minWidth)
        assertEquals(FlareSizes.componentTimeFieldMinWidth, PickerFieldKind.Time.minWidth)
        assertEquals(FlareSizes.componentDateFieldMinWidth, PickerFieldKind.Date.minWidth)
    }

    @Test fun ordinaryAndMessageSheetsHaveOneAbsoluteHeightCap() {
        for (available in listOf(0.dp, 240.dp, 700.dp)) {
            val cap = available * FlareSizes.componentMessageSheetMaxHeightRatio
            assertEquals(cap, flareSheetHeightCap(null, available))
            assertEquals(cap, flareSheetHeightCap(available, available))
            assertEquals(cap / 2, flareSheetHeightCap(cap / 2, available))
            assertEquals(0.dp, flareSheetHeightCap((-1).dp, available))
        }
        for (compact in listOf(true, false)) {
            assertEquals(FlareResolvedOverlay.Sheet, resolveOverlayPresentation(FlareSheetPresentation.Sheet, compact))
        }
    }

    @Test fun sundayFirstCalendarPadsBothSidesAndIncludesLeapDayOnlyWhenValid() {
        for (year in listOf(2023, 2024)) {
            for (number in 1..12) {
                val month = YearMonth.of(year, number)
                val weeks = pickerWeeks(month)
                assertTrue(weeks.all { it.size == 7 })
                assertEquals(month.atDay(1).dayOfWeek.value % 7, weeks.first().indexOfFirst { it != null })
                assertEquals((1..month.lengthOfMonth()).map(month::atDay), weeks.flatten().filterNotNull())
            }
        }
        assertEquals(6, pickerWeeks(YearMonth.of(2024, 3)).size)
        assertEquals(4, pickerWeeks(YearMonth.of(2026, 2)).size)
    }

    @Test fun boundsIncludeBothEndpointsAndDisallowOutOfRangeShortcuts() {
        val leapDay = "2024-02-29"
        assertTrue(pickerDateEnabled(leapDay, null, null))
        assertTrue(pickerDateEnabled(leapDay, leapDay, leapDay))
        assertFalse(pickerDateEnabled(leapDay, "2024-03-01", null))
        assertFalse(pickerDateEnabled(leapDay, null, "2024-02-28"))
    }

    @Test fun minuteTicksAreBoundedAndAnInitialSelectionIsAlwaysAvailable() {
        assertEquals((0..59).toList(), pickerMinutes(0))
        assertEquals(listOf(0, 30), pickerMinutes(60))
        assertEquals(listOf(0, 17, 34, 51), pickerMinutes(17))
        val ticks = pickerMinutes(10)
        assertEquals(LocalTime.MIDNIGHT, initialPickerTime("", ticks))
        assertEquals(LocalTime.of(7, 20), initialPickerTime("07:25", ticks))
        assertEquals(LocalTime.of(7, 30), initialPickerTime("07:26", ticks))
        assertEquals(LocalTime.of(23, 50), initialPickerTime("23:59", ticks))
    }
}
