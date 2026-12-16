package com.flare.im.ui

import android.graphics.Bitmap
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.IntSize
import coil.compose.AsyncImage
import coil.memory.MemoryCache
import coil.request.ImageRequest
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sign

/*
 * How a message picture loads: the frame it reserves before it loads (`spec/image-frame-vectors.json`), its blurhash
 * placeholder (`spec/blurhash-vectors.json`), and the last frame it drew, kept while a new source loads. The rules are
 * shared with the other three kits.
 */

/** The height a picture [frameWidth] wide reserves: its own aspect kept between 48 and square, else 4:3. */
internal fun flareImageFrameHeight(frameWidth: Double, width: Double?, height: Double?): Double =
    if (width != null && height != null && width > 0 && height > 0) minOf(frameWidth, maxOf(48.0, frameWidth * height / width))
    else frameWidth * 3 / 4

/** The gallery positions whose full size starts loading beside the one shown: the one before and the one after. */
internal fun flareGalleryPrefetch(count: Int, index: Int): List<Int> = listOf(index - 1, index + 1).filter { it in 0 until count }

private const val BASE83 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz#\$%*+,-.:;=?@[]^_{|}~"

private fun decode83(text: String): Int {
    var value = 0
    for (char in text) {
        val digit = BASE83.indexOf(char)
        if (digit < 0) return -1
        value = value * 83 + digit
    }
    return value
}

private fun toLinear(value: Int): Double {
    val v = value / 255.0
    return if (v <= 0.04045) v / 12.92 else ((v + 0.055) / 1.055).pow(2.4)
}

private fun toSrgb(value: Double): Int {
    val v = value.coerceIn(0.0, 1.0)
    return ((if (v <= 0.0031308) v * 12.92 else 1.055 * v.pow(1 / 2.4) - 0.055) * 255 + 0.5).toInt()
}

/** Opaque ARGB pixels, row by row, of [hash] drawn at [width] × [height]; null when it is not a valid blurhash. */
internal fun flareDecodeBlurhash(hash: String, width: Int, height: Int, punch: Double = 1.0): IntArray? {
    if (hash.length < 6) return null
    val sizeFlag = decode83(hash.substring(0, 1))
    val quantised = decode83(hash.substring(1, 2))
    if (sizeFlag < 0 || quantised < 0) return null
    val numY = sizeFlag / 9 + 1
    val numX = sizeFlag % 9 + 1
    if (hash.length != 4 + 2 * numX * numY) return null
    val maximum = (quantised + 1) / 166.0
    val colors = ArrayList<DoubleArray>(numX * numY)
    for (i in 0 until numX * numY) {
        val value = if (i == 0) decode83(hash.substring(2, 6)) else decode83(hash.substring(4 + i * 2, 6 + i * 2))
        if (value < 0) return null
        colors += if (i == 0) {
            doubleArrayOf(toLinear(value shr 16), toLinear((value shr 8) and 255), toLinear(value and 255))
        } else {
            fun component(q: Int): Double { val v = (q - 9) / 9.0; return sign(v) * abs(v).pow(2.0) * maximum * punch }
            doubleArrayOf(component(value / 361), component(value / 19 % 19), component(value % 19))
        }
    }
    return IntArray(width * height) { at ->
        val x = at % width
        val y = at / width
        var r = 0.0
        var g = 0.0
        var b = 0.0
        for (j in 0 until numY) for (i in 0 until numX) {
            val basis = cos(PI * x * i / width) * cos(PI * y * j / height)
            val color = colors[i + j * numX]
            r += color[0] * basis
            g += color[1] * basis
            b += color[2] * basis
        }
        (0xFF shl 24) or (toSrgb(r) shl 16) or (toSrgb(g) shl 8) or toSrgb(b)
    }
}

/** Placeholders by hash, made on first use and remembered, an invalid hash included; the least recent goes past [limit]. */
internal class FlareBlurhashMemo<T : Any>(private val limit: Int, private val make: (String) -> T?) {
    private object Invalid
    private val entries = object : LinkedHashMap<String, Any>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Any>?) = size > limit
    }

    @Suppress("UNCHECKED_CAST")
    @Synchronized
    operator fun get(hash: String): T? {
        entries[hash]?.let { return if (it === Invalid) null else it as T }
        val made = make(hash)
        entries[hash] = made ?: Invalid
        return made
    }
}

/** The side every kit decodes a placeholder at before stretching it over the frame. */
private const val BlurhashSize = 32

private val blurhashImages = FlareBlurhashMemo(256) { hash ->
    flareDecodeBlurhash(hash, BlurhashSize, BlurhashSize)
        ?.let { Bitmap.createBitmap(it, BlurhashSize, BlurhashSize, Bitmap.Config.ARGB_8888).asImageBitmap() }
}

/** The placeholder for [hash], decoded once; null without a valid hash. */
internal fun flareBlurhashImage(hash: String?): ImageBitmap? = hash?.trim()?.takeIf { it.isNotEmpty() }?.let { blurhashImages[it] }

/** Draws [image] stretched behind the content; the picture covers it once it has loaded. */
internal fun Modifier.blurhashBehind(image: ImageBitmap?): Modifier =
    if (image == null) this else drawBehind { drawImage(image, dstSize = IntSize(size.width.roundToInt(), size.height.roundToInt())) }

/** A placeholder painted at a picture's own aspect ([intrinsicSize]), for a viewer that fits the picture. */
internal class FlareStretchedPainter(private val image: ImageBitmap, override val intrinsicSize: Size) : Painter() {
    override fun DrawScope.onDraw() = drawImage(image, dstSize = IntSize(size.width.roundToInt(), size.height.roundToInt()))
}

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
 * A message picture: [model] ([flarePictureModel]) over its [blurhash], keeping the last frame it drew while a new
 * source loads. Coil sizes the request from the layout, so it decodes at the frame's size.
 */
@Composable
internal fun FlarePicture(
    model: Any?,
    blurhash: String?,
    modifier: Modifier,
    contentDescription: String? = null,
    contentScale: ContentScale = ContentScale.Crop,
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
        modifier = modifier.blurhashBehind(flareBlurhashImage(blurhash)),
        contentScale = contentScale,
        onSuccess = { retained.shown(it.result.memoryCacheKey) },
        onError = { onError?.invoke() },
    )
}
