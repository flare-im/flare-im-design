package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Velocity
import androidx.compose.ui.unit.dp

/** Accumulate only a finger's downward movement left over after the child reaches the top. */
internal class PullRefreshGesture(private val threshold: Float, private val onRefresh: () -> Unit) : NestedScrollConnection {
    private var distance by mutableFloatStateOf(0f)
    val progress: Float get() = (distance / threshold).coerceAtMost(1f)

    override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource): Offset {
        if (source != NestedScrollSource.UserInput || available.y <= 0f) return Offset.Zero
        distance += available.y
        return Offset(0f, available.y)
    }

    override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
        if (source != NestedScrollSource.UserInput || available.y >= 0f || distance == 0f) return Offset.Zero
        val retract = available.y.coerceAtLeast(-distance)
        distance += retract
        return Offset(0f, retract)
    }

    override suspend fun onPreFling(available: Velocity): Velocity {
        if (distance == 0f) return Velocity.Zero
        val ready = distance >= threshold
        distance = 0f
        if (ready) onRefresh()
        return Velocity(0f, available.y.coerceAtLeast(0f))
    }
}

/** The host owns the read. Its indicator never replaces the list or takes focus from a row. */
@Composable
internal fun PullRefresh(
    refreshing: Boolean,
    onRefresh: (() -> Unit)?,
    content: @Composable () -> Unit,
) {
    val enabled = !refreshing && onRefresh != null
    val refresh by rememberUpdatedState(onRefresh.takeIf { enabled })
    val threshold = with(LocalDensity.current) { FlareSizes.touchTarget.toPx() }
    val gesture = remember(enabled, threshold) {
        if (enabled) PullRefreshGesture(threshold) { refresh?.invoke() } else null
    }
    Box(Modifier.fillMaxSize().clipToBounds().then(if (gesture == null) Modifier else Modifier.nestedScroll(gesture))) {
        content()
        val progress = if (refreshing) 1f else gesture?.progress ?: 0f
        if (progress > 0f) PullRefreshIndicator(refreshing, progress, Modifier.align(Alignment.TopCenter))
    }
}

@Composable
private fun PullRefreshIndicator(refreshing: Boolean, progress: Float, modifier: Modifier) {
    val colors = flareColors()
    val strings = flareStrings()
    val label = when {
        refreshing -> strings.listRefreshRefreshing
        progress >= 1f -> strings.listRefreshRelease
        else -> strings.listRefreshPull
    }
    Box(
        modifier.graphicsLayer {
            translationY = (progress - 1f) * size.height
            alpha = progress
        }.padding(top = FlareSizes.spacingSm).size(FlareSizes.controlHeightMd)
            .background(colors.bgElevated, CircleShape)
            .border(1.dp, colors.borderSecondary, CircleShape)
            .semantics {
                liveRegion = LiveRegionMode.Polite
                contentDescription = label
            },
        contentAlignment = Alignment.Center,
    ) {
        if (refreshing) BusySpinner(FlareSizes.iconSizeMd, colors.primary)
        else FlareIcon("refresh", size = FlareSizes.iconSizeMd, tint = colors.primary)
    }
}
