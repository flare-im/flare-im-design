package com.flare.im.ui

import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt

internal val messageMenuShadowRoom = 30.dp

internal fun messageMenuShadowLayers(shadows: FlareShadows): List<FlareShadowLayer> {
    val ink = shadows.lg.first().color
    if (shadows == FlareShadows.Dark) return shadows.lg
    return listOf(
        FlareShadowLayer(ink.copy(alpha = 0.09f), Offset(0f, 6f), 24.dp),
        FlareShadowLayer(ink.copy(alpha = 0.04f), Offset(0f, 1f), 4.dp),
    )
}

/** Cache the two lobes together at 1 px/dp. The popup itself contributes no elevation. */
internal fun Modifier.messageMenuShadow(shadows: FlareShadows) =
    roundedSurfaceShadow(messageMenuShadowLayers(shadows), FlareSizes.radiusCard, messageMenuShadowRoom)

/** Layer offsets are in logical units. Rasterize once at 1 px/dp and reuse while the surface is stable. */
internal fun Modifier.roundedSurfaceShadow(layers: List<FlareShadowLayer>, corner: Dp, outset: Dp) = drawWithCache {
    val room = outset.value
    val width = size.width / density
    val height = size.height / density
    val mask = ImageBitmap((width + 2 * room).roundToInt(), (height + 2 * room).roundToInt())
    val canvas = Canvas(mask.asAndroidBitmap())
    val radius = corner.value
    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    for (layer in layers) {
        paint.color = layer.color.toArgb()
        paint.maskFilter = BlurMaskFilter(layer.blur.value, BlurMaskFilter.Blur.NORMAL)
        val x = room + layer.offset.x
        val y = room + layer.offset.y
        canvas.drawRoundRect(x, y, x + width, y + height, radius, radius, paint)
    }
    val pad = outset.roundToPx()
    val target = IntSize(size.width.roundToInt() + 2 * pad, size.height.roundToInt() + 2 * pad)
    onDrawBehind { drawImage(mask, dstOffset = IntOffset(-pad, -pad), dstSize = target) }
}
