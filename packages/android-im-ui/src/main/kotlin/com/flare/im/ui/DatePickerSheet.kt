package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.TextStyle

private val weekdays = DayOfWeek.entries.sortedBy { it.value % DayOfWeek.SUNDAY.value }

/** Complete Sunday-first weeks, with padding cells that cannot be selected. */
internal fun pickerWeeks(month: YearMonth): List<List<LocalDate?>> {
    val lead = weekdays.indexOf(month.atDay(1).dayOfWeek)
    val cells = List(lead) { null } + (1..month.lengthOfMonth()).map(month::atDay)
    return cells.chunked(weekdays.size).map { it + List(weekdays.size - it.size) { null } }
}

internal fun pickerDateEnabled(day: String, min: String?, max: String?): Boolean =
    (min.isNullOrEmpty() || day >= min) && (max.isNullOrEmpty() || day <= max)

@Composable
internal fun DatePickerSheet(
    value: String,
    title: String?,
    min: String?,
    max: String?,
    cancelLabel: String,
    todayLabel: String,
    onDismiss: () -> Unit,
    onPick: (String) -> Unit,
) {
    val today = remember { LocalDate.now() }
    var month by remember(value) {
        mutableStateOf(YearMonth.from(runCatching { LocalDate.parse(value) }.getOrDefault(today)))
    }
    val weeks = remember(month) { pickerWeeks(month) }
    val scroll = remember(month) { ScrollState(0) }
    BottomSheet(onClose = onDismiss, title = title, presentation = FlareSheetPresentation.Sheet) {
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(scroll)
                .padding(horizontal = FlareSizes.spacingLg).selectableGroup(),
        ) {
            CalendarHeader(month) { month = it }
            weeks.forEach { week ->
                Row(Modifier.fillMaxWidth()) {
                    week.forEach { date ->
                        val cell = Modifier.weight(1f).aspectRatio(1f)
                        if (date == null) {
                            Box(cell)
                        } else {
                            val day = date.toString()
                            CalendarDay(cell, date, day == value, date == today, pickerDateEnabled(day, min, max)) {
                                onPick(day)
                            }
                        }
                    }
                }
            }
        }
        PickerActions(cancelLabel, todayLabel, onDismiss, enabled = pickerDateEnabled(today.toString(), min, max)) {
            onPick(today.toString())
        }
    }
}

@Composable
private fun CalendarHeader(month: YearMonth, onMonth: (YearMonth) -> Unit) {
    val colors = flareColors()
    val strings = flareStrings()
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        IconButton("chevron-left", strings.previousMonth) { onMonth(month.minusMonths(1)) }
        Text(
            strings.yearMonth(month.year, month.monthValue), color = colors.textPrimary,
            fontWeight = FontWeight.SemiBold, fontSize = FlareSizes.fontSizeXl, textAlign = TextAlign.Center,
            modifier = Modifier.weight(1f),
        )
        IconButton("chevron-right", strings.nextMonth) { onMonth(month.plusMonths(1)) }
    }
    val locale = flareLocale()
    val names = remember(locale) { weekdays.map { it.getDisplayName(TextStyle.NARROW, locale) } }
    Row(Modifier.fillMaxWidth().padding(vertical = FlareSizes.spacingXs)) {
        names.forEach {
            Text(
                it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm,
                textAlign = TextAlign.Center, modifier = Modifier.weight(1f),
            )
        }
    }
}

@Composable
private fun CalendarDay(
    modifier: Modifier,
    date: LocalDate,
    selected: Boolean,
    today: Boolean,
    enabled: Boolean,
    onClick: () -> Unit,
) {
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusMd)
    val highlight = when {
        selected -> Modifier.background(Brush.linearGradient(listOf(colors.primary, colors.primaryActive)))
        today -> Modifier.border(1.dp, colors.primary, shape)
        else -> Modifier
    }
    Box(
        modifier.padding(FlareSizes.spacing3xs).clip(shape).then(highlight)
            .flareDimmed(if (enabled) 1f else FlareOpacity.disabled)
            .semantics { contentDescription = date.toString() }
            .selectable(selected, enabled = enabled, role = Role.RadioButton, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            date.dayOfMonth.toString(),
            color = when {
                selected -> androidx.compose.material3.MaterialTheme.colorScheme.onPrimary
                today -> colors.primaryText
                else -> colors.textPrimary
            },
            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
            fontSize = FlareSizes.fontSizeLg,
        )
    }
}
