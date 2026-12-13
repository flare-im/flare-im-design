package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage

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
            .then(if (onOpen != null) Modifier.clickable(onClickLabel = strings.pluginFilePreview, onClick = onOpen) else Modifier),
    ) {
        AsyncImage(model = url, contentDescription = null, modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        if (state != FlareImageUploadState.Uploaded) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.35f)))
        when (state) {
            FlareImageUploadState.Uploading -> BusySpinner(FlareSizes.iconSizeLg, colors.mediaOnStage, modifier = Modifier.align(Alignment.Center))
            FlareImageUploadState.Failed -> FlareIconControl(label = strings.retry, onClick = onRetry, modifier = Modifier.align(Alignment.Center)) {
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
internal fun ComposerLocationRow(location: String?, placeholder: String, enabled: Boolean, onChange: (String?) -> Unit) {
    val colors = flareColors()
    val strings = flareStrings()
    var editing by remember { mutableStateOf(false) }
    var draft by remember { mutableStateOf("") }
    val focus = remember { FocusRequester() }
    if (!editing) {
        composerRow(colors, Icons.Outlined.LocationOn, location ?: placeholder) { if (enabled) { draft = location.orEmpty(); editing = true } }
        return
    }
    LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
    val confirm = { onChange(draft.trim().ifEmpty { null }); editing = false }
    Row(
        Modifier.fillMaxWidth().padding(start = FlareSizes.spacing2md, end = FlareSizes.spacingXs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Outlined.LocationOn, contentDescription = null, tint = colors.textSecondary, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(FlareSizes.spacing2sm))
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
            if (draft.isEmpty()) Text(placeholder, color = colors.textTertiary, fontSize = 14.sp)
            BasicTextField(
                value = draft, onValueChange = { draft = it }, singleLine = true,
                textStyle = TextStyle(color = colors.textPrimary, fontSize = 14.sp),
                cursorBrush = SolidColor(colors.primary),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                keyboardActions = KeyboardActions(onDone = { confirm() }),
                modifier = Modifier.fillMaxWidth().focusRequester(focus).onPreviewKeyEvent { event ->
                    if (event.key == Key.Escape && event.type == KeyEventType.KeyUp) { editing = false; true } else false
                },
            )
        }
        FlareIconControl(label = strings.confirmAction, onClick = confirm) {
            Icon(flareIconVector("check"), contentDescription = null, tint = colors.primaryText, modifier = Modifier.size(18.dp))
        }
        FlareIconControl(label = strings.cancel, onClick = { editing = false }) {
            Icon(flareIconVector("close"), contentDescription = null, tint = colors.textSecondary, modifier = Modifier.size(18.dp))
        }
    }
}

@Composable
internal fun composerRow(colors: FlareColors, icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clickable { onClick() }.padding(horizontal = FlareSizes.spacing2md, vertical = 13.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = colors.textSecondary, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(FlareSizes.spacing2sm))
        Text(label, color = colors.textSecondary, fontSize = 14.sp)
    }
}
