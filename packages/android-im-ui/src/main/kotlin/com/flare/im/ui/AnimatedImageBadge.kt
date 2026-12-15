package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics

internal fun imageMotionLabel(alt: String?, animated: Boolean, strings: FlareStrings): String? =
    if (animated) listOfNotNull(alt?.takeIf { it.isNotBlank() }, strings.imageAnimated).joinToString(" · ") else alt

@Composable
internal fun BoxScope.AnimatedImageBadge() {
    val colors = flareColors()
    Text(flareStrings().imageAnimated, color = colors.mediaOnStage, fontSize = FlareSizes.fontSizeXs,
        modifier = Modifier.align(Alignment.BottomEnd).padding(FlareSizes.spacing2xs)
            .background(colors.mediaStage, RoundedCornerShape(FlareSizes.radiusSm))
            .padding(horizontal = FlareSizes.spacing2xs).clearAndSetSemantics {})
}
