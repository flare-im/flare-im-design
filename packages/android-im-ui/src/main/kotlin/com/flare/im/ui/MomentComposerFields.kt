package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage

/** Failed and queued thumbnails are local previews. Only uploaded images count as post content. */
internal fun momentCanPost(
    text: String,
    images: List<String>,
    states: List<FlareImageUploadState>,
    busy: Boolean,
): Boolean {
    if (busy || states.any { it == FlareImageUploadState.Empty || it == FlareImageUploadState.Uploading }) return false
    return text.isNotBlank() || images.indices.any { (states.getOrNull(it) ?: FlareImageUploadState.Uploaded) == FlareImageUploadState.Uploaded }
}

/** One picked image in the composer: its upload state over the thumbnail, remove, retry and preview. */
@Composable
internal fun ComposerImageTile(
    url: String,
    state: FlareImageUploadState,
    busy: Boolean,
    onRemove: (() -> Unit)?,
    onRetry: (() -> Unit)?,
    onOpen: (() -> Unit)?,
    modifier: Modifier,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val status = when (state) {
        FlareImageUploadState.Empty -> strings.pluginFileSelected
        FlareImageUploadState.Uploading -> strings.pluginFileUploading
        FlareImageUploadState.Uploaded -> strings.pluginFileUploaded
        FlareImageUploadState.Failed -> strings.retry
    }
    Box(
        modifier.aspectRatio(1f).clip(RoundedCornerShape(FlareSizes.radiusMd)).background(colors.bgSecondary)
            .semantics { stateDescription = status }
            .then(if (!busy && onOpen != null) Modifier.clickable(onClickLabel = strings.pluginFilePreview, onClick = onOpen) else Modifier),
    ) {
        AsyncImage(model = url, contentDescription = null, modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        if (state != FlareImageUploadState.Uploaded) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.35f)))
        when (state) {
            FlareImageUploadState.Uploading -> BusySpinner(FlareSizes.iconSizeLg, colors.mediaOnStage, modifier = Modifier.align(Alignment.Center))
            FlareImageUploadState.Failed -> if (!busy) FlareIconControl(label = strings.retry, onClick = onRetry, modifier = Modifier.align(Alignment.Center)) {
                Icon(flareIconVector("refresh"), contentDescription = null, tint = Color.White, modifier = Modifier.size(22.dp))
            }
            else -> Unit
        }
        if (state != FlareImageUploadState.Uploading && !busy) {
            // The 18 dp disc stays in the corner; its 48 dp target is a square anchored to the same corner.
            FlareIconControl(
                label = strings.removeImage,
                onClick = onRemove,
                modifier = Modifier.align(Alignment.TopEnd),
                shape = RoundedCornerShape(FlareSizes.radiusMd),
            ) {
                Box(
                    Modifier.align(Alignment.TopEnd).padding(2.dp).size(18.dp).clip(CircleShape)
                        .background(Color.Black.copy(alpha = 0.55f)),
                    contentAlignment = Alignment.Center,
                ) { Icon(flareIconVector("close"), contentDescription = null, tint = Color.White, modifier = Modifier.size(13.dp)) }
            }
        }
    }
}

/** The location row edited in place: ✓ or Done confirms (empty clears), ✕ or Escape puts the old value back. */
@Composable
internal fun ComposerLocationRow(
    draft: String,
    placeholder: String,
    busy: Boolean,
    onChange: (String) -> Unit,
    confirm: () -> Unit,
    cancel: () -> Unit,
) {
    val strings = flareStrings()
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { if (!busy) focus.requestFocus() }
    Row(
        Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacingXs)
            .onPreviewKeyEvent { event ->
                if (!busy && event.key == Key.Escape && event.type == KeyEventType.KeyUp) {
                    cancel()
                    true
                } else false
            },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.weight(1f).semantics { contentDescription = strings.pickLocation }) {
            Input(
                value = draft, onValueChange = onChange, placeholder = placeholder, disabled = busy,
                size = FlareControlSize.Sm, clearable = true, focusRequester = focus, onSubmit = confirm,
            )
        }
        IconButton("check", strings.confirm, size = FlareControlSize.Sm, disabled = busy, onClick = confirm)
        IconButton("close", strings.cancel, size = FlareControlSize.Sm, disabled = busy, onClick = cancel)
    }
}

@Composable
internal fun ComposerChoiceRow(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, onClick: (() -> Unit)?) {
    val colors = flareColors()
    Row(
        Modifier.fillMaxWidth()
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .heightIn(min = FlareSizes.touchTargetMin)
            .padding(horizontal = FlareSizes.spacing2md, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = colors.textSecondary, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(FlareSizes.spacing2sm))
        Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
    }
}
