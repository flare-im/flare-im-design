package com.flare.im.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.findRootCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.roundToIntRect
import androidx.compose.ui.unit.toOffset
import androidx.compose.ui.window.PopupPositionProvider

/**
 * The ＋ launcher. Tap to open, or slide from the same button to select on release. The
 * trigger and anchored menu share [label] with TalkBack. [items] retain ActionMenu grouping.
 */
@Composable
fun QuickMenu(items: List<FlareActionItem>, label: String, onSelect: (String) -> Unit) {
    var expanded by remember { mutableStateOf(false) }
    QuickMenu(items, label, rail = false, expanded, { expanded = it }, onSelect)
}

/** The navigation rail can also be opened by the shell's keyboard shortcut. */
@Composable
internal fun QuickMenu(
    items: List<FlareActionItem>,
    label: String,
    rail: Boolean,
    expanded: Boolean,
    onExpandedChange: (Boolean) -> Unit,
    onSelect: (String) -> Unit,
) {
    val trigger = remember { FocusRequester() }
    val slide = remember { QuickMenuSlide() }
    val change by rememberUpdatedState(onExpandedChange)
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    var anchor by remember { mutableStateOf(IntRect.Zero) }
    var window by remember { mutableStateOf(IntRect.Zero) }
    val available = items.any { it.visible }
    LaunchedEffect(expanded, available) {
        if (!expanded || !available) slide.clear()
        if (expanded && !available) change(false)
        if (expanded && available && !slide.tracking) trigger.requestFocus()
    }
    if (!available) return
    fun close() {
        slide.clear()
        change(false)
        trigger.requestFocus()
    }
    Box(
        Modifier.size(FlareSizes.touchTarget).focusRequester(trigger).navigationFocusRing()
            .onGloballyPositioned {
                anchor = it.boundsInWindow().roundToIntRect()
                window = it.findRootCoordinates().boundsInWindow().roundToIntRect()
            }
            .quickMenuSlide(slide, rail, rtl, { anchor.topLeft.toOffset() }) { change(it) },
    ) {
        NewActionButton(label, expanded, rail) { if (expanded) close() else change(true) }
        if (expanded && !anchor.isEmpty) {
            QuickMenuPopup(items, label, rail, slide, anchor, window, ::close, onSelect)
        }
    }
}

/** Bounds apply to the opaque card. Only the transparent room for its shadow may cross the edge. */
internal class QuickMenuPosition(
    val safe: IntRect,
    private val rail: Boolean,
    private val gap: IntOffset,
    private val shadow: Int,
    private val slide: QuickMenuSlide,
) : PopupPositionProvider {
    fun maxHeight(anchor: IntRect) =
        if (rail) safe.height else (safe.bottom - maxOf(safe.top, anchor.bottom + gap.y)).coerceAtLeast(0)

    override fun calculatePosition(
        anchorBounds: IntRect,
        windowSize: IntSize,
        layoutDirection: LayoutDirection,
        popupContentSize: IntSize,
    ): IntOffset {
        val width = popupContentSize.width - 2 * shadow
        val height = popupContentSize.height - 2 * shadow
        val rtl = layoutDirection == LayoutDirection.Rtl
        val left = when {
            rail && rtl -> anchorBounds.left - gap.x - width
            rail -> anchorBounds.right + gap.x
            rtl -> anchorBounds.left
            else -> anchorBounds.right - width
        }
        val top = (if (rail) anchorBounds.top else anchorBounds.bottom) + gap.y
        val x = left.coerceIn(safe.left, maxOf(safe.left, safe.right - width))
        val y = top.coerceIn(safe.top, maxOf(safe.top, safe.bottom - height))
        return IntOffset(x - shadow, y - shadow).also { slide.origin = it }
    }
}

private fun Density.safeMenuBounds(window: IntRect, insets: WindowInsets, direction: LayoutDirection): IntRect {
    val margin = FlareSizes.spacingSm.roundToPx()
    return IntRect(
        window.left + insets.getLeft(this, direction) + margin,
        window.top + insets.getTop(this) + margin,
        window.right - insets.getRight(this, direction) - margin,
        window.bottom - insets.getBottom(this) - margin,
    )
}

@Composable
private fun QuickMenuPopup(
    items: List<FlareActionItem>,
    label: String,
    rail: Boolean,
    slide: QuickMenuSlide,
    anchor: IntRect,
    window: IntRect,
    onDismiss: () -> Unit,
    onSelect: (String) -> Unit,
) {
    val density = LocalDensity.current
    val direction = LocalLayoutDirection.current
    val depth = flareShadowElevation(flareShadows().lg)
    val safe = density.safeMenuBounds(window, WindowInsets.safeDrawing, direction)
    val position = remember(safe, rail, density, depth) {
        val gap = if (rail) density.railMenuOffset(FlareSizes.spacingXs)
        else IntOffset(0, with(density) { FlareSizes.spacingXs.roundToPx() })
        QuickMenuPosition(safe, rail, gap, with(density) { depth.roundToPx() }, slide)
    }
    val maxHeight = position.maxHeight(anchor)
    if (safe.isEmpty || maxHeight == 0) {
        LaunchedEffect(Unit) { onDismiss() }
        return
    }
    val target = slide.target(items)
    if (slide.ready(items)) {
        LaunchedEffect(Unit) {
            if (target == null) onDismiss() else chooseActionMenuItem(target, onDismiss, onSelect)
        }
    }
    val animated = !slide.tracking && !flareReducedMotion()
    val input = LocalInputModeManager.current
    AnchoredMenuPopup(position, onDismiss, clippingEnabled = false, focusable = !slide.tracking) {
        val shown = remember(animated) { Animatable(if (animated) 0f else 1f) }
        LaunchedEffect(animated) {
            if (animated) shown.animateTo(1f, tween(140, easing = CubicBezierEasing(.2f, .7f, .2f, 1f)))
        }
        // Popup creates a separate Compose root. Keep host overrides for direction, text scale and input.
        CompositionLocalProvider(
            LocalLayoutDirection provides direction, LocalDensity provides density, LocalInputModeManager provides input,
        ) {
            Box(Modifier.menuShadowRoom(depth, onDismiss)) {
                QuickMenuSurface(
                    items, label, rail, target?.id,
                    modifier = Modifier.sizeIn(
                        maxWidth = with(density) { safe.width.toDp() },
                        maxHeight = with(density) { maxHeight.toDp() },
                    ).graphicsLayer {
                        scaleX = .965f + .035f * shown.value
                        scaleY = scaleX
                        alpha = shown.value
                        transformOrigin = TransformOrigin(if (rail == (direction == LayoutDirection.Ltr)) 0f else 1f, 0f)
                    },
                    slide = slide.takeIf { it.tracking },
                    onDismiss = onDismiss, onSelect = onSelect,
                )
            }
        }
    }
}

/** ActionMenu rows retain scrolling, enabled-only keyboard navigation and semantics. */
@Composable
internal fun QuickMenuSurface(
    items: List<FlareActionItem>,
    label: String,
    rail: Boolean,
    highlightedId: String? = null,
    modifier: Modifier = Modifier,
    slide: QuickMenuSlide? = null,
    onDismiss: () -> Unit = {},
    onSelect: (String) -> Unit = {},
) {
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusXl)
    val width = if (rail) 206.dp else 168.dp
    ActionMenuRows(
        rows = actionMenuRows(items),
        active = slide == null,
        layout = if (rail) ActionMenuLayout.LauncherRail else ActionMenuLayout.Launcher,
        highlightedId = highlightedId,
        slide = slide,
        onDismiss = onDismiss,
        onSelect = { chooseActionMenuItem(it, onDismiss, onSelect) },
        modifier = modifier.width(width * maxOf(1f, LocalDensity.current.fontScale))
            .shadow(flareShadowElevation(flareShadows().lg), shape, clip = false)
            .background(colors.bgPrimary, shape).clip(shape)
            .border(1.dp, colors.borderPrimary, shape)
            .semantics {
                paneTitle = label
                contentDescription = label
                dismiss { onDismiss(); true }
            }.padding(1.dp),
    )
}
