package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow

/** A waiting page with no action. The host supplies the current phase, never a ticking countdown. */
@Composable
fun RestoreProgress(product: String, status: String) {
    val colors = flareColors()
    val logoSize = FlareSizes.componentRestoreLogoSize
    val logoPx = with(LocalDensity.current) { logoSize.roundToPx() }
    FlareScreen(surface = FlareScreenSurface.Surface, scroll = false) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            // Keep the system icon's centre when there is room. Lift the group in short windows.
            val anchor = Alignment.Vertical { size, space ->
                minOf((space - logoPx) / 2, space - size).coerceAtLeast(0)
            }
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).heightIn(min = maxHeight)
                    .wrapContentHeight(anchor).padding(horizontal = FlareSizes.spacingLg),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
            ) {
                Box(Modifier.clearAndSetSemantics { }) { FlareBrandLogo(size = logoSize) }
                Text(product, fontSize = FlareSizes.fontSize4xl, fontWeight = FontWeight.SemiBold, color = colors.textPrimary)
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                ) {
                    BusySpinner(FlareSizes.iconSizeSm, colors.primary)
                    Text(
                        status,
                        modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                        color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
    }
}
