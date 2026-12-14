package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

/**
 * Present inside [BottomSheet] with [FlareSheetPresentation.Message]. The handle stays fixed while this
 * content scrolls. Both input surfaces lay out the standard and host entries with [flareLayoutMessageMenu].
 * [selectedReactions] contains the viewer's current emoji. Choosing one again requests its removal.
 */
@Composable
fun MessageActionSheet(
    availability: FlareMessageActionAvailability = FlareMessageActionAvailability(),
    content: FlareMessageContent? = null,
    hiddenActions: Set<String> = emptySet(),
    actions: List<FlareMessageMenuEntry> = emptyList(),
    reactions: List<String>? = null,
    label: String? = null,
    emptyText: String? = null,
    onAction: ((String) -> Unit)? = null,
    onReact: ((String) -> Unit)? = null,
    mediaSaved: Boolean = false,
    selectedReactions: Set<String> = emptySet(),
) {
    val strings = flareStrings()
    val sheetLabel = label ?: strings.messageActionSheetLabel
    val standard = messageMenuActions(availability, strings, hiddenActions, content, mediaSaved, compact = flareCompactOverlays())
    val sections = messageMenuSections(standard + actions)
    val strip = if (availability.canReact) reactions ?: flareQuickReactions else emptyList()
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState())
            .padding(start = FlareSizes.spacing2md, end = FlareSizes.spacing2md, bottom = FlareSizes.spacing2sm)
            .semantics { contentDescription = sheetLabel },
    ) {
        if (strip.isNotEmpty()) MessageReactionStrip(strip, selectedReactions, onReact)
        if (sections.isEmpty && strip.isEmpty()) {
            Text(
                emptyText ?: strings.messageActionSheetEmpty,
                Modifier.fillMaxWidth().padding(FlareSizes.spacingLg),
                color = flareColors().textSecondary,
                textAlign = TextAlign.Center,
            )
        }
        if (sections.quick.isNotEmpty()) MessageQuickActions(sections.quick, onAction)
        if (sections.list.isNotEmpty()) {
            if (sections.quick.isNotEmpty() || strip.isNotEmpty()) FlareHairline()
            MessageActionRows(sections.list, danger = false, onAction)
        }
        if (sections.danger.isNotEmpty()) {
            if (sections.list.isNotEmpty() || sections.quick.isNotEmpty() || strip.isNotEmpty()) FlareHairline()
            MessageActionRows(sections.danger, danger = true, onAction)
        }
    }
}

internal val messageReactionGap = FlareSizes.spacing3xs

internal fun messageReactionCellWidth(available: Dp, count: Int): Dp =
    ((available - messageReactionGap * (count - 1)) / count).coerceIn(FlareSizes.touchTargetMin, 58.dp)

@Composable
private fun MessageReactionStrip(reactions: List<String>, selected: Set<String>, onReact: ((String) -> Unit)?) {
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val cell = messageReactionCellWidth(maxWidth, reactions.size)
        val stripWidth = cell * reactions.size + messageReactionGap * (reactions.size - 1)
        val scroll = if (stripWidth > maxWidth) Modifier.horizontalScroll(rememberScrollState()) else Modifier
        Row(
            Modifier.fillMaxWidth().padding(bottom = 7.dp).then(scroll),
            horizontalArrangement = Arrangement.SpaceAround,
        ) {
            for ((index, emoji) in reactions.withIndex()) {
                val gap = if (index == reactions.lastIndex) 0.dp else messageReactionGap
                MessageReactionButton(
                    emoji, emoji in selected,
                    onClick = onReact?.let { toggle -> { toggle(emoji) } },
                    modifier = Modifier.padding(end = gap).width(cell),
                    minHeight = FlareSizes.touchTargetMin,
                )
            }
        }
    }
}

/** The pointer picker supplies a narrower cell. The sheet gives each emoji at least a touch target. */
@Composable
internal fun MessageReactionButton(
    emoji: String,
    selected: Boolean,
    onClick: (() -> Unit)?,
    modifier: Modifier = Modifier,
    minHeight: Dp = FlareSizes.componentMessageReactionHitHeight,
) {
    val shape = RoundedCornerShape(FlareSizes.radiusXl)
    val colors = flareColors()
    val outline = if (selected) Modifier.background(colors.bgSelected)
        .border(FlareSizes.spacing3xs, colors.primary, shape) else Modifier
    Box(
        modifier.heightIn(min = minHeight).clip(shape).then(outline)
            .clickable(enabled = onClick != null, role = Role.Button) { onClick?.invoke() }
            .semantics {
                contentDescription = emoji
                this.selected = selected
            },
        contentAlignment = Alignment.Center,
    ) {
        val glyphSize = with(LocalDensity.current) { FlareSizes.componentMessageReactionSize.toSp() }
        Text(emoji, Modifier.clearAndSetSemantics {}, fontSize = glyphSize, lineHeight = glyphSize)
    }
}

/** Use two columns once quick labels reach the regular list text size. Preserve each block at narrow widths. */
internal fun messageQuickColumns(count: Int, labelSize: Dp, available: Dp): Int {
    val large = labelSize >= FlareSizes.fontSize2xl.value.dp
    val gap = FlareSizes.spacing2xs
    val fitting = ((available + gap) / (FlareSizes.componentMessageQuickBlockSize + gap)).toInt().coerceAtLeast(1)
    return minOf(count, fitting, if (large) 2 else count)
}

@Composable
private fun MessageQuickActions(actions: List<FlareMessageMenuEntry>, onAction: ((String) -> Unit)?) {
    val labelSize = with(LocalDensity.current) { FlareSizes.fontSizeMd.toDp() }
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val columns = messageQuickColumns(actions.size, labelSize, maxWidth)
        Column(Modifier.padding(top = 5.dp, bottom = 13.dp)) {
            for (row in actions.chunked(columns)) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
                    for (entry in row) MessageQuickAction(entry, onAction, Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun MessageQuickAction(entry: FlareMessageMenuEntry, onAction: ((String) -> Unit)?, modifier: Modifier) {
    val colors = flareColors()
    Column(
        modifier.clip(RoundedCornerShape(FlareSizes.radiusLg))
            .clickable(enabled = entry.enabled && onAction != null, role = Role.Button) { onAction?.invoke(entry.id) }
            .padding(vertical = FlareSizes.spacingXs),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs),
    ) {
        Box(
            Modifier.size(FlareSizes.componentMessageQuickBlockSize)
                .background(colors.bgSelected, RoundedCornerShape(15.dp)),
            contentAlignment = Alignment.Center,
        ) {
            FlareIcon(
                entry.icon, size = FlareSizes.iconSizeLg,
                tint = if (entry.enabled) colors.primaryText else colors.textDisabled,
            )
        }
        Text(
            entry.label,
            Modifier.padding(horizontal = FlareSizes.spacingXs),
            color = if (entry.enabled) colors.textPrimary else colors.textDisabled,
            fontSize = FlareSizes.fontSizeMd, lineHeight = FlareSizes.fontSizeMd * 1.3f, fontWeight = FontWeight.Medium,
            textAlign = TextAlign.Center,
        )
    }
}

internal val messageActionLabelInset = FlareSizes.spacingMd + FlareSizes.iconSizeLg + FlareSizes.spacing2md

/** Keep the hairline inside the row so it doesn't add a pixel to the row pitch. */
private fun Modifier.messageActionDivider(colors: FlareColors) = drawBehind {
    val start = messageActionLabelInset.toPx()
    val end = FlareSizes.spacingSm.toPx()
    val border = colors.borderPrimary
    drawRect(
        color = border.copy(alpha = border.alpha * 0.64f),
        topLeft = Offset(if (layoutDirection == LayoutDirection.Ltr) start else end, 0f),
        size = Size((size.width - start - end).coerceAtLeast(0f), 1.dp.toPx()),
    )
}

@Composable
private fun MessageActionRows(entries: List<FlareMessageMenuEntry>, danger: Boolean, onAction: ((String) -> Unit)?) {
    val colors = flareColors()
    Column(Modifier.padding(vertical = FlareSizes.spacingXs)) {
        for ((index, entry) in entries.withIndex()) {
            val foreground = when {
                !entry.enabled -> colors.textDisabled
                danger -> colors.errorText
                else -> colors.textPrimary
            }
            Row(
                Modifier.fillMaxWidth().heightIn(min = FlareSizes.componentMessageListRowMinHeight)
                    .clip(RoundedCornerShape(11.dp))
                    .then(if (index == 0) Modifier else Modifier.messageActionDivider(colors))
                    .clickable(enabled = entry.enabled && onAction != null, role = Role.Button) { onAction?.invoke(entry.id) }
                    .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacing2sm),
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2md),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                val tint = if (danger || !entry.enabled) foreground else colors.textSecondary
                Box(Modifier.size(FlareSizes.iconSizeLg), contentAlignment = Alignment.Center) {
                    FlareIcon(name = entry.icon, size = FlareSizes.iconSizeMd, tint = tint)
                }
                Text(entry.label, color = foreground, fontSize = FlareSizes.fontSize2xl,
                    lineHeight = FlareSizes.fontSize2xl * 1.35f, fontWeight = FontWeight.Medium)
            }
        }
    }
}
