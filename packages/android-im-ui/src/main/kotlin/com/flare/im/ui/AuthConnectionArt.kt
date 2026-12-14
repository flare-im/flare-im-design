package com.flare.im.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.semantics.clearAndSetSemantics

/** Shared 320 × 200 artwork. The enclosing brand pane clips the orbits at its own edges. */
@Composable
internal fun AuthConnectionArt(modifier: Modifier) {
    val colors = flareColors()
    Canvas(modifier.aspectRatio(320f / 200f).clearAndSetSemantics {}) {
        scale(size.width / 320f, size.height / 200f, pivot = Offset.Zero) {
            orbits(colors)
            incoming(colors)
            reply(colors)
            sparkle(Offset(253f, 26f), 22f, 23f, colors.primaryText)
            sparkle(Offset(281f, 44f), 10f, 11f, colors.primaryText.copy(alpha = .48f))
        }
    }
}

private fun DrawScope.orbits(colors: FlareColors) {
    val factor = 320f * 2.07f / 700f
    val pale = colors.authOrbit.copy(alpha = 0f)
    val stroke = Brush.linearGradient(
        .02f to pale, .30f to colors.authOrbit, .78f to colors.authOrbit, 1f to pale,
        start = Offset(58.7f, -180.7f), end = Offset(-58.7f, 180.7f),
    )
    translate(160f, 116f + 380f * factor * .04f) {
        scale(factor, Offset.Zero) {
            rotate(-18f, Offset.Zero) {
                for ((rx, ry) in listOf(258f to 113f, 318f to 142f, 384f to 172f)) {
                    drawOval(stroke, Offset(-rx, -ry), Size(rx * 2, ry * 2), style = Stroke(1.2f))
                }
                drawCircle(colors.primaryText.copy(alpha = .29f), 5f, Offset(205f, -68.6f))
                drawCircle(colors.primaryText.copy(alpha = .17f), 4f, Offset(-212f, 106f))
            }
        }
    }
}

private fun DrawScope.incoming(colors: FlareColors) = rotate(-7f, Offset(117f, 84f)) {
    val bubble = Path().apply {
        moveTo(55f, 13f)
        lineTo(183f, 13f)
        quadraticTo(215f, 13f, 215f, 45f)
        lineTo(215f, 91f)
        quadraticTo(215f, 123f, 183f, 123f)
        lineTo(87f, 123f)
        lineTo(57f, 143f)
        quadraticTo(51f, 147f, 51f, 140f)
        lineTo(51f, 123f)
        quadraticTo(22f, 122f, 22f, 91f)
        lineTo(22f, 45f)
        quadraticTo(22f, 13f, 55f, 13f)
        close()
    }
    drawPath(bubble, colors.bgPrimary)
    drawPath(bubble, colors.authOrbit, style = Stroke(1.5f))
    val ink = colors.primaryText.copy(alpha = .26f)
    drawLine(ink, Offset(54f, 50f), Offset(166f, 50f), 9f, StrokeCap.Round)
    drawLine(ink, Offset(54f, 73f), Offset(126f, 73f), 9f, StrokeCap.Round)
}

private fun DrawScope.reply(colors: FlareColors) = rotate(6f, Offset(211f, 132f)) {
    val bubble = Path().apply {
        moveTo(151f, 75f)
        lineTo(260f, 75f)
        quadraticTo(291f, 75f, 291f, 106f)
        lineTo(291f, 139f)
        quadraticTo(291f, 170f, 264f, 170f)
        lineTo(264f, 188f)
        quadraticTo(264f, 195f, 257f, 191f)
        lineTo(224f, 170f)
        lineTo(151f, 170f)
        quadraticTo(120f, 170f, 120f, 139f)
        lineTo(120f, 106f)
        quadraticTo(120f, 75f, 151f, 75f)
        close()
    }
    drawPath(bubble, colors.primary)
    for (x in listOf(174f, 205f, 236f)) drawCircle(Color.White, 7f, Offset(x, 122f))
}

private fun DrawScope.sparkle(center: Offset, width: Float, height: Float, ink: Color) {
    val x = center.x
    val y = center.y
    val r = width / 11f
    drawPath(Path().apply {
        moveTo(x, y - height)
        quadraticTo(x + r, y - r, x + width, y)
        quadraticTo(x + r, y + r, x, y + height)
        quadraticTo(x - r, y + r, x - width, y)
        quadraticTo(x - r, y - r, x, y - height)
        close()
    }, ink)
}
