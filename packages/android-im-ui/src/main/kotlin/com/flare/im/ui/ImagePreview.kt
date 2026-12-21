package com.flare.im.ui

import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.BrokenImage
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.isSpecified
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChanged
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage
import coil.compose.AsyncImagePainter
import coil.imageLoader
import coil.request.CachePolicy
import coil.request.ImageRequest
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlin.math.abs

/**
 * The download key of a message's picture, video or file, for where it stands on this device — the same key on the
 * file card, in the image preview and in the video player. Only with the host's download handler ([canDownload]):
 * a download while the file is not saved (a failed download is retried from it), nothing to press while it downloads
 * (the progress ring stands there), and once it is [saved] a folder (`reveal`) that shows the file in its folder
 * through the host ([canReveal]). Never a spent "downloaded" mark: a saved file the host cannot show keeps the
 * download key.
 */
internal fun mediaDownloadKey(
    strings: FlareStrings,
    canDownload: Boolean,
    downloading: Boolean,
    saved: Boolean,
    canReveal: Boolean,
    locateLabel: String = strings.showInFolder,
): FlareIconControlSpec? = when {
    !canDownload || downloading -> null
    saved && canReveal -> FlareIconControlSpec("reveal", "folder", locateLabel)
    else -> FlareIconControlSpec("download", "download", strings.download)
}

/**
 * The icon-only controls on an [ImagePreview]: close, and the download key while the host offers it — a download, or
 * the folder once the picture is [saved] and the host can show it ([mediaDownloadKey]); none while a download runs
 * (the progress ring takes its place).
 */
internal fun imagePreviewControls(
    strings: FlareStrings,
    canDownload: Boolean,
    downloading: Boolean,
    saved: Boolean = false,
    canReveal: Boolean = false,
    locateLabel: String = strings.showInFolder,
): List<FlareIconControlSpec> =
    buildList {
        add(FlareIconControlSpec("close", "close", strings.imagePreviewClose))
        mediaDownloadKey(strings, canDownload, downloading, saved, canReveal, locateLabel)?.let(::add)
    }

/** How far a swipe down must travel before the preview closes: two touch targets. */
private val DismissDistance = FlareSizes.touchTarget * 2

/** Keep paging keys in the viewer at either end. Tab still traverses its controls. */
internal fun imagePreviewKey(
    key: Key,
    type: KeyEventType,
    pages: Boolean,
    rtl: Boolean,
    onClose: (() -> Unit)?,
    onPrevious: (() -> Unit)?,
    onNext: (() -> Unit)?,
): Boolean {
    val action = when (key) {
        Key.Escape -> onClose ?: return false
        Key.DirectionLeft, Key.DirectionRight -> {
            if (!pages) return false
            if ((key == Key.DirectionRight) != rtl) onNext else onPrevious
        }
        else -> return false
    }
    if (type == KeyEventType.KeyDown) action?.invoke()
    return true
}

/**
 * Full-screen image viewer — download with progress. Spec: Media/ImagePreviewModal (`ImagePreview`).
 * Renders nothing when [show] is false.
 *
 * Without [image] the preview loads [imageSrc] itself (web or local media; anything else shows the
 * failed state), with a spinner while loading and a failed state with retry. Pinch zooms 1x–4x, a drag
 * pans while zoomed, a double tap toggles zoom; unzoomed, a tap, a swipe down or system back closes
 * through [onClose]. The download control appears only with [onDownload]: a ring with [progressPct] while
 * [downloading], and once the picture is [saved] on this device a folder that calls [onReveal] (the host shows the
 * file in its folder); a saved picture without [onReveal] keeps the download key.
 *
 * In a gallery ([ImageGalleryPreview]) the preview says where it is ([galleryIndex] of [galleryCount]) and pages with
 * [onPrevious] and [onNext] via the side controls, arrow keys or a sideways swipe while unzoomed. Escape closes.
 * [footer] reserves space below the picture for page information and controls, outside the pan/zoom surface.
 */
@Composable
fun ImagePreview(
    show: Boolean,
    imageSrc: String,
    loading: Boolean = false,
    downloading: Boolean = false,
    progressPct: Int = 0,
    onClose: (() -> Unit)? = null,
    onDownload: (() -> Unit)? = null,
    image: (@Composable () -> Unit)? = null,
    galleryIndex: Int? = null,
    galleryCount: Int? = null,
    onPrevious: (() -> Unit)? = null,
    onNext: (() -> Unit)? = null,
    saved: Boolean = false,
    onReveal: (() -> Unit)? = null,
    footer: (@Composable () -> Unit)? = null,
    onCancelSave: (() -> Unit)? = null,
    thumbnail: String? = null,
    retryImage: (suspend () -> FlareImageContent?)? = null,
    author: String? = null,
) {
    if (!show) return
    val strings = flareStrings()
    val colors = flareColors()
    val focus = remember { FocusRequester() }
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val pages = galleryIndex != null && (galleryCount ?: 0) > 1
    val transform = remember(imageSrc, galleryIndex) { PreviewTransform() }
    val dismissAfter = with(LocalDensity.current) { DismissDistance.toPx() }
    val controls = imagePreviewControls(strings, onDownload != null, downloading, saved, onReveal != null, mediaLocateLabel())
    val closeControl = controls.first { it.id == "close" }
    val mediaControl = controls.firstOrNull { it.id == "download" || it.id == "reveal" }
    val canTransformControls = image == null && !loading && imageSrc.isNotBlank()
    val hasBottomActions = canTransformControls || mediaControl != null || (onDownload != null && downloading) || (downloading && onCancelSave != null)
    val hasTopOverlay = hasBottomActions && (!author.isNullOrBlank() || pages)
    val backdropThumb = if (canTransformControls) flarePlayableMediaUrl(thumbnail) else null
    FlareNativeBackEffect(enabled = onClose != null) { onClose?.invoke() }
    LaunchedEffect(focus, galleryIndex) { focus.requestFocus() }
    // The backdrop thins to half as the swipe nears the distance, so the chat behind shows through.
    val opacity = colors.mediaStage.alpha * (1f - (transform.dragY / dismissAfter).coerceIn(0f, 1f) / 2)
    Box(
        Modifier.fillMaxSize()
            .background(
                Brush.radialGradient(
                    colors = listOf(
                        colors.mediaOnStage.copy(alpha = 0.14f * opacity),
                        colors.mediaStage.copy(alpha = opacity),
                    ),
                ),
            )
            .onPreviewKeyEvent { event ->
                imagePreviewKey(event.key, event.type, pages, rtl, onClose, onPrevious, onNext)
            }
            .focusRequester(focus).focusable(),
    ) {
        if (backdropThumb != null) {
            AsyncImage(
                model = backdropThumb,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize().blur(24.dp).alpha(0.42f * opacity),
            )
        }
        // Full-screen 100% viewport image stage (zero layout reservation for top/bottom overlays).
        Box(Modifier.fillMaxSize().clipToBounds()) {
            key(imageSrc, galleryIndex) {
                transform.Picture(imageSrc, loading, image, pages, dismissAfter, onClose, onPrevious, onNext, thumbnail, retryImage)
            }
            if (pages) {
                Box(Modifier.align(Alignment.CenterStart).windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal)).padding(FlareSizes.spacingSm)) {
                    AccessiblePageButton(FlareIconControlSpec("previous", "chevron-left", strings.imagePreviewPrevious, enabled = onPrevious != null), onPrevious)
                }
                Box(Modifier.align(Alignment.CenterEnd).windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal)).padding(FlareSizes.spacingSm)) {
                    AccessiblePageButton(FlareIconControlSpec("next", "chevron-right", strings.imagePreviewNext, enabled = onNext != null), onNext)
                }
            }
        }
        // Zero-reservation floating top pill(s) inside top safe area (no top close button).
        if (hasTopOverlay) {
            Row(
                Modifier.align(Alignment.TopCenter)
                    .fillMaxWidth()
                    .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
                    .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                if (!author.isNullOrBlank()) {
                    Box(
                        Modifier.weight(1f, fill = false)
                            .clip(RoundedCornerShape(50))
                            .background(Color.Black.copy(alpha = 0.44f))
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                    ) {
                        Text(
                            author,
                            color = colors.mediaOnStage,
                            fontSize = FlareSizes.fontSizeMd,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
                Spacer(Modifier.weight(1f))
                if (galleryIndex != null && galleryCount != null && pages) {
                    Box(
                        Modifier.clip(RoundedCornerShape(50))
                            .background(Color.Black.copy(alpha = 0.44f))
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                    ) {
                        Text(
                            "${galleryIndex + 1} / $galleryCount",
                            color = colors.mediaOnStage,
                            fontSize = FlareSizes.fontSizeLg,
                            modifier = Modifier.clearAndSetSemantics {
                                contentDescription = strings.imagePreviewPosition(galleryIndex + 1, galleryCount)
                            },
                        )
                    }
                }
            }
        }
        // Zero-reservation floating bottom bar with actions on start and close pinned bottom-right.
        Column(
            Modifier.align(Alignment.BottomCenter)
                .fillMaxWidth()
                .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Bottom + WindowInsetsSides.Horizontal)),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            footer?.invoke()
            Row(
                Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (hasBottomActions) {
                    if (canTransformControls) {
                        CircleButton(FlareIconControlSpec("rotate", "rotate", strings.imagePreviewRotate), transform::rotate)
                        val zoomed = transform.scale > 1f
                        CircleButton(FlareIconControlSpec("zoom", if (zoomed) "zoom-out" else "zoom-in",
                            if (zoomed) strings.imageZoomReset else strings.imageZoomIn), transform::toggleZoom)
                    }
                    when (mediaControl?.id) {
                        "download" -> CircleButton(mediaControl, onDownload)
                        "reveal" -> CircleButton(mediaControl, onReveal)
                    }
                    if (onDownload != null && downloading) DownloadProgressRing(progressPct, tint = colors.mediaOnStage)
                    if (downloading && onCancelSave != null) {
                        CircleButton(FlareIconControlSpec("cancelSave", "close", strings.mediaCancelSave), onCancelSave)
                    }
                }
                Spacer(Modifier.weight(1f))
                CircleButton(closeControl, onClose)
            }
        }
    }
}

/** A new page always opens at normal size, even if two pages use the same image source. */
internal class PreviewTransform {
    var scale by mutableFloatStateOf(1f)
    var dragY by mutableFloatStateOf(0f)
    private var offset by mutableStateOf(Offset.Zero)
    var turns by mutableIntStateOf(0)
        private set

    fun toggleZoom() {
        scale = if (scale > 1f) 1f else 2f
        offset = Offset.Zero
    }

    fun rotate() {
        turns = (turns + 1) % 4
        scale = 1f
        dragY = 0f
        offset = Offset.Zero
    }

    @Composable
    fun Picture(
        imageSrc: String,
        loading: Boolean,
        image: (@Composable () -> Unit)?,
        pages: Boolean,
        dismissAfter: Float,
        onClose: (() -> Unit)?,
        onPrevious: (() -> Unit)?,
        onNext: (() -> Unit)?,
        thumbnail: String?,
        retryImage: (suspend () -> FlareImageContent?)?,
    ) {
        val reducedMotion = flareReducedMotion()
        val scope = rememberCoroutineScope()
        val close by rememberUpdatedState(onClose)
        val previous by rememberUpdatedState(onPrevious)
        val next by rememberUpdatedState(onNext)
        Box(
            Modifier.fillMaxSize()
                .pointerInput(imageSrc) {
                    detectTapGestures(
                        onTap = { if (scale <= 1f) close?.invoke() },
                        onDoubleTap = { toggleZoom() },
                    )
                }
                .pointerInput(pages, dismissAfter) {
                    awaitEachGesture {
                        awaitFirstDown(requireUnconsumed = false)
                        var swiping = false
                        var sideways = false
                        var travel = Offset.Zero
                        do {
                            val event = awaitPointerEvent()
                            val zoom = event.calculateZoom()
                            val pan = event.calculatePan()
                            val pointers = event.changes.count { it.pressed }
                            if (!swiping && (pointers > 1 || scale > 1f || zoom != 1f)) {
                                val next = (scale * zoom).coerceIn(1f, 4f)
                                scale = next
                                offset = if (next <= 1f) Offset.Zero else offset + pan
                                event.changes.forEach { if (it.positionChanged()) it.consume() }
                            } else if (pointers == 1 && (close != null || pages)) {
                                travel += pan
                                if (!swiping && !sideways && pages && abs(travel.x) > viewConfiguration.touchSlop && abs(travel.x) > abs(travel.y)) {
                                    sideways = true
                                }
                                if (sideways) event.changes.forEach { if (it.positionChanged()) it.consume() }
                                if (!swiping && !sideways && close != null && travel.y > viewConfiguration.touchSlop && travel.y > abs(travel.x)) swiping = true
                                if (swiping) {
                                    dragY = (dragY + pan.y).coerceAtLeast(0f)
                                    event.changes.forEach { if (it.positionChanged()) it.consume() }
                                }
                            }
                        } while (event.changes.any { it.pressed })
                        // A sideways swipe of half the closing distance pages: to the left shows the next image.
                        if (sideways && abs(travel.x) >= dismissAfter / 2) {
                            if (travel.x < 0) next?.invoke() else previous?.invoke()
                        } else if (swiping && dragY >= dismissAfter) {
                            close?.invoke()
                        } else if (dragY > 0f) {
                            if (reducedMotion) dragY = 0f
                            else scope.launch { animate(dragY, 0f, animationSpec = tween(FlareMotion.fast)) { value, _ -> dragY = value } }
                        }
                    }
                },
            contentAlignment = Alignment.Center,
        ) {
            val transform = Modifier.graphicsLayer {
                scaleX = scale
                scaleY = scale
                translationX = offset.x
                translationY = offset.y + dragY
            }.then(if (turns % 2 == 0) Modifier else Modifier.layout { measurable, constraints ->
                val child = measurable.measure(Constraints.fixed(constraints.maxHeight, constraints.maxWidth))
                layout(constraints.maxWidth, constraints.maxHeight) {
                    child.place((constraints.maxWidth - child.width) / 2, (constraints.maxHeight - child.height) / 2)
                }
            }).graphicsLayer { rotationZ = turns * 90f }
            val tint = flareColors().mediaOnStage
            val strings = flareStrings()
            var attempt by remember { mutableIntStateOf(0) }
            var state by remember { mutableStateOf<AsyncImagePainter.State>(AsyncImagePainter.State.Empty) }
            val context = LocalContext.current
            var source by remember(imageSrc) { mutableStateOf(flarePlayableMediaUrl(imageSrc)) }
            var refreshing by remember { mutableStateOf(false) }
            val fallback = flarePlayableMediaUrl(thumbnail)?.takeIf { it != source }
            // Until the full size loads: the core's placeholder (at the picture's aspect), then the thumbnail over it.
            if (state !is AsyncImagePainter.State.Success) {
                flarePlaceholderImage(LocalFlarePreviewPicture.current?.placeholderDataUrl)?.let { placeholder ->
                    Image(placeholder, null, Modifier.fillMaxSize().then(transform), contentScale = ContentScale.Fit)
                }
                if (fallback != null) {
                    AsyncImage(fallback, null, modifier = Modifier.fillMaxSize().then(transform), contentScale = ContentScale.Fit)
                }
            }
            when {
                loading || refreshing -> BusySpinner(FlareSizes.iconSizeXl, tint, strings.loading)
                image != null -> Box(transform) { image() }
                source != null && state !is AsyncImagePainter.State.Error -> {
                    val pictureMeta = LocalFlarePreviewPicture.current
                    val intrinsic = (state as? AsyncImagePainter.State.Success)?.painter?.intrinsicSize
                    val metaW = pictureMeta?.width
                    val metaH = pictureMeta?.height
                    val aspect = when {
                        intrinsic != null && intrinsic.isSpecified && intrinsic.width > 0f && intrinsic.height > 0f ->
                            intrinsic.width / intrinsic.height
                        metaW != null && metaH != null && metaW > 0.0 && metaH > 0.0 ->
                            (metaW / metaH).toFloat()
                        else -> null
                    }
                    val bottomClearance = WindowInsets.safeDrawing.asPaddingValues().calculateBottomPadding() +
                        FlareSizes.touchTarget + FlareSizes.spacingLg * 2
                    BoxWithConstraints(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        val isLong = turns % 2 == 0 && scale <= 1f && aspect != null &&
                            aspect < 1f && (maxWidth.value / aspect) > maxHeight.value * 1.12f
                        val request = remember(source, attempt) {
                            ImageRequest.Builder(context).data(source).decoderFactory(flareMotionDecoder()).apply {
                                if (attempt > 0) {
                                    memoryCachePolicy(CachePolicy.DISABLED)
                                    diskCachePolicy(CachePolicy.DISABLED)
                                }
                            }.build()
                        }
                        if (isLong && aspect != null) {
                            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                                key(attempt) {
                                    AsyncImage(
                                        model = request,
                                        contentDescription = null,
                                        contentScale = ContentScale.FillWidth,
                                        onState = { state = it },
                                        modifier = Modifier.fillMaxWidth().aspectRatio(aspect).then(transform),
                                    )
                                }
                                Spacer(Modifier.height(bottomClearance))
                            }
                        } else {
                            key(attempt) {
                                AsyncImage(
                                    model = request,
                                    contentDescription = null,
                                    contentScale = ContentScale.Inside,
                                    onState = { state = it },
                                    modifier = Modifier.fillMaxSize().then(transform),
                                )
                            }
                        }
                    }
                    if (state is AsyncImagePainter.State.Loading || state is AsyncImagePainter.State.Empty) {
                        BusySpinner(FlareSizes.iconSizeXl, tint, strings.loading)
                    }
                }
                source != null || retryImage != null -> ImagePreviewFailed(strings) {
                    if (!refreshing) scope.launch {
                        refreshing = true
                        try {
                            context.imageLoader.memoryCache?.let { cache ->
                                cache.keys.filter { it.key == source }.forEach { cache.remove(it) }
                            }
                            if (retryImage != null) {
                                val renewed = retryImage()
                                source = flarePlayableMediaUrl(renewed?.localPath ?: renewed?.url)
                            }
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (_: Exception) {
                            source = null
                        } finally {
                            state = AsyncImagePainter.State.Empty
                            attempt++
                            refreshing = false
                        }
                    }
                }
                // An address the preview may not load: nothing to retry.
                imageSrc.isNotBlank() -> ImagePreviewFailed(strings, onRetry = null)
                else -> Icon(Icons.Outlined.BrokenImage, null, Modifier.size(FlareSizes.iconSizeXl), tint = tint.copy(alpha = FlareOpacity.muted))
            }
        }
    }
}

/**
 * A download running, where the download key was: the ring stands at the key's size, is named for what it reports
 * (downloading) and is not a key. The ring carries [progressPct], with the number inside it at the viewers' size
 * ([showPercent]); a download whose progress is not known yet (0) spins instead. The image preview, the video player
 * and the file card show the same ring, in [tint] at [ringSize].
 */
@Composable
internal fun DownloadProgressRing(
    progressPct: Int,
    tint: Color = Color.White,
    ringSize: androidx.compose.ui.unit.Dp = 40.dp,
    showPercent: Boolean = true,
) {
    val strings = flareStrings()
    val pct = progressPct.coerceIn(0, 100)
    val fraction = transferFraction(pct, downloading = true)
    Box(
        Modifier.size(FlareSizes.touchTarget).clearAndSetSemantics {
            contentDescription = strings.downloading
            progressBarRangeInfo = fraction?.let { ProgressBarRangeInfo(it.toFloat(), 0f..1f) }
                ?: ProgressBarRangeInfo.Indeterminate
        },
        contentAlignment = Alignment.Center,
    ) {
        BusySpinner(ringSize, tint, value = fraction)
        if (fraction != null && showPercent) {
            Text(
                "$pct", color = tint,
                fontSize = FlareSizes.fontSizeXs,
                modifier = Modifier.clearAndSetSemantics {},
            )
        }
    }
}

/** An image that did not load: the broken-image mark, the reason, and retry when [onRetry] can help. */
@Composable
private fun ImagePreviewFailed(strings: FlareStrings, onRetry: (() -> Unit)?) {
    val tint = flareColors().mediaOnStage
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
        Icon(Icons.Outlined.BrokenImage, null, Modifier.size(FlareSizes.iconSizeXl), tint = tint.copy(alpha = FlareOpacity.muted))
        Text(strings.imageLoadFailed, color = tint, fontSize = FlareSizes.fontSizeLg, textAlign = TextAlign.Center)
        if (onRetry != null) Button(label = strings.retry, variant = FlareButtonVariant.Secondary, size = FlareControlSize.Lg, onClick = onRetry)
    }
}

/** Screen-reader and keyboard-focus paging entry that stays invisible during touch viewing. */
@Composable
private fun AccessiblePageButton(control: FlareIconControlSpec, onClick: (() -> Unit)?) {
    var focused by remember { mutableStateOf(false) }
    val tint = flareColors().mediaOnStage
    Box(
        Modifier
            .onFocusChanged { focused = it.isFocused }
            .size(if (focused) FlareSizes.touchTarget else 1.dp)
            .graphicsLayer { alpha = if (focused) 1f else 0f }
            .navigationFocusRing()
            .semantics { contentDescription = control.label }
            .clickable(enabled = control.enabled, role = Role.Button) { onClick?.invoke() },
        contentAlignment = Alignment.Center,
    ) {
        if (focused) {
            Box(Modifier.matchParentSize().clip(CircleShape).background(tint.copy(alpha = FlareOpacity.tintStrong)))
            Icon(flareIconVector(control.icon), null, tint = tint)
        }
    }
}

/** A glyph on a translucent disc the size of the touch target. */
@Composable
private fun CircleButton(control: FlareIconControlSpec, onClick: (() -> Unit)?) {
    val tint = flareColors().mediaOnStage
    // Keep disabled paging keys named and focusable by TalkBack at the ends of the gallery.
    FlareIconControl(
        label = control.label,
        onClick = if (control.enabled) onClick else ({}),
        enabled = control.enabled,
        modifier = Modifier.navigationFocusRing().flareDimmed(if (control.enabled) 1f else FlareOpacity.disabled),
    ) {
        Box(Modifier.matchParentSize().clip(CircleShape).background(tint.copy(alpha = FlareOpacity.tintStrong)))
        Icon(flareIconVector(control.icon), null, tint = tint)
    }
}

/** The current page supplies the picture, labels, thumbnail selection and save or reveal target together. */
@Composable
internal fun ImageGalleryPreview(
    gallery: FlareTimelineGallery?,
    initial: FlareMediaPresentation.Gallery,
    onClose: () -> Unit,
    stateOf: (String?) -> FlareMediaDownloadState? = { null },
) {
    var selection by remember(initial) { mutableStateOf(initial) }
    val page = gallery?.page(selection)
    if (gallery == null || page == null) {
        LaunchedEffect(Unit) { onClose() }
        return
    }
    val state = stateOf(page.stateKey)
    val items = gallery.items
    fun select(index: Int) { selection = items[index].selection }
    val reporter = remember { FlareGalleryShowReporter() }
    SideEffect { reporter.show(page.item, gallery.show) }
    CompositionLocalProvider(LocalFlarePreviewPicture provides page.item.image) { ImagePreview(
        show = true,
        imageSrc = page.item.source,
        thumbnail = page.item.thumbnailSource,
        retryImage = gallery.retry?.let { retry -> suspend { retry(page.item) } },
        onCancelSave = state?.onCancel,
        downloading = state?.isDownloading == true,
        progressPct = state?.progressPct ?: 0,
        onClose = onClose,
        onDownload = page.onDownload,
        galleryIndex = page.index,
        galleryCount = items.size,
        onPrevious = if (page.index > 0) ({ select(page.index - 1) }) else null,
        onNext = if (page.index < items.lastIndex) ({ select(page.index + 1) }) else null,
        saved = state?.isSaved == true,
        onReveal = page.onReveal,
        author = page.item.senderName.ifBlank { null },
        footer = { MediaDownloadFeedback(state, page.onDownload) },
    ) }
}

/** The gallery page's picture, for the core's placeholder while nothing of it has loaded; null outside a gallery. */
internal val LocalFlarePreviewPicture = staticCompositionLocalOf<FlareImageContent?> { null }
