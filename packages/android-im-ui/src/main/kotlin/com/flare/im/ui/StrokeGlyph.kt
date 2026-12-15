package com.flare.im.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathBuilder
import androidx.compose.ui.graphics.vector.path
import androidx.compose.ui.unit.dp

/** The vector viewport scales the stroke and the geometry together. Icon supplies the tint. */
internal fun strokeGlyph(name: String, geometry: PathBuilder.() -> Unit): ImageVector {
    val grid = FlareGlyphs.grid
    return ImageVector.Builder(name, grid.dp, grid.dp, grid, grid, autoMirror = name == "back" || name == "send")
        .path(
            stroke = SolidColor(Color.Black),
            strokeLineWidth = FlareGlyphs.stroke,
            strokeLineCap = StrokeCap.Round,
            strokeLineJoin = StrokeJoin.Round,
        ) { geometry() }
        .build()
}
