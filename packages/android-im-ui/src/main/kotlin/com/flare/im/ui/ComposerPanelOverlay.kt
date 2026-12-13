package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.roundToIntRect

/** One per trigger. Touch dismissal can return focus to the button even in touch mode. */
internal class ComposerPanelAnchor {
    val focus = FocusRequester()
    var bounds by mutableStateOf(IntRect.Zero)
        private set

    fun modifier(enabled: Boolean) = Modifier.focusRequester(focus)
        .focusProperties { canFocus = enabled }
        .onGloballyPositioned { bounds = it.boundsInWindow().roundToIntRect() }
}

/** The visible card fits inside the safe window and touches the top of its own trigger. */
internal fun composerPanelBounds(anchor: IntRect, safe: IntRect, width: Int, height: Int): IntRect {
    val w = width.coerceAtMost(safe.width)
    val bottom = anchor.top.coerceIn(safe.top, safe.bottom)
    val left = (anchor.center.x - w / 2).coerceIn(safe.left, safe.right - w)
    return IntRect(left, (bottom - height).coerceAtLeast(safe.top), left + w, bottom)
}

/** The dialog owns outside taps, Escape, back and focus. It contributes no height to the timeline. */
@Composable
internal fun ComposerPanelOverlay(
    anchor: ComposerPanelAnchor,
    width: Dp,
    label: String,
    onDismiss: () -> Unit,
    content: @Composable () -> Unit,
) {
    FlareOverlayScaffold(
        kind = FlareOverlaySurfaceKind.Modal,
        onClose = onDismiss,
        dismissible = true,
        scrim = Color.Transparent,
        scrimLabel = flareStrings().close,
        contentAlignment = Alignment.TopStart,
        enter = flareReducedEnter,
        exit = flareReducedExit,
    ) { _, _ ->
        val insets = WindowInsets.safeDrawing
        val shape = RoundedCornerShape(FlareSizes.radiusLg)
        Layout(
            modifier = Modifier.fillMaxSize(),
            content = {
                Box(
                    Modifier.shadow(flareShadowElevation(flareShadows().lg), shape)
                        .background(flareColors().bgElevated, shape).clip(shape)
                        .pointerInput(Unit) { detectTapGestures {} }
                        .semantics { paneTitle = label },
                ) { content() }
            },
        ) { children, constraints ->
            val left = insets.getLeft(this, layoutDirection)
            val top = insets.getTop(this)
            val safe = IntRect(
                left, top,
                (constraints.maxWidth - insets.getRight(this, layoutDirection)).coerceAtLeast(left),
                (constraints.maxHeight - insets.getBottom(this)).coerceAtLeast(top),
            )
            val area = composerPanelBounds(anchor.bounds, safe, width.roundToPx(), safe.height)
            val card = children.single().measure(
                Constraints(minWidth = area.width, maxWidth = area.width, maxHeight = area.height),
            )
            layout(constraints.maxWidth, constraints.maxHeight) {
                card.place(area.left, area.bottom - card.height)
            }
        }
    }
}
