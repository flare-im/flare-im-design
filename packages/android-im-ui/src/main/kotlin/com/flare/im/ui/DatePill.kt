package com.flare.im.ui

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign

/** A plain day label between dated messages. */
@Composable
fun DatePill(label: String) {
    val caption = FlareTextRoles.Caption
    Text(
        label, modifier = Modifier.fillMaxWidth().padding(vertical = FlareSizes.spacingXs),
        textAlign = TextAlign.Center, color = flareColors().messageMetaForeground,
        fontSize = caption.fontSize, fontWeight = caption.fontWeight, lineHeight = caption.fontSize * caption.lineHeight,
    )
}
