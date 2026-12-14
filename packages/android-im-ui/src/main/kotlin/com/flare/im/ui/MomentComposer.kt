package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material.icons.outlined.Public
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
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp

/**
 * Compose a moment. Spec: Moments/MomentComposer.
 *
 * [page] is the full-width layout a drawer or a page hosts (`layout=page`): no card chrome, the title and post action
 * stay on top while the rest scrolls, the text opens focused and grows from 4 to 8 lines, and images sit three to a
 * row. Without it the composer is the 360dp card.
 *
 * Images: [images] are what each tile shows (a local or remote address) and [imageStates] what became of each upload
 * (none given: all uploaded; [FlareImageUploadState.Empty] is a picked image waiting its turn). An uploading tile keeps
 * its remove control away, a failed one offers [onRetryImage], and [onOpenImage] previews one. While an image uploads
 * the add tile hides and posting waits; with [maxImages] 0 and no image the area is not drawn. [imageHint] heads the
 * area with 添加图片, the count n / [maxImages] and the hint.
 *
 * [error] is a post that failed: a danger banner under the header whose retry posts the current text again through
 * [onRetry]. With [onLocationChange] the location row edits in place (✓ or Done confirms, ✕ or Escape cancels, an empty
 * value clears it, [locationPlaceholder] when there is none); otherwise a tap runs [onPickLocation].
 */
@Composable
fun MomentComposer(
    images: List<String> = emptyList(),
    maxImages: Int = 9,
    location: String? = null,
    visibility: String? = null,
    busy: Boolean = false,
    onSubmit: ((String) -> Unit)? = null,
    onCancel: (() -> Unit)? = null,
    onAddImage: (() -> Unit)? = null,
    onRemoveImage: ((Int) -> Unit)? = null,
    onPickLocation: (() -> Unit)? = null,
    onPickVisibility: (() -> Unit)? = null,
    page: Boolean = false,
    imageStates: List<FlareImageUploadState> = emptyList(),
    onRetryImage: ((Int) -> Unit)? = null,
    onOpenImage: ((Int) -> Unit)? = null,
    imageHint: String? = null,
    error: String? = null,
    onRetry: ((String) -> Unit)? = null,
    onLocationChange: ((String?) -> Unit)? = null,
    locationPlaceholder: String? = null,
    /** Optional window-owned draft for a composer that can leave composition during root navigation. */
    draft: androidx.compose.runtime.MutableState<String> = remember { mutableStateOf("") },
) {
    val colors = flareColors()
    val strings = flareStrings()
    var text by draft
    var locationEdit by remember(draft) { mutableStateOf<String?>(null) }
    fun commitLocation() {
        if (busy) return
        locationEdit?.let { onLocationChange?.invoke(it.trim().ifEmpty { null }) }
        locationEdit = null
    }
    val canPost = momentCanPost(text, images, imageStates, busy)
    fun submit(send: ((String) -> Unit)?) {
        if (!canPost || send == null) return
        commitLocation()
        send(text.trim())
    }

    Column(
        if (page) Modifier.fillMaxSize().background(colors.bgPrimary)
        else Modifier.width(360.dp)
            .shadow(16.dp, RoundedCornerShape(FlareSizes.radiusXl), clip = false)
            .clip(RoundedCornerShape(FlareSizes.radiusXl)).background(colors.bgPrimary)
            .border(1.dp, colors.borderPrimary, RoundedCornerShape(FlareSizes.radiusXl)),
    ) {
        if (page) {
            FlarePageHeader(
                title = strings.momentPublishTitle, subPage = true, backLabel = strings.cancel,
                onBack = onCancel?.let { cancel -> { if (!busy) cancel() } },
                actions = {
                    Button(
                        label = strings.post, appearance = FlareButtonAppearance.Text,
                        disabled = !canPost || onSubmit == null, onClick = { submit(onSubmit) },
                    )
                },
            )
        } else {
            Row(
                Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacingSm),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Button(label = strings.cancel, variant = FlareButtonVariant.Ghost, size = FlareControlSize.Sm, disabled = busy, maintainTouchTarget = true,
                    onClick = { onCancel?.invoke() })
                Spacer(Modifier.weight(1f))
                Button(label = strings.post, size = FlareControlSize.Sm, disabled = !canPost || onSubmit == null, maintainTouchTarget = true, onClick = { submit(onSubmit) })
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
        }
        Column(if (page) Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState()) else Modifier.fillMaxWidth()) {
            if (!error.isNullOrEmpty() && !busy) {
                Box(Modifier.padding(horizontal = FlareSizes.spacingLg).padding(top = FlareSizes.spacingMd)) {
                    StatusBanner(
                        error, tone = FlareStatusTone.Danger, dot = false,
                        actionText = strings.retry.takeIf { canPost && onRetry != null },
                        onAction = { submit(onRetry) },
                    )
                }
            }
            MomentEditor(text, page, busy) { text = it }
            if (maxImages > 0 || images.isNotEmpty()) {
                MomentImagePicks(
                    page, images, imageStates, maxImages, imageHint, busy,
                    onAddImage, onRemoveImage, onRetryImage, onOpenImage,
                )
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
            val editing = locationEdit
            if (editing != null) {
                ComposerLocationRow(
                    draft = editing, placeholder = locationPlaceholder ?: strings.pickLocation, busy = busy,
                    onChange = { locationEdit = it }, confirm = ::commitLocation, cancel = { locationEdit = null },
                )
            } else {
                ComposerChoiceRow(
                    Icons.Outlined.LocationOn, location?.takeIf { it.isNotEmpty() } ?: strings.pickLocation,
                    when {
                        busy -> null
                        onLocationChange != null -> ({ locationEdit = location.orEmpty() })
                        else -> onPickLocation
                    },
                )
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
            ComposerChoiceRow(Icons.Outlined.Public, visibility ?: strings.pickVisibility, onPickVisibility.takeUnless { busy })
        }
    }
}

@Composable
private fun MomentEditor(text: String, page: Boolean, busy: Boolean, onChange: (String) -> Unit) {
    val colors = flareColors()
    val strings = flareStrings()
    val focus = remember { FocusRequester() }
    var focused by remember { mutableStateOf(false) }
    if (page) LaunchedEffect(Unit) { if (!busy) focus.requestFocus() }
    val shape = RoundedCornerShape(FlareSizes.radiusLg)
    val field = if (page) {
        Modifier.padding(start = pageInset, end = pageInset, top = pageInset + FlareSizes.spacingSm, bottom = FlareSizes.spacingSm)
            .heightIn(min = 104.dp).clip(shape).background(colors.bgTertiary)
            .then(if (focused) Modifier.border(FlareSizes.componentFocusRingWidth, colors.borderSelected, shape) else Modifier)
            .padding(horizontal = 13.dp, vertical = FlareSizes.spacingSm)
    } else {
        Modifier.heightIn(min = 96.dp).drawBehind {
            if (focused) {
                val y = size.height - 1.dp.toPx()
                drawLine(colors.borderSelected, Offset(0f, y), Offset(size.width, y), 2.dp.toPx())
            }
        }.padding(FlareSizes.spacing2md)
    }
    BasicTextField(
        value = text, onValueChange = onChange, enabled = !busy,
        textStyle = TextStyle(
            color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl,
            lineHeight = FlareSizes.fontSizeXl * (if (page) 1.48f else 1.55f),
        ),
        cursorBrush = SolidColor(colors.primary),
        minLines = if (page) 4 else 3, maxLines = if (page) 8 else Int.MAX_VALUE,
        modifier = Modifier.fillMaxWidth().focusRequester(focus).onFocusChanged { focused = it.isFocused }
            .semantics { contentDescription = strings.momentContentLabel }.then(field),
        decorationBox = { inner ->
            if (text.isEmpty()) Text(
                if (page) strings.momentPublishPlaceholder else strings.momentTextHint,
                color = if (page) colors.textSecondary else colors.textTertiary,
                fontSize = FlareSizes.fontSizeXl,
            )
            inner()
        },
    )
}

@Composable
private fun MomentImagePicks(
    page: Boolean, images: List<String>, imageStates: List<FlareImageUploadState>,
    maxImages: Int, imageHint: String?, busy: Boolean,
    onAddImage: (() -> Unit)?, onRemoveImage: ((Int) -> Unit)?,
    onRetryImage: ((Int) -> Unit)?, onOpenImage: ((Int) -> Unit)?,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val uploading = imageStates.any { it == FlareImageUploadState.Uploading || it == FlareImageUploadState.Empty }
    val columns = if (page) 3 else 4
    val showAdd = images.size < maxImages && !uploading && !busy && onAddImage != null
    Column(
        Modifier.padding(horizontal = FlareSizes.spacing2md).padding(bottom = FlareSizes.spacingMd)
            .widthIn(max = FlareSizes.componentMediaImageMaxWidth),
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        // Vue `layout="images"`: only the count shows; the title names the add tile and the hint is its click label.
        if (imageHint != null) {
            Text("${images.size} / $maxImages", color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, modifier = Modifier.align(Alignment.End))
        }
        val rows = (images.indices.toList() + if (showAdd) listOf(-1) else emptyList()).chunked(columns)
        rows.forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                row.forEach { idx ->
                    if (idx >= 0) {
                        val state = imageStates.getOrNull(idx) ?: FlareImageUploadState.Uploaded
                        val locked = (busy || uploading) && state != FlareImageUploadState.Empty
                        ComposerImageTile(images[idx], state, locked,
                            onRemove = onRemoveImage?.let { remove -> { remove(idx) } },
                            onRetry = onRetryImage?.let { retry -> { retry(idx) } },
                            onOpen = onOpenImage?.let { open -> { open(idx) } },
                            modifier = Modifier.weight(1f))
                    } else Box(
                        Modifier.weight(1f).aspectRatio(1f).clip(RoundedCornerShape(FlareSizes.radiusMd))
                            .background(colors.bgSecondary)
                            .border(1.dp, colors.borderHover, RoundedCornerShape(FlareSizes.radiusMd))
                            .clickable(role = Role.Button, onClickLabel = imageHint) { onAddImage?.invoke() },
                        contentAlignment = Alignment.Center,
                    ) { Icon(flareIconVector("add"), contentDescription = strings.addImage, tint = colors.textSecondary, modifier = Modifier.size(26.dp)) }
                }
                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}
