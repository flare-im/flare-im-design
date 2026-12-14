package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp

internal val indexLineHeight = FlareSizes.fontSize2xs * FlareSizes.lineHeightNormal

/** Keep a full touch target while drawing the letter in the gutter beyond the row chevron. */
internal class ContactIndexLayout(lineHeight: Dp) {
    val side = maxOf(FlareSizes.touchTargetMin, lineHeight)
    val labelInset = side - pageInset
}

/** Each full-size button represents a contiguous run. Keep both ends of the index visible when possible. */
internal data class ContactIndexSlot(val letters: List<String>, val label: String) {
    fun displayed(active: String?): String = active?.takeIf { it in letters } ?: label

    fun otherActions(displayed: String, strings: FlareAppStrings, jump: (String) -> Unit) =
        letters.filterNot { it == displayed }.map { other ->
            CustomAccessibilityAction(strings.contactsIndexLetter(other)) {
                jump(other)
                true
            }
        }
}

internal fun contactIndexSlots(letters: List<String>, heightPx: Int, sidePx: Int): List<ContactIndexSlot> {
    val count = minOf(letters.size, heightPx / sidePx)
    return List(count) { index ->
        val run = letters.subList(index * letters.size / count, (index + 1) * letters.size / count)
        val label = when (index) {
            0 -> run.first()
            count - 1 -> run.last()
            else -> run[run.lastIndex / 2]
        }
        ContactIndexSlot(run, label)
    }
}

/** Dragging can traverse all letters within one button, including ones omitted from the compact labels. */
internal fun contactIndexDragLetter(slots: List<ContactIndexSlot>, y: Float, sidePx: Int): String {
    val index = (y / sidePx).toInt().coerceIn(slots.indices)
    val run = slots[index].letters
    val offset = (y - index * sidePx) * run.size / sidePx
    return run[offset.toInt().coerceIn(run.indices)]
}

@Composable
internal fun ContactIndexBar(letters: List<String>, layout: ContactIndexLayout, onJump: (String) -> Unit) {
    val latestJump by rememberUpdatedState(onJump)
    BoxWithConstraints {
        val sidePx = with(LocalDensity.current) { layout.side.roundToPx() }
        val slots = remember(letters, constraints.maxHeight, sidePx) {
            contactIndexSlots(letters, constraints.maxHeight, sidePx)
        }
        if (slots.isEmpty()) return@BoxWithConstraints
        var active by remember(slots) { mutableStateOf<String?>(null) }
        val jump = { letter: String ->
            active = letter
            latestJump(letter)
        }
        Column(
            Modifier.pointerInput(slots, sidePx) {
                var previous: String? = null
                detectVerticalDragGestures(onDragStart = { previous = null }) { change, _ ->
                    val letter = contactIndexDragLetter(slots, change.position.y, sidePx)
                    if (letter != previous) {
                        previous = letter
                        jump(letter)
                    }
                }
            },
        ) {
            for (slot in slots) {
                ContactIndexButton(slot, active, layout, jump)
            }
        }
    }
}

@Composable
private fun ContactIndexButton(slot: ContactIndexSlot, active: String?, layout: ContactIndexLayout, jump: (String) -> Unit) {
    val strings = LocalFlareAppStrings.current
    val colors = flareColors()
    val letter = slot.displayed(active)
    val highlight = if (active == letter) Modifier.background(colors.bgSelected) else Modifier
    Box(
        Modifier.size(layout.side).navigationFocusRing()
            .clickable(role = Role.Button) { jump(letter) }
            .semantics {
                contentDescription = strings.contactsIndexLetter(letter)
                customActions = slot.otherActions(letter, strings, jump)
            }
            .padding(start = layout.labelInset).then(highlight),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            letter, color = colors.textSecondary, fontSize = FlareSizes.fontSize2xs,
            lineHeight = indexLineHeight, fontWeight = FontWeight.SemiBold,
            modifier = Modifier.clearAndSetSemantics {},
        )
    }
}
