package com.flare.im.ui

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.toOffset
import kotlin.math.abs

/** The captured pointer lives in the host window. Each clipped row lives in the popup's root. */
internal class QuickMenuSlide {
    private val rows = mutableStateMapOf<String, Rect>()
    var origin by mutableStateOf<IntOffset?>(null)
    private var pointer by mutableStateOf<Offset?>(null)
    private var released by mutableStateOf(false)
    val tracking get() = pointer != null

    fun place(id: String, bounds: Rect) { rows[id] = bounds }

    fun move(point: Offset, up: Boolean) {
        if (released) return
        pointer = point
        released = up
    }

    fun target(items: List<FlareActionItem>): FlareActionItem? {
        val point = pointer ?: return null
        val local = point - (origin ?: return null).toOffset()
        return items.firstOrNull { it.visible && it.enabled && rows[it.id]?.contains(local) == true }
    }

    // A quick swipe can finish before the first frame. Wait for the real, possibly wrapped rows.
    fun ready(items: List<FlareActionItem>) =
        released && origin != null && items.all { !it.visible || it.id in rows }

    fun clear() {
        pointer = null
        released = false
        rows.clear()
        origin = null
    }
}

internal fun startsQuickMenuSlide(delta: Offset, threshold: Float, rail: Boolean, rtl: Boolean): Boolean =
    delta.y >= threshold || (rail && (if (rtl) -delta.x else delta.x) >= threshold)

/**
 * Observe before the icon's clickable. It keeps taps and accessibility activation, but once
 * tracking starts, consuming the move cancels its click. Never hand a gesture to a second finger.
 */
internal fun Modifier.quickMenuSlide(
    slide: QuickMenuSlide,
    rail: Boolean,
    rtl: Boolean,
    anchor: () -> Offset,
    onExpandedChange: (Boolean) -> Unit,
): Modifier = pointerInput(slide, rail, rtl) {
    val threshold = FlareSizes.spacing2sm.toPx()
    val sideways = FlareSizes.spacingMd.toPx()
    awaitEachGesture {
        val down = awaitFirstDown(pass = PointerEventPass.Initial)
        var captured = false
        var delivered = false
        try {
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                val change = event.changes.singleOrNull()
                if (change == null || change.id != down.id || change.isConsumed) {
                    event.changes.forEach { it.consume() }
                    break
                }
                val delta = change.position - down.position
                if (captured && !slide.tracking) {
                    // Dismissed by back or Escape while the pointer was down.
                    change.consume()
                    break
                }
                if (!captured && startsQuickMenuSlide(delta, threshold, rail, rtl)) {
                    captured = true
                    onExpandedChange(true)
                }
                if (captured) {
                    change.consume()
                    slide.move(anchor() + change.position, up = !change.pressed)
                    delivered = !change.pressed
                } else if (abs(delta.x) > sideways) {
                    change.consume()
                }
                if (!change.pressed) break
            }
        } finally {
            if (captured && !delivered && slide.tracking) {
                slide.clear()
                onExpandedChange(false)
            }
        }
    }
}
