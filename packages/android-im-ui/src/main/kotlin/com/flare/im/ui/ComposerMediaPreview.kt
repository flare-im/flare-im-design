package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier

internal fun FlareMediaKind.captionPlaceholder(strings: FlareStrings): String? = when (this) {
    FlareMediaKind.Image -> strings.composerImageCaption
    FlareMediaKind.Video -> strings.composerVideoCaption
    FlareMediaKind.File, FlareMediaKind.Audio -> null
}

/**
 * Confirmation for picked attachments. The host owns the selection and caption so both survive preview and retry.
 * An empty selection can only be cancelled. File sends never carry captions.
 */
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
) {
    val strings = flareStrings()
    val title = if (kind == FlareMediaKind.Image) strings.composerImagePreview else strings.composerAttachmentPreview
    BottomSheet(onClose = onCancel, title = title, maxHeightRatio = 0.85f) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState())
                .padding(start = FlareSizes.spacingLg, end = FlareSizes.spacingLg, bottom = FlareSizes.spacingLg),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
        ) {
            notice?.let { StatusBanner(it) }
            if (items.isNotEmpty()) {
                MediaUpload(items, onRemove = onRemove.takeUnless { selectionLocked }, onPreview = onPreview.takeUnless { readOnce })
                if (kind == FlareMediaKind.Image && items.size == 1 && onReadOnceChange != null) {
                    SettingsRow(
                        SettingsItem(
                            key = "readOnce", kind = FlareSettingKind.Toggle, label = strings.messageReadOnce,
                            description = strings.messageReadOnceHint, value = readOnce,
                            disabled = selectionLocked || caption.isNotBlank(),
                        ),
                        onToggle = { _, checked -> onReadOnceChange(checked) },
                    )
                }
                if (!readOnce) kind.captionPlaceholder(strings)?.let {
                    Textarea(value = caption, placeholder = it, rows = 2, maxRows = 4, disabled = selectionLocked, onChange = onCaptionChange)
                }
            }
            error?.let { StatusBanner(it, tone = FlareStatusTone.Danger) }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm, androidx.compose.ui.Alignment.End)) {
                Button(label = strings.cancel, variant = FlareButtonVariant.Secondary, onClick = onCancel)
                Button(label = if (selectionLocked) strings.retry else strings.send, disabled = sendBlocked || items.isEmpty(), onClick = onSend)
            }
        }
    }
}
