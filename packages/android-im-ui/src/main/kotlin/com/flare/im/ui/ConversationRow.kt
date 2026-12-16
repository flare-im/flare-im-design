package com.flare.im.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.hoverable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.isSecondaryPressed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.round
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

internal fun conversationTitleWeight(phone: Boolean, active: Boolean) =
    if (!phone && active) FontWeight.Bold else FontWeight.SemiBold

internal val ConversationRowData.statusIcon: String?
    get() = when {
        muted -> "mute"
        pinned -> "pin"
        else -> null
    }

internal fun ConversationRowData.previewPrefix(strings: FlareStrings) = when (previewKind) {
    "failed" -> "[${strings.messageFailed}] "
    "draft" -> strings.conversationRowDraft.trimEnd() + " "
    "mention" -> strings.conversationRowMention
    else -> ""
}

/** A pointer can reach the same menu as long press without changing the current conversation. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ConversationRow(
    item: ConversationRowData,
    active: Boolean = false,
    onSelect: (() -> Unit)? = null,
    onContextMenu: ((IntOffset) -> Unit)? = null,
    onLongPress: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val phone = flareCompactOverlays()
    val density = LocalDensity.current
    val largeText = density.fontScale >= 2f
    val hover = remember { MutableInteractionSource() }
    val hovered by hover.collectIsHoveredAsState()
    var focused by remember { mutableStateOf(false) }
    val prefix = item.previewPrefix(strings)
    val preview = when (item.previewKind) {
        "draft" -> item.draftPreview.orEmpty().trim()
        "typing" -> strings.typing
        else -> item.preview
    }
    val label = listOfNotNull(
        item.title, if (item.hasUnread) strings.unreadTab(item.unreadCount) else null,
        if (item.mentioned && item.previewKind != "mention") strings.conversationRowMention.trimEnd() else null,
        if (item.pinned) strings.conversationActionSheetPin else null,
        if (item.muted) strings.conversationActionSheetMute else null, prefix + preview, item.timestampLabel,
    ).filter { it.isNotBlank() }.joinToString(", ")
    val fill = when {
        active -> colors.bgSelected
        hovered -> colors.bgHover
        item.pinned -> colors.bgSecondary
        else -> colors.bgPrimary
    }
    var bounds by remember { mutableStateOf<LayoutCoordinates?>(null) }
    val contextMenu = if (onContextMenu == null) Modifier else Modifier
        .onGloballyPositioned { bounds = it }
        .pointerInput(onContextMenu) {
            awaitPointerEventScope {
                while (true) {
                    val event = awaitPointerEvent(PointerEventPass.Initial)
                    if (event.type == PointerEventType.Press && event.buttons.isSecondaryPressed) {
                        val row = bounds?.takeIf { it.isAttached } ?: continue
                        event.changes.forEach { it.consume() }
                        onContextMenu(row.localToWindow(event.changes.first().position).round())
                    }
                }
            }
        }
    Box(Modifier.fillMaxWidth().background(fill).hoverable(hover, enabled = !phone).then(contextMenu)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(if (phone) 13.dp else 11.dp),
            modifier = Modifier.fillMaxWidth()
                .then(if (focused) Modifier.border(FlareSizes.componentFocusRingWidth, colors.borderSelected) else Modifier)
                .onFocusChanged { focused = it.isFocused }
                .semantics(mergeDescendants = true) { contentDescription = label; selected = active }
                .then(if (onSelect != null || onLongPress != null) Modifier.combinedClickable(
                    role = Role.Button, onClick = { onSelect?.invoke() }, onLongClick = onLongPress,
                ) else Modifier)
                .heightIn(min = if (phone) FlareSizes.conversationRowMobileHeight else FlareSizes.conversationRowDesktopHeight)
                .padding(
                    horizontal = if (phone) FlareSizes.componentConversationRowMobilePaddingX else FlareSizes.spacing2md,
                    vertical = if (phone) FlareSizes.componentConversationRowMobilePaddingY else FlareSizes.spacing2sm,
                ),
        ) {
            Box(Modifier.clearAndSetSemantics {}) {
                Avatar(
                    userId = item.id, displayName = item.title, avatarUrl = item.avatarUrl, presence = item.presence,
                    size = if (phone) FlareSizes.componentConversationAvatarMobileSize else FlareSizes.avatarSize,
                    group = item.kind == FlareConversationKind.Group,
                    localPath = item.avatarLocalPath,
                )
            }
            Column(Modifier.weight(1f).clearAndSetSemantics {}, verticalArrangement = Arrangement.spacedBy(3.dp)) {
                ConversationTitle(item, phone, active, largeText)
                ConversationPreview(item, phone, prefix, preview, largeText)
                if (largeText) {
                    if (item.timestampLabel.isNotEmpty()) ConversationTime(item.timestampLabel, largeText = true)
                    if (item.hasUnread) CountCapsule(item.unreadLabel, item.muted)
                }
            }
        }
        if (!phone && active) {
            Box(Modifier.align(Alignment.CenterStart).size(3.dp, 28.dp)
                .background(colors.primary, RoundedCornerShape(topEnd = 3.dp, bottomEnd = 3.dp)))
        }
        if (!phone && hovered && onLongPress != null) {
            val shape = RoundedCornerShape(FlareSizes.radiusMd)
            val key = pageIconSize(phone = false)
            FlareIconControl(
                strings.more, {
                    val row = bounds
                    if (row != null && row.isAttached && onContextMenu != null) {
                        val point = with(density) { androidx.compose.ui.geometry.Offset(16.dp.toPx(), 40.dp.toPx()) }
                        onContextMenu(row.localToWindow(point).round())
                    } else onLongPress()
                }, Modifier.align(Alignment.TopEnd)
                    .padding(top = FlareSizes.spacing3xs, end = FlareSizes.spacing2xs)
                    .size(key).background(colors.bgPrimary, shape),
                shape = shape, minSize = key.height,
            ) { FlareIcon("more", tint = colors.textPrimary) }
        }
    }
}

@Composable
private fun ConversationTitle(item: ConversationRowData, phone: Boolean, active: Boolean, largeText: Boolean) {
    val role = if (phone) FlareTextRoles.ListRowMobile else FlareTextRoles.ListRow
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(
                item.title, Modifier.weight(1f, fill = false), maxLines = if (largeText) 2 else 1,
                overflow = TextOverflow.Ellipsis, color = flareColors().textPrimary,
                fontSize = role.fontSize, lineHeight = role.fontSize * role.lineHeight,
                letterSpacing = 0.sp, fontWeight = conversationTitleWeight(phone, active),
            )
            item.statusIcon?.let { FlareIcon(it, size = 13.dp) }
        }
        if (!largeText && item.timestampLabel.isNotEmpty()) ConversationTime(item.timestampLabel)
    }
}

@Composable
private fun ConversationTime(label: String, largeText: Boolean = false) {
    Text(
        label, if (largeText) Modifier else Modifier.padding(start = FlareSizes.spacingSm)
            .widthIn(max = FlareSizes.componentConversationRowMetaWidth),
        maxLines = if (largeText) 2 else 1, overflow = TextOverflow.Ellipsis,
        color = flareColors().textSecondary, fontSize = FlareSizes.fontSizeSm,
        style = androidx.compose.material3.LocalTextStyle.current.copy(fontFeatureSettings = "tnum"),
        lineHeight = FlareSizes.fontSizeSm * 1.48f,
    )
}

@Composable
private fun ConversationPreview(item: ConversationRowData, phone: Boolean, prefix: String, preview: String, largeText: Boolean) {
    val colors = flareColors()
    val font = if (phone) FlareSizes.fontSizeLg else FlareSizes.fontSizeMd
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        Text(
            buildAnnotatedString {
                withStyle(SpanStyle(color = colors.errorText)) { append(prefix) }
                append(preview)
            },
            Modifier.weight(1f), maxLines = if (largeText) 2 else 1, overflow = TextOverflow.Ellipsis,
            fontSize = font, lineHeight = font * 1.48f, color = colors.textSecondary,
        )
        if (!largeText && item.hasUnread) CountCapsule(item.unreadLabel, item.muted)
    }
}
