package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import java.time.LocalTime
import java.time.temporal.ChronoUnit
import kotlin.math.abs

private const val VISIBLE_TIME_ROWS = 5
private val hours = (LocalTime.MIN.hour..LocalTime.MAX.hour).toList()
private val minutesPerHour = ChronoUnit.HOURS.duration.toMinutes().toInt()

internal fun pickerMinutes(step: Int): List<Int> =
    (0 until minutesPerHour step step.coerceIn(1, minutesPerHour / 2)).toList()

/** A value between two ticks highlights the nearest available one, preferring the earlier on a tie. */
internal fun initialPickerTime(value: String, minutes: List<Int>): LocalTime {
    val initial = parseMinuteOfDay(value)
    return LocalTime.of(initial / minutesPerHour, minutes.minBy { abs(it - initial % minutesPerHour) })
}

/** Shared by the form field and the start/end rows in notification settings. */
@Composable
internal fun TimePickerSheet(
    value: String,
    title: String?,
    minuteStep: Int,
    cancelLabel: String,
    confirmLabel: String,
    onDismiss: () -> Unit,
    onConfirm: (String) -> Unit,
) {
    val minutes = remember(minuteStep) { pickerMinutes(minuteStep) }
    val initial = remember(value, minutes) { initialPickerTime(value, minutes) }
    var hour by remember(initial) { mutableIntStateOf(initial.hour) }
    var minute by remember(initial) { mutableIntStateOf(initial.minute) }
    BottomSheet(onClose = onDismiss, title = title, presentation = FlareSheetPresentation.Sheet) {
        Row(
            Modifier.fillMaxWidth().weight(1f, fill = false).height(FlareSizes.touchTarget * VISIBLE_TIME_ROWS),
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            TimeColumn(hours, hour) { hour = it }
            Text(
                ":", color = flareColors().textTertiary, fontWeight = FontWeight.SemiBold,
                fontSize = FlareSizes.fontSize3xl, modifier = Modifier.padding(horizontal = FlareSizes.spacing2xs),
            )
            TimeColumn(minutes, minute) { minute = it }
        }
        PickerActions(cancelLabel, confirmLabel, onDismiss) {
            onConfirm(formatMinuteOfDay(hour * minutesPerHour + minute))
        }
    }
}

@Composable
private fun TimeColumn(values: List<Int>, selected: Int, onPick: (Int) -> Unit) {
    val colors = flareColors()
    val state = rememberLazyListState(
        initialFirstVisibleItemIndex = (values.indexOf(selected) - VISIBLE_TIME_ROWS / 2).coerceAtLeast(0),
    )
    LazyColumn(
        state = state,
        modifier = Modifier.widthIn(max = FlareSizes.touchTarget * 2).selectableGroup(),
    ) {
        items(values) { value ->
            val active = value == selected
            Box(
                Modifier.fillMaxWidth().padding(vertical = FlareSizes.spacing3xs)
                    .heightIn(min = FlareSizes.touchTargetMin)
                    .clip(RoundedCornerShape(FlareSizes.radiusMd))
                    .background(if (active) colors.bgSelected else Color.Transparent)
                    .selectable(active, role = Role.RadioButton) { onPick(value) },
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    value.toString().padStart(2, '0'),
                    color = if (active) colors.primaryText else colors.textSecondary,
                    fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
                    fontSize = FlareSizes.fontSize2xl,
                )
            }
        }
    }
}
