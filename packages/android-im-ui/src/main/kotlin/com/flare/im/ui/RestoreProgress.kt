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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** A waiting page with no action. The host supplies the current phase, never a ticking countdown. */
@Composable
fun RestoreProgress(product: String, status: String) {
    val colors = flareColors()
    val logoSize = FlareSizes.componentRestoreLogoSize
    val orb = 74.dp
    val logoPx = with(LocalDensity.current) { orb.roundToPx() }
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
            ) {
                Box(Modifier.size(orb).clearAndSetSemantics { }, contentAlignment = Alignment.Center) { FlareBrandLogo(size = logoSize) }
                Text(product, Modifier.padding(top = 14.dp, bottom = 24.dp), fontSize = 21.sp, letterSpacing = (-0.45).sp, fontWeight = FontWeight.SemiBold, color = colors.textPrimary)
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                ) {
                    BusySpinner(FlareSizes.iconSizeMd, colors.primary, track = colors.bgSelected)
                    Text(
                        status,
                        modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                        color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd,
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
    }
}
