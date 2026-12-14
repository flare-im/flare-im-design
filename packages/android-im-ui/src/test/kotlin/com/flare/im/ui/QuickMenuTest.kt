package com.flare.im.ui

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class QuickMenuTest {
    private val items = listOf(
        FlareActionItem("a", "First", group = "first"),
        FlareActionItem("b", "Second", group = "first"),
        FlareActionItem("c", "Third", group = "first"),
        FlareActionItem("d", "Fourth", group = "second"),
    )

    @Test fun dividerBelongsToTheVisibleFinalGroup() {
        assertEquals(listOf(false, false, false, true), actionMenuRows(items).map { it.separatorBefore })
        assertTrue(actionMenuRows(items.dropLast(1)).none { it.separatorBefore })
        assertTrue(actionMenuRows(items + items.last().copy(visible = false)).size == 4)
        assertTrue(actionMenuRows(items.dropLast(1) + items.last().copy(visible = false)).none { it.separatorBefore })
    }

    @Test fun phoneAndTouchRailKeepFullTargetsAndFineRailCanBeDenser() {
        for (pointer in FlarePointerKind.entries) {
            assertEquals(48.dp, ActionMenuLayout.Launcher.minHeight(pointer))
            assertEquals(if (pointer == FlarePointerKind.Fine) 42.dp else 48.dp, ActionMenuLayout.LauncherRail.minHeight(pointer))
            assertEquals(42.dp, ActionMenuLayout.Rail.minHeight(pointer))
            assertFalse(ActionMenuLayout.Rail.launcher)
        }
        assertEquals(20.dp, ActionMenuLayout.Launcher.glyph)
        assertEquals(6.dp, ActionMenuLayout.Launcher.inset)
        assertEquals(12.dp, ActionMenuLayout.Launcher.gap)
        for (icon in listOf("comment", "person-add", "people", "scan")) {
            assertTrue(quickMenuIcon(icon).name.startsWith("FlareMenu"))
        }
        assertEquals(flareActionIcon("copy"), quickMenuIcon("copy"))
    }

    @Test fun phoneStartsAfterTenDownAndRailAlsoTracksTowardContent() {
        fun starts(x: Float, y: Float, rail: Boolean = false, rtl: Boolean = false) =
            startsQuickMenuSlide(Offset(x, y), 10f, rail, rtl)
        assertFalse(starts(16f, 9.9f))
        assertFalse(starts(0f, -30f))
        assertTrue(starts(0f, 10f))
        assertTrue(starts(10f, 1f, rail = true))
        assertFalse(starts(-10f, 1f, rail = true))
        assertTrue(starts(-10f, 1f, rail = true, rtl = true))
    }

    private fun placed() = QuickMenuSlide().apply {
        origin = IntOffset(100, 80)
        place("a", Rect(6f, 6f, 162f, 54f))
        place("b", Rect(6f, 54f, 162f, 127f)) // translated label wraps
        place("c", Rect(6f, 127f, 162f, 175f))
        place("d", Rect(6f, 182f, 162f, 208f)) // clipped by the scroll viewport
    }

    @Test fun slideHitTestsTheReleasePointAndRejectsGapsAndStaleActions() {
        val slide = placed()
        slide.move(Offset(120f, 99f), up = false)
        assertEquals("a", slide.target(items)?.id)
        assertFalse(slide.ready(items))
        for (miss in listOf(Offset(102f, 180f), Offset(120f, 258f), Offset(120f, 295f))) {
            slide.move(miss, up = false)
            assertNull(slide.target(items))
        }
        slide.move(Offset(120f, 199f), up = false)
        assertEquals("b", slide.target(items)?.id)
        slide.move(Offset(120f, 268f), up = true)
        assertTrue(slide.ready(items))
        assertEquals("d", slide.target(items)?.id)
        assertNull(slide.target(items.dropLast(1)))
        assertNull(slide.target(items.map { it.copy(enabled = false) }))
        assertNull(slide.target(items.map { it.copy(visible = false) }))
    }

    @Test fun releaseOutsideAndSystemCancelDoNotSelect() {
        val slide = placed()
        slide.move(Offset(150f, 99f), up = false)
        slide.move(Offset(400f, 99f), up = true)
        assertTrue(slide.ready(items))
        assertNull(slide.target(items))
        val cancelled = placed()
        cancelled.move(Offset(150f, 99f), up = false)
        cancelled.clear()
        assertFalse(cancelled.tracking)
        assertFalse(cancelled.ready(items))
        assertNull(cancelled.target(items))
    }

    @Test fun fastReleaseWaitsForBothThePopupAndTheRow() {
        val slide = QuickMenuSlide()
        val single = items.take(1)
        slide.move(Offset(140f, 110f), up = true)
        assertFalse(slide.ready(single))
        slide.place("a", Rect(6f, 6f, 162f, 54f))
        assertFalse(slide.ready(single))
        slide.origin = IntOffset(100, 80)
        assertTrue(slide.ready(single))
        assertEquals("a", slide.target(single)?.id)
        slide.clear()
        assertFalse(slide.ready(single))
    }

    @Test fun safeAreaConstrainsTheCardWithoutDisplacingTheFourUnitGap() {
        val safe = IntRect(8, 28, 352, 200)
        val position = QuickMenuPosition(safe, false, IntOffset(0, 4), 12, QuickMenuSlide())
        fun at(anchor: IntRect, direction: LayoutDirection): IntOffset {
            assertEquals(120, position.maxHeight(anchor))
            val shadow = position.calculatePosition(anchor, IntSize(360, 220), direction, IntSize(192, 144))
            return shadow + IntOffset(12, 12)
        }
        assertEquals(IntOffset(176, 80), at(IntRect(296, 28, 344, 76), LayoutDirection.Ltr))
        assertEquals(IntOffset(16, 80), at(IntRect(16, 28, 64, 76), LayoutDirection.Rtl))
        assertEquals(IntOffset(184, 80), at(IntRect(312, 28, 360, 76), LayoutDirection.Ltr))
        assertEquals(IntOffset(8, 80), at(IntRect(0, 28, 48, 76), LayoutDirection.Rtl))
    }

    @Test fun railMirrorsAndMovesUpInShortWindows() {
        val gap = IntOffset(20, 4)
        val position = QuickMenuPosition(IntRect(8, 8, 1432, 220), true, gap, 0, QuickMenuSlide())
        fun at(left: Int, direction: LayoutDirection) = position.calculatePosition(
            IntRect(left, 73, left + 48, 121), IntSize(1440, 228), direction, IntSize(206, 190),
        )
        assertEquals(IntOffset(80, 30), at(12, LayoutDirection.Ltr))
        assertEquals(IntOffset(1154, 30), at(1380, LayoutDirection.Rtl))
        assertEquals(IntOffset(80, 77), position.calculatePosition(
            IntRect(12, 73, 60, 121), IntSize(1440, 228), LayoutDirection.Ltr, IntSize(206, 130),
        ))
    }

    @Test fun keyboardCyclesOnlyAmongAvailableActions() {
        val rows = actionMenuRows(items.map { it.copy(enabled = it.id != "b", visible = it.id != "d") })
        val enabled = rows.indices.filter { rows[it].item.enabled }
        assertEquals(2, verticalFocusTarget(Key.DirectionDown, enabled, 0))
        assertEquals(0, verticalFocusTarget(Key.DirectionDown, enabled, 2))
        assertEquals(2, verticalFocusTarget(Key.DirectionUp, enabled, 0))
        assertEquals(0, verticalFocusTarget(Key.MoveHome, enabled, 2))
        assertEquals(2, verticalFocusTarget(Key.MoveEnd, enabled, 0))
    }
}
