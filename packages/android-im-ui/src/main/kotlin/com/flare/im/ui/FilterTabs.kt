package com.flare.im.ui

import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.indication
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp

/**
 * One option in a [FilterTabs] row. [badge] is drawn when it is above 0 or [badgeMore] says there are more than it (the
 * server had more than it counted), and reads 99+ above 99 or with [badgeMore] (`spec/count-badge-vectors.json`).
 */
data class FlareFilterTabOption(val value: String, val label: String, val badge: Int? = null, val badgeMore: Boolean = false)

/** A search scope has a bottom border spanning the measured label, including its 1 dp side insets. */
internal class FilterTabLayout(phone: Boolean, quiet: Boolean, search: Boolean) {
    val underline = quiet || search
    val wideList = !phone && quiet && !search
    val gap = when {
        search -> if (phone) FlareSizes.spacing2md else 23.dp
        quiet -> if (phone) FlareSizes.spacingXl else 21.dp
        else -> FlareSizes.spacing2xs
    }
    val minHeight = when {
        wideList -> FlareSizes.headerHeight - 1.dp
        search && !phone -> FlareSizes.touchTargetMin - 1.dp
        underline -> FlareSizes.touchTargetMin
        else -> FlareSizes.touchTarget
    }
    val top = if (phone && !search) FlareSizes.spacingXs else 0.dp
    val bottom = 1.dp + if (search && phone) 5.dp else 0.dp
    val searchBorder = if (search) 2.dp else 0.dp
}

private fun Modifier.searchScope(active: Boolean, layout: FilterTabLayout, color: Color): Modifier {
    if (layout.searchBorder == 0.dp) return this
    return drawBehind {
        if (active) {
            val stroke = layout.searchBorder.toPx()
            val y = size.height - stroke / 2
            drawLine(color, Offset(0f, y), Offset(size.width, y), stroke)
        }
    }.padding(start = 1.dp, end = 1.dp, bottom = layout.searchBorder)
}

/**
 * A horizontal, scrollable tablist for filtering (conversations, search kinds…).
 * Spec: General/FilterTabs (`FilterTabs`).
 *
 * Each option is a tab that reads its selected state; [label] names the tab list for screen readers (what it filters).
 * [enabled] false keeps the tabs in place, dimmed, and takes no taps — while the list behind them reloads.
 * A pill keeps the size it is drawn at and sits centred in a cell at least [FlareSizes.touchTarget] square that takes
 * the taps; the press shows on the pill. [quiet] draws the Vue kit's `appearance="quiet"`: text with an underline under
 * the selected one, no capsules (a list's own filters, where capsules would shout over the rows).
 */
@Composable
fun FilterTabs(
    options: List<FlareFilterTabOption>,
    selected: String,
    onSelect: (String) -> Unit,
    enabled: Boolean = true,
    label: String? = null,
    quiet: Boolean = false,
    search: Boolean = false,
    trailing: (@Composable () -> Unit)? = null,
) {
    val colors = flareColors()
    val phone = flareCompactOverlays()
    val layout = FilterTabLayout(phone, quiet, search)
    val line = if (layout.underline) Modifier.fillMaxWidth().drawBehind {
        val y = size.height - 0.5.dp.toPx()
        drawLine(colors.borderPrimary, Offset(0f, y), Offset(size.width, y), 1.dp.toPx())
    }.padding(top = layout.top, bottom = layout.bottom) else Modifier
    Row(
        line.flareDimmed(if (enabled) 1f else FlareOpacity.disabled),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            modifier = Modifier.weight(1f, fill = layout.underline)
                .horizontalScroll(rememberScrollState())
                .selectableGroup()
                .then(if (label != null) Modifier.semantics { contentDescription = label } else Modifier)
                .then(if (layout.underline) Modifier.padding(
                    start = if (search && !phone) 20.dp else 18.dp,
                    end = if (search && !phone) 20.dp else 14.dp,
                ) else Modifier.padding(2.dp)),
            horizontalArrangement = Arrangement.spacedBy(layout.gap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            for (option in options) key(option.value) {
                val active = option.value == selected
                val interaction = remember { MutableInteractionSource() }
                Box(
                    Modifier.heightIn(min = layout.minHeight)
                        .then(if (layout.underline) Modifier else Modifier.sizeIn(minWidth = FlareSizes.touchTarget))
                        .selectable(
                            selected = active, interactionSource = interaction, indication = null,
                            enabled = enabled, role = Role.Tab,
                        ) { onSelect(option.value) }
                        .searchScope(active, layout, colors.primary),
                    contentAlignment = Alignment.Center,
                ) {
                    FilterLabel(option, active, layout.underline, layout.wideList, interaction)
                    if (active && quiet && !search) {
                        Box(
                            Modifier.align(Alignment.BottomCenter)
                                .size(if (layout.wideList) 24.dp else 22.dp, 3.dp)
                                .background(colors.primary, RoundedCornerShape(2.dp)),
                        )
                    }
                }
            }
        }
        if (trailing != null) Box(Modifier.padding(end = FlareSizes.spacingMd)) { trailing() }
    }
}

@Composable
private fun FilterLabel(
    option: FlareFilterTabOption,
    active: Boolean,
    underline: Boolean,
    wide: Boolean,
    interaction: MutableInteractionSource,
) {
    val colors = flareColors()
    val pill = RoundedCornerShape(FlareSizes.radiusFull)
    val container = if (underline) Modifier else Modifier.clip(pill)
        .background(if (active) colors.primary.copy(alpha = 0.12f) else colors.bgSecondary)
        .border(1.dp, if (active) colors.primary.copy(alpha = 0.26f) else Color.Transparent, pill)
        .padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacing2xs)
    Row(container.indication(interaction, LocalIndication.current), verticalAlignment = Alignment.CenterVertically) {
        Text(
            option.label,
            color = if (active) colors.primaryText else colors.textSecondary,
            fontSize = when { wide -> FlareSizes.fontSizeXl; underline -> FlareSizes.fontSizeLg; else -> FlareSizes.fontSizeMd },
            fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium,
        )
        if (flareCountBadgeDrawn(option.badge, option.badgeMore)) {
            Spacer(Modifier.width(FlareSizes.spacingXs))
            val count = flareCountBadgeText(option.badge, option.badgeMore)
            if (underline) Text(
                count, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium,
                style = LocalTextStyle.current.copy(fontFeatureSettings = "tnum"),
            ) else Box(
                Modifier.defaultMinSize(minWidth = 16.dp).height(16.dp).clip(pill)
                    .background(colors.primary).padding(horizontal = 5.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(count, color = Color.White, fontSize = FlareSizes.fontSizeXs, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}
