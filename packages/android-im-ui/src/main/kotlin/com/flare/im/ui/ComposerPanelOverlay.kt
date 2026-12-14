package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

/** One per trigger. Touch dismissal can return focus to the button even in touch mode. */
internal class ComposerPanelAnchor {
    val focus = FocusRequester()

    fun modifier(enabled: Boolean) = Modifier.focusRequester(focus)
        .focusProperties { canFocus = enabled }
}

/** Both panels follow the whole composer, including its multi-line or expanded form. */
internal fun Density.composerPanelBounds(
    composer: IntRect,
    safe: IntRect,
    emoji: Boolean,
    direction: LayoutDirection,
): IntRect {
    val left = maxOf(safe.left, composer.left)
    val right = minOf(safe.right, composer.right).coerceAtLeast(left)
    val endInset = if (emoji) minOf(76.dp.roundToPx(), composer.width / 20) else FlareSizes.spacing2sm.roundToPx()
    val inset = minOf(endInset, (right - left) / 2)
    val width = if (emoji) FlareSizes.componentEmojiPanelWidth else FlareSizes.componentComposerPanelWidth
    val panelWidth = minOf(width.roundToPx(), right - left - 2 * inset)
    val panelLeft = if (direction == LayoutDirection.Ltr) right - inset - panelWidth else left + inset
    val bottom = (composer.top - FlareSizes.spacing2xs.roundToPx()).coerceIn(safe.top, safe.bottom)
    return IntRect(panelLeft, safe.top, panelLeft + panelWidth, bottom)
}

/** The dialog owns outside taps, Escape, back and focus. It contributes no height to the timeline. */
@Composable
internal fun ComposerPanelOverlay(
    composer: IntRect,
    emoji: Boolean,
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
        val shape = RoundedCornerShape(if (emoji) 15.dp else FlareSizes.radiusXl)
        Layout(
            modifier = Modifier.fillMaxSize(),
            content = {
                Box(
                    Modifier.shadow(flareShadowElevation(flareShadows().md), shape)
                        .background(flareColors().bgPrimary, shape).clip(shape)
                        .border(1.dp, flareColors().borderPrimary, shape)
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
            val area = composerPanelBounds(composer, safe, emoji, layoutDirection)
            val card = children.single().measure(
                Constraints(minWidth = area.width, maxWidth = area.width, maxHeight = area.height),
            )
            layout(constraints.maxWidth, constraints.maxHeight) {
                card.place(area.left, area.bottom - card.height)
            }
        }
    }
}
