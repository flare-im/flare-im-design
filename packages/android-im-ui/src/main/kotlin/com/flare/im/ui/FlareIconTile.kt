package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp

/** Semantic pairs stay together across themes. The surrounding row or key owns the hit area. */
enum class FlareTileTone { Green, Blue, Amber, Orange, Red, Violet }

internal fun flareTileTone(icon: String): FlareTileTone = when (icon) {
    "wallet", "people", "image", "images" -> FlareTileTone.Green
    "person-add", "multi-select", "admin", "camera", "chart", "poll", "task", "check" -> FlareTileTone.Blue
    "tag", "tags", "locate", "folder", "file" -> FlareTileTone.Amber
    "calendar" -> FlareTileTone.Orange
    "gift", "location", "red-packet" -> FlareTileTone.Red
    else -> FlareTileTone.Violet
}

internal fun FlareColors.tileColors(tone: FlareTileTone) = when (tone) {
    FlareTileTone.Green -> tileGreenBackground to tileGreenForeground
    FlareTileTone.Blue -> tileBlueBackground to tileBlueForeground
    FlareTileTone.Amber -> tileAmberBackground to tileAmberForeground
    FlareTileTone.Orange -> tileOrangeBackground to tileOrangeForeground
    FlareTileTone.Red -> tileRedBackground to tileRedForeground
    FlareTileTone.Violet -> tileVioletBackground to tileVioletForeground
}

@Composable
fun FlareIconTile(
    icon: String,
    tone: FlareTileTone = flareTileTone(icon),
    size: Dp = FlareSizes.componentIconTileSize,
    glyphSize: Dp = FlareSizes.iconSizeMd,
) {
    val (background, foreground) = flareColors().tileColors(tone)
    val radius = if (size == FlareSizes.componentQuickTileSize) FlareSizes.radiusXl else FlareSizes.radiusLg
    Box(Modifier.size(size).background(background, RoundedCornerShape(radius)), contentAlignment = Alignment.Center) {
        FlareIcon(icon, size = glyphSize, tint = foreground)
    }
}
