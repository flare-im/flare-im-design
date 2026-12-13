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
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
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
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm)
            .semantics { contentDescription = sheetLabel },
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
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

@Composable
private fun MessageReactionStrip(reactions: List<String>, selected: Set<String>, onReact: ((String) -> Unit)?) {
    Row(
        Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.SpaceEvenly,
    ) {
        for (emoji in reactions) {
            MessageReactionButton(
                emoji, emoji in selected,
                onClick = onReact?.let { toggle -> { toggle(emoji) } },
                modifier = Modifier.widthIn(min = FlareSizes.touchTargetMin),
            )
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
) {
    val shape = RoundedCornerShape(FlareSizes.radiusXl)
    val outline = if (selected) Modifier.border(FlareSizes.spacing3xs, flareColors().borderSelected, shape) else Modifier
    Box(
        modifier.heightIn(min = FlareSizes.componentMessageReactionHitHeight).clip(shape).then(outline)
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
    val fitting = (available / FlareSizes.componentMessageQuickBlockSize).toInt().coerceAtLeast(1)
    return minOf(count, fitting, if (large) 2 else count)
}

@Composable
private fun MessageQuickActions(actions: List<FlareMessageMenuEntry>, onAction: ((String) -> Unit)?) {
    val labelSize = with(LocalDensity.current) { FlareSizes.fontSizeMd.toDp() }
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val columns = messageQuickColumns(actions.size, labelSize, maxWidth)
        Column {
            for (row in actions.chunked(columns)) {
                Row(Modifier.fillMaxWidth()) {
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
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        Box(
            Modifier.size(FlareSizes.componentMessageQuickBlockSize)
                .background(colors.bgSelected, RoundedCornerShape(FlareSizes.radiusBubble)),
            contentAlignment = Alignment.Center,
        ) {
            FlareIcon(
                entry.icon, size = FlareSizes.componentMessageQuickIconSize,
                tint = if (entry.enabled) colors.primaryText else colors.textDisabled,
            )
        }
        Text(
            entry.label,
            Modifier.padding(horizontal = FlareSizes.spacingXs),
            color = if (entry.enabled) colors.textPrimary else colors.textDisabled,
            fontSize = FlareSizes.fontSizeMd,
            textAlign = TextAlign.Center,
        )
    }
}

@Composable
private fun MessageActionRows(entries: List<FlareMessageMenuEntry>, danger: Boolean, onAction: ((String) -> Unit)?) {
    val colors = flareColors()
    Column {
        for (entry in entries) {
            val foreground = when {
                !entry.enabled -> colors.textDisabled
                danger -> colors.errorText
                else -> colors.textPrimary
            }
            Row(
                Modifier.fillMaxWidth().heightIn(min = FlareSizes.componentMessageListRowMinHeight)
                    .clip(RoundedCornerShape(FlareSizes.radiusLg))
                    .clickable(enabled = entry.enabled && onAction != null, role = Role.Button) { onAction?.invoke(entry.id) }
                    .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                val tint = if (danger || !entry.enabled) foreground else colors.textSecondary
                FlareIcon(name = entry.icon, size = FlareSizes.iconSizeMd, tint = tint)
                Text(entry.label, color = foreground, fontSize = FlareSizes.fontSize2xl, fontWeight = FontWeight.Normal)
            }
        }
    }
}
