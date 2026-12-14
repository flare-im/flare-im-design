package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

internal data class GlobalSearchPlacement(val start: Dp, val top: Dp, val width: Dp, val height: Dp)

internal fun globalSearchPlacement(width: Dp, height: Dp): GlobalSearchPlacement {
    val margin = FlareSizes.spacingSm
    val start = FlareSizes.navigationRailWidth + margin
    val top = minOf(62.dp, height * .08f)
    // Keep the quick-access heading visible after six recent chats. Only the available
    // space above the keyboard or bottom edge can shorten the panel.
    return GlobalSearchPlacement(
        start, top,
        minOf(FlareSizes.componentGlobalSearchPanelWidth, width - start - margin).coerceAtLeast(0.dp),
        minOf(504.dp, height - top - margin).coerceAtLeast(0.dp),
    )
}

/** Rail-anchored search. Outside taps dismiss the panel without dimming the workspace behind it. */
@Composable
fun GlobalSearchOverlay(
    title: String,
    onClosing: () -> Unit,
    onClose: () -> Unit,
    content: @Composable () -> Unit,
) {
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusXl)
    val depth = flareShadowElevation(flareShadows().xl)
    FlareOverlayScaffold(
        kind = FlareOverlaySurfaceKind.Modal,
        onClosing = onClosing, onClose = onClose,
        dismissible = true, scrim = Color.Transparent, scrimLabel = null,
        contentAlignment = Alignment.TopStart,
        enter = flareReducedEnter, exit = flareReducedExit,
        boundsModifier = Modifier.safeDrawingPadding(),
    ) { _, bounds ->
        val placement = globalSearchPlacement(bounds.width, bounds.height)
        Box(
            Modifier.padding(start = placement.start, top = placement.top)
                .width(placement.width).height(placement.height)
                .shadow(depth, shape, clip = false)
                .clip(shape).background(colors.bgPrimary)
                .border(1.dp, colors.borderPrimary, shape).padding(1.dp)
                .pointerInput(Unit) { detectTapGestures {} }
                .semantics { paneTitle = title },
        ) { content() }
    }
}
