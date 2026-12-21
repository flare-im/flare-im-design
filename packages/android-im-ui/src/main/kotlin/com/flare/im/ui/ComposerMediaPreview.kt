package com.flare.im.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.toggleableState
import androidx.compose.ui.state.ToggleableState
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage

internal fun FlareMediaKind.captionPlaceholder(strings: FlareStrings): String? = when (this) {
    FlareMediaKind.Image -> strings.composerImageCaption
    FlareMediaKind.Video -> strings.composerVideoCaption
    FlareMediaKind.File, FlareMediaKind.Audio -> null
}

/** The 「原图」 row of an image selection: off sends the core's compressed copy; null when the host takes no choice. */
internal fun composerOriginalItem(kind: FlareMediaKind, original: Boolean, locked: Boolean, available: Boolean, strings: FlareStrings): SettingsItem? =
    if (kind != FlareMediaKind.Image || !available) null
    else SettingsItem(key = "original", kind = FlareSettingKind.Toggle, label = strings.composerOriginalImage, value = original, disabled = locked)

/**
 * Confirmation for picked attachments. The host owns the selection and caption so both survive preview and retry.
 * An empty selection can only be cancelled. File sends never carry captions; image/video captions expand on demand
 * and stay open whenever a draft exists. An image selection offers 「原图」 when the host passes [onOriginalChange]:
 * off by default, and the host sends with [original].
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ComposerMediaPreview(
    items: List<FlareMediaUploadItem>,
    kind: FlareMediaKind,
    caption: String,
    onCaptionChange: (String) -> Unit,
    onRemove: (String) -> Unit,
    onCancel: () -> Unit,
    onSend: () -> Unit,
    onPreview: ((String) -> Unit)? = null,
    notice: String? = null,
    error: String? = null,
    sendBlocked: Boolean = false,
    selectionLocked: Boolean = false,
    readOnce: Boolean = false,
    onReadOnceChange: ((Boolean) -> Unit)? = null,
    original: Boolean = false,
    onOriginalChange: ((Boolean) -> Unit)? = null,
) {
    val strings = flareStrings()
    val colors = flareColors()
    val title = when (kind) {
        FlareMediaKind.Image -> strings.composerImagePreview
        FlareMediaKind.Video -> strings.composerVideoPreview
        else -> strings.composerAttachmentPreview
    }
    var captionExpanded by remember { mutableStateOf(caption.isNotBlank()) }
    LaunchedEffect(caption) {
        if (caption.isNotBlank()) captionExpanded = true
    }
    val captionPrompt = kind.captionPlaceholder(strings)
    val showCaptionField = !readOnce && captionPrompt != null && items.isNotEmpty() && (captionExpanded || caption.isNotBlank())
    val showCaptionTrigger = !readOnce && captionPrompt != null && items.isNotEmpty() && !showCaptionField
    val originalItem = if (!readOnce) composerOriginalItem(kind, original, selectionLocked, onOriginalChange != null, strings) else null
    val showReadOnce = kind == FlareMediaKind.Image && items.size == 1 && onReadOnceChange != null
    val showControls = items.isNotEmpty() && (originalItem != null || showReadOnce || showCaptionTrigger)

    BottomSheet(onClose = onCancel, title = title, maxHeightRatio = 0.85f) {
        Column(
            Modifier.fillMaxWidth()
                .padding(start = FlareSizes.spacingLg, end = FlareSizes.spacingLg, bottom = FlareSizes.spacingLg),
        ) {
            Column(
                Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                notice?.let { StatusBanner(it) }
                if (items.size == 1) {
                    SingleMediaHero(
                        item = items.single(),
                        kind = kind,
                        locked = selectionLocked,
                        readOnce = readOnce,
                        onRemove = onRemove,
                        onPreview = onPreview,
                    )
                } else if (items.isNotEmpty()) {
                    MediaUpload(items, onRemove = onRemove.takeUnless { selectionLocked }, onPreview = onPreview.takeUnless { readOnce })
                }
                if (showControls) {
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
                        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
                    ) {
                        originalItem?.let { item ->
                            CompactToggleChip(
                                label = item.label,
                                selected = item.value,
                                disabled = item.disabled,
                                onToggle = { onOriginalChange?.invoke(!item.value) },
                            )
                        }
                        if (showReadOnce) {
                            val disabled = selectionLocked || (!readOnce && caption.isNotBlank())
                            CompactToggleChip(
                                label = strings.messageReadOnce,
                                selected = readOnce,
                                disabled = disabled,
                                icon = "eye",
                                onToggle = { onReadOnceChange?.invoke(!readOnce) },
                            )
                        }
                        if (showCaptionTrigger && captionPrompt != null) {
                            CompactActionChip(
                                label = captionPrompt,
                                disabled = selectionLocked,
                                icon = "edit",
                                onClick = { captionExpanded = true },
                            )
                        }
                    }
                }
                if (readOnce && items.isNotEmpty()) {
                    Text(
                        text = strings.messageReadOnceHint,
                        color = colors.textSecondary,
                        fontSize = FlareSizes.fontSizeXs,
                    )
                }
                if (showCaptionField && captionPrompt != null) {
                    Textarea(value = caption, placeholder = captionPrompt, rows = 2, maxRows = 4, disabled = selectionLocked, onChange = onCaptionChange)
                }
                error?.let { StatusBanner(it, tone = FlareStatusTone.Danger) }
            }
            HorizontalDivider(
                modifier = Modifier.padding(top = FlareSizes.spacingSm, bottom = FlareSizes.spacingMd),
                color = colors.borderPrimary,
            )
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm, Alignment.End)) {
                Button(label = strings.cancel, variant = FlareButtonVariant.Secondary, onClick = onCancel)
                Button(label = if (selectionLocked) strings.retry else strings.send, disabled = sendBlocked || items.isEmpty(), onClick = onSend)
            }
        }
    }
}

@Composable
private fun SingleMediaHero(
    item: FlareMediaUploadItem,
    kind: FlareMediaKind,
    locked: Boolean,
    readOnce: Boolean,
    onRemove: (String) -> Unit,
    onPreview: ((String) -> Unit)?,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val shape = RoundedCornerShape(FlareSizes.radiusMd)
    val previewCap = (LocalConfiguration.current.screenHeightDp * 0.34f).coerceIn(132f, 280f).dp
    var imageFailed by remember(item.id, item.previewUrl) { mutableStateOf(false) }

    @Composable fun removeBadge(modifier: Modifier = Modifier) {
        if (locked) return
        Box(
            modifier.size(FlareSizes.touchTarget).clickable(role = Role.Button) { onRemove(item.id) }
                .semantics { contentDescription = "${strings.pluginFileRemove}: ${item.name}" },
            contentAlignment = Alignment.Center,
        ) {
            Box(Modifier.size(24.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.55f)), contentAlignment = Alignment.Center) {
                FlareIcon(name = "close", size = FlareSizes.iconSizeXs, tint = Color.White)
            }
        }
    }

    when {
        kind == FlareMediaKind.Image && item.previewUrl != null && !imageFailed -> {
            Box(
                Modifier.fillMaxWidth().clip(shape).background(colors.bgSecondary)
                    .border(BorderStroke(1.dp, colors.borderPrimary), shape),
            ) {
                AsyncImage(
                    model = transientImageRequest(item.previewUrl),
                    contentDescription = item.name,
                    contentScale = ContentScale.Fit,
                    onError = { imageFailed = true },
                    modifier = Modifier.fillMaxWidth().heightIn(min = 132.dp, max = previewCap)
                        .clickable(enabled = !locked && !readOnce && onPreview != null, onClickLabel = strings.pluginFilePreview) {
                            onPreview?.invoke(item.id)
                        },
                )
                removeBadge(Modifier.align(Alignment.TopEnd).padding(FlareSizes.spacingXs))
            }
        }
        kind == FlareMediaKind.Video && onPreview != null -> {
            Box(
                Modifier.fillMaxWidth().heightIn(min = 132.dp, max = previewCap).clip(shape)
                    .background(colors.bgSecondary).border(BorderStroke(1.dp, colors.borderPrimary), shape)
                    .clickable(enabled = !locked, role = Role.Button) { onPreview(item.id) }
                    .semantics { contentDescription = "${strings.play}: ${item.name}" },
                contentAlignment = Alignment.Center,
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                    Box(Modifier.size(56.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.55f)), contentAlignment = Alignment.Center) {
                        FlareIcon(name = "play", size = FlareSizes.iconSizeXl, tint = Color.White)
                    }
                    Text(strings.play, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXs, fontWeight = FontWeight.Medium)
                }
                removeBadge(Modifier.align(Alignment.TopEnd).padding(FlareSizes.spacingXs))
            }
        }
        else -> {
            val icon = when (kind) {
                FlareMediaKind.Image -> "image"
                FlareMediaKind.Video -> "video"
                else -> "file"
            }
            val fallbackReason = when (kind) {
                FlareMediaKind.Image -> strings.imageLoadFailed
                FlareMediaKind.Video -> strings.videoLoadFailed
                else -> null
            }
            Row(
                Modifier.fillMaxWidth().clip(shape).background(colors.bgSecondary)
                    .border(BorderStroke(1.dp, colors.borderPrimary), shape)
                    .padding(FlareSizes.spacingMd),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                FlareIcon(name = icon, size = FlareSizes.iconSizeMd, tint = colors.textSecondary)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
                    Text(item.name, color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium,
                        maxLines = 2, overflow = TextOverflow.Ellipsis)
                    formatBytes(item.sizeBytes?.toDouble(), flareLocale().toLanguageTag())?.let {
                        Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeXs)
                    }
                    fallbackReason?.let {
                        Text(it, color = colors.errorText, fontSize = FlareSizes.fontSizeXs)
                    }
                }
                removeBadge()
            }
        }
    }
}

@Composable
private fun CompactToggleChip(
    label: String,
    selected: Boolean,
    disabled: Boolean,
    icon: String? = null,
    onToggle: () -> Unit,
) {
    val colors = flareColors()
    val shape = CircleShape
    val foreground = if (selected) colors.primaryText else colors.textSecondary
    Box(
        Modifier.heightIn(min = FlareSizes.touchTarget).alpha(if (disabled) 0.45f else 1f)
            .clip(shape)
            .background(if (selected) colors.bgSelected else colors.bgSecondary)
            .border(BorderStroke(1.dp, if (selected) colors.borderSelected else colors.borderPrimary), shape)
            .clickable(enabled = !disabled, role = Role.Switch) { onToggle() }
            .semantics(mergeDescendants = true) {
                contentDescription = label
                toggleableState = if (selected) ToggleableState.On else ToggleableState.Off
            }
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingXs),
        contentAlignment = Alignment.Center,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            if (icon != null) {
                FlareIcon(name = icon, size = FlareSizes.iconSizeSm, tint = foreground)
            } else {
                Box(
                    Modifier.size(15.dp).clip(CircleShape)
                        .background(if (selected) colors.primary else Color.Transparent)
                        .border(BorderStroke(1.5.dp, if (selected) colors.primary else colors.textSecondary), CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    if (selected) FlareIcon(name = "check", size = 10.dp, tint = Color.White)
                }
            }
            Text(label, color = foreground, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

@Composable
private fun CompactActionChip(
    label: String,
    disabled: Boolean,
    icon: String,
    onClick: () -> Unit,
) {
    val colors = flareColors()
    val shape = CircleShape
    Box(
        Modifier.heightIn(min = FlareSizes.touchTarget).alpha(if (disabled) 0.45f else 1f)
            .clip(shape)
            .background(colors.bgSecondary)
            .border(BorderStroke(1.dp, colors.borderHover), shape)
            .clickable(enabled = !disabled, role = Role.Button) { onClick() }
            .semantics(mergeDescendants = true) { contentDescription = label }
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingXs),
        contentAlignment = Alignment.Center,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            FlareIcon(name = icon, size = FlareSizes.iconSizeSm, tint = colors.textSecondary)
            Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}
