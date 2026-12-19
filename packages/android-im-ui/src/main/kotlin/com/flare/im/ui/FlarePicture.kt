package com.flare.im.ui

import android.graphics.BitmapFactory
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.IntSize
import coil.compose.AsyncImage
import coil.memory.MemoryCache
import coil.request.ImageRequest
import java.util.Base64
import kotlin.math.roundToInt

/*
 * How a message picture loads: the frame it reserves before it loads (`spec/image-frame-vectors.json`), the
 * placeholder the core made for it, and the last frame it drew, kept while a new source loads. The rules are shared
 * with the other three kits; what to fetch and when stays in the core.
 */

internal const val FLARE_IMAGE_FRAME_MAX_WIDTH = 290.0
internal const val FLARE_IMAGE_FRAME_MAX_HEIGHT = 340.0
internal const val FLARE_IMAGE_FRAME_MIN_WIDTH = 96.0
internal const val FLARE_IMAGE_FRAME_MIN_HEIGHT = 48.0

internal data class FlareImageFrame(
    val width: Double,
    val height: Double,
    val tallCropped: Boolean,
)

/**
 * The proportional frame a timeline picture reserves before it loads (`spec/image-frame-vectors.json`).
 * Portrait screenshots scale up to [maxHeight] (340) without cropping; only ultra-tall stitched images narrower
 * than [minWidth] (96) clamp to [minWidth] × [maxHeight] and align to the top edge (`tallCropped = true`).
 */
internal fun flareImageFrameSize(
    maxWidth: Double,
    width: Double?,
    height: Double?,
    maxHeight: Double = FLARE_IMAGE_FRAME_MAX_HEIGHT,
    minWidth: Double = FLARE_IMAGE_FRAME_MIN_WIDTH,
    minHeight: Double = FLARE_IMAGE_FRAME_MIN_HEIGHT,
): FlareImageFrame {
    if (maxWidth <= 0.0) return FlareImageFrame(0.0, 0.0, false)
    if (maxWidth < minHeight) return FlareImageFrame(maxWidth, maxWidth, false)
    if (width == null || height == null || width <= 0.0 || height <= 0.0) {
        return FlareImageFrame(maxWidth, minOf(maxHeight, maxWidth * 3.0 / 4.0), false)
    }
    val idealHeight = maxWidth * height / width
    if (idealHeight <= maxHeight) {
        return FlareImageFrame(maxWidth, maxOf(minHeight, idealHeight), false)
    }
    val floorWidth = minOf(minWidth, maxWidth)
    val scaledWidth = maxHeight * width / height
    if (scaledWidth >= floorWidth) {
        return FlareImageFrame(scaledWidth, maxHeight, false)
    }
    return FlareImageFrame(floorWidth, maxHeight, true)
}

/** The height a picture [frameWidth] wide reserves (`spec/image-frame-vectors.json`). */
internal fun flareImageFrameHeight(frameWidth: Double, width: Double?, height: Double?): Double =
    flareImageFrameSize(frameWidth, width, height).height

/** The image bytes of a `data:image/…;base64,…` placeholder; null for anything else or malformed base64. */
internal fun flarePlaceholderBytes(dataUrl: String): ByteArray? {
    val comma = dataUrl.indexOf(',')
    if (comma < 0 || !dataUrl.startsWith("data:image/") || !dataUrl.substring(0, comma).endsWith(";base64")) return null
    return runCatching { Base64.getDecoder().decode(dataUrl.substring(comma + 1).trim()) }.getOrNull()?.takeIf { it.isNotEmpty() }
}

/** Values by key, made on first use and remembered, a failed one included; the least recent goes past [limit]. */
internal class FlareBoundedMemo<T : Any>(private val limit: Int, private val make: (String) -> T?) {
    private object Failed
    private val entries = object : LinkedHashMap<String, Any>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Any>?) = size > limit
    }

    @Suppress("UNCHECKED_CAST")
    @Synchronized
    operator fun get(key: String): T? {
        entries[key]?.let { return if (it === Failed) null else it as T }
        val made = make(key)
        entries[key] = made ?: Failed
        return made
    }
}

private val placeholderImages = FlareBoundedMemo(128) { dataUrl ->
    flarePlaceholderBytes(dataUrl)?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }?.asImageBitmap()
}

/** The core's placeholder for a picture ([FlareImageContent.placeholderDataUrl]), decoded once; null without one. */
internal fun flarePlaceholderImage(dataUrl: String?): ImageBitmap? =
    dataUrl?.trim()?.takeIf { it.isNotEmpty() }?.let { placeholderImages[it] }

/** Draws [image] stretched (filtered) behind the content; the picture covers it once it has loaded. */
internal fun Modifier.placeholderBehind(image: ImageBitmap?): Modifier =
    if (image == null) this else drawBehind { drawImage(image, dstSize = IntSize(size.width.roundToInt(), size.height.roundToInt())) }

/**
 * The memory-cache key of the last picture a slot drew. A new source asks for it as its placeholder, so the old frame
 * stays until the new one loads; a result kept out of the memory cache leaves the previous key.
 */
internal class FlarePictureRetention {
    var key: MemoryCache.Key? = null
        private set

    fun shown(key: MemoryCache.Key?) {
        if (key != null) this.key = key
    }
}

/**
 * A message picture: [model] ([flarePictureModel]) over the core's [placeholder] data URL, keeping the last frame it
 * drew while a new source loads. Coil sizes the request from the layout, so it decodes at the frame's size.
 */
@Composable
internal fun FlarePicture(
    model: Any?,
    placeholder: String?,
    modifier: Modifier,
    contentDescription: String? = null,
    contentScale: ContentScale = ContentScale.Crop,
    alignment: Alignment = Alignment.Center,
    onError: (() -> Unit)? = null,
) {
    val context = LocalContext.current
    val retained = remember { FlarePictureRetention() }
    val request = remember(model) {
        ImageRequest.Builder(context).data(model).placeholderMemoryCacheKey(retained.key).build()
    }
    AsyncImage(
        model = request,
        contentDescription = contentDescription,
        modifier = modifier.placeholderBehind(flarePlaceholderImage(placeholder)),
        contentScale = contentScale,
        alignment = alignment,
        onSuccess = { retained.shown(it.result.memoryCacheKey) },
        onError = { onError?.invoke() },
    )
}
