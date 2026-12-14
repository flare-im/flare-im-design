package com.flare.im.ui

import androidx.compose.animation.core.tween
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * How a [BottomSheet] appears. [Auto] is a bottom sheet on the phone form factor ([flareCompactOverlays]) and
 * otherwise hands the content to [Modal] as a centered box; [Sheet] is always a bottom sheet. A centered box on
 * every form factor is [Modal] itself, and a side panel is [Drawer]. [Message] stays at the bottom at all
 * widths with the message width limit. [Actions] has a close key and a full-width title above the action list.
 */
enum class FlareSheetPresentation { Auto, Sheet, Message, Actions }

internal fun FlareSheetPresentation.scrim(colors: FlareColors) =
    if (this == FlareSheetPresentation.Message) colors.messageSheetScrim else colors.scrim

/**
 * Bottom sheet — the kit surface for short, focused tasks: pickers, forms, confirms, prompts and sheet content
 * such as [MessageActionSheet] or [MomentAudienceSheet]. Spec: General/BottomSheet (`BottomSheet`).
 *
 * Composing it shows it; the host removes it in [onClose]. [presentation] is resolved once, when the sheet
 * opens, and kept until it closes (rotating across the breakpoint does not swap the window and lose the
 * content's state). As a sheet it opens a full-display dialog window with the token scrim (message actions use
 * `colors.messageSheetScrim`, all other sheets use `colors.scrim`. The
 * platform dim is off) and a bottom-aligned surface carrying the top radius, a drag handle, the optional
 * [title] (the accessible name; drawn unless [titleHidden]) and the navigation-bar and keyboard insets. Off the
 * phone form factor ([FlareSheetPresentation.Auto]) the same content is shown by [Modal], with the title leading
 * its header and no close button — the scrim, back and Escape close it as they close the sheet.
 *
 * [maxHeightRatio] caps the safe height above the keyboard (default 72%). The tighter of that
 * cap and [maxHeight] applies. The sheet
 * gives [content] bounded constraints; [content] owns its scrolling (a lazy list, or a
 * `Column(Modifier.weight(1f, fill = false).verticalScroll(…))` for a long static body) — the sheet never wraps
 * it in a scroll container. While [dismissible], system back, Escape and a tap on the scrim slide the sheet out
 * and then call [onClose] (immediately under reduced motion); a host that removes the sheet itself closes it
 * without the slide.
 *
 * [fill] is the fixed-height mode: the surface takes its whole cap and [content] fills what the handle and the title
 * leave, owning its scrolling — for pickers with their own header ([LocationPicker], [ContactPicker]), so hosts
 * write no fixed-height wrapper. Content that calls [FlareSheetOwnHeader] then gets no visible title: [title] stays
 * the sheet's accessible name. Without [fill] the declaration changes nothing. Handed to [Modal], it is the modal's
 * fill.
 */
@Composable
fun BottomSheet(
    onClose: () -> Unit,
    modifier: Modifier = Modifier,
    title: String? = null,
    titleHidden: Boolean = false,
    maxHeight: Dp? = null,
    dismissible: Boolean = true,
    presentation: FlareSheetPresentation = FlareSheetPresentation.Auto,
    fill: Boolean = false,
    inset: Boolean = false,
    maxHeightRatio: Float? = null,
    /** The corner close control is only drawn when Auto resolves to a modal. */
    showClose: Boolean = false,
    /** Keep sensitive forms out of screenshots in both presentations. */
    secure: Boolean = false,
    content: @Composable ColumnScope.() -> Unit,
) {
    val strings = flareStrings()
    val compact = flareCompactOverlays()
    // Resolved once for the life of this sheet.
    val style = remember { presentation }
    val resolved = remember { resolveOverlayPresentation(style, compact) }
    // What the content declares about itself (its own header); read by the title below.
    val header = remember(fill) { FlareSheetHeaderSlot(fill) }
    val titleShown = flareSheetDrawsTitle(title, titleHidden, fill, header.owned)
    if (resolved == FlareResolvedOverlay.Modal) {
        FlareModalLayer(
            onClose = onClose,
            modifier = modifier,
            title = title,
            titleHidden = !titleShown,
            label = null,
            fallbackLabel = strings.bottomSheetLabel,
            width = FlareSizes.componentSheetDialogWidth,
            maxHeight = maxHeight,
            maxHeightRatio = maxHeightRatio,
            fill = fill,
            dismissible = dismissible,
            showClose = showClose,
            secure = secure,
            busy = false,
            // Sheet content owns its scrolling; the box only bounds it.
            scrollable = false,
            actions = null,
            footer = null,
            bodyPadding = PaddingValues(
                top = if (titleShown) 0.dp else FlareSizes.spacingXl, bottom = FlareSizes.spacingSm,
            ),
            content = { CompositionLocalProvider(LocalFlareSheetHeader provides header) { content() } },
        )
        return
    }

    val message = style == FlareSheetPresentation.Message
    val actions = style == FlareSheetPresentation.Actions
    val reducedMotion = flareReducedMotion()
    FlareOverlayScaffold(
        kind = FlareOverlaySurfaceKind.Sheet,
        secure = secure,
        onClose = onClose,
        dismissible = dismissible,
        scrim = style.scrim(flareColors()),
        scrimLabel = if (flareScrimAnnounced(dismissible, showClose = actions && titleShown)) strings.close else null,
        contentAlignment = Alignment.BottomCenter,
        enter = if (reducedMotion) flareReducedEnter
        else slideInVertically(tween(FlareMotion.slow, easing = FlareMotion.slowEasing)) { it },
        exit = if (reducedMotion) flareReducedExit
        else slideOutVertically(tween(FlareMotion.normal, easing = FlareMotion.normalEasing)) { it },
    ) { close, bounds ->
        BottomSheetSurface(
            modifier, bounds, maxHeight, maxHeightRatio, fill, inset && !message, style,
            title?.takeIf { it.isNotBlank() } ?: strings.bottomSheetLabel, close.takeIf { dismissible },
        ) {
            if (titleShown && title != null) {
                if (actions) ActionSheetTitle(title, close.takeIf { dismissible }) else SheetTitle(title)
            }
            Column(Modifier.fillMaxWidth().weight(1f, fill = fill)) {
                CompositionLocalProvider(LocalFlareSheetHeader provides header) { content() }
            }
        }
    }
}

internal fun flareSheetHeightCap(requested: Dp?, available: Dp, maxHeightRatio: Float? = null): Dp =
    flareOverlayMaxHeight(requested, available, maxHeightRatio = maxHeightRatio ?: FlareSizes.componentMessageSheetMaxHeightRatio)

@Composable
private fun BottomSheetSurface(
    modifier: Modifier,
    bounds: FlareOverlayBounds,
    maxHeight: Dp?,
    maxHeightRatio: Float?,
    fill: Boolean,
    inset: Boolean,
    style: FlareSheetPresentation,
    label: String,
    close: (() -> Unit)?,
    content: @Composable ColumnScope.() -> Unit,
) {
    val message = style == FlareSheetPresentation.Message
    val radius = if (style == FlareSheetPresentation.Actions) FlareSizes.radiusSheet else FlareSizes.componentMessageSheetRadius
    val corners = if (inset) RoundedCornerShape(radius) else RoundedCornerShape(topStart = radius, topEnd = radius)
    val margin = if (inset) FlareSizes.spacingSm else 0.dp
    val safeDrawing = WindowInsets.safeDrawing
    val density = LocalDensity.current
    val top = with(density) { safeDrawing.getTop(this).toDp() }
    val bottom = with(density) { safeDrawing.getBottom(this).toDp() }
    val usable = (bounds.height - top - bottom).coerceAtLeast(0.dp)
    // Height is capped above the keyboard and navigation bar. The surface extends behind them.
    val height = flareSheetHeightCap(maxHeight, usable, maxHeightRatio) + bottom
    val width = modifier.windowInsetsPadding(safeDrawing.only(WindowInsetsSides.Horizontal))
        .widthIn(max = if (message) FlareSizes.componentMessageSheetMaxWidth else FlareSizes.componentSheetWidth)
        .fillMaxWidth()
    var drag by remember(close != null) { mutableFloatStateOf(0f) }
    Column(
        width.padding(start = margin, end = margin, bottom = margin)
            .then(if (fill) Modifier.height(height) else Modifier.heightIn(max = height))
            .graphicsLayer { translationY = drag }
            .clip(corners).background(flareColors().bgPrimary)
            .pointerInput(Unit) { detectTapGestures {} }
            .semantics { paneTitle = label }
            .navigationBarsPadding()
            .imePadding(),
    ) {
        SheetHandle(close, style) { drag = it }
        content()
    }
}

/** Dragging starts on the fixed handle, so scrolling the action list cannot dismiss the sheet. */
@Composable
private fun ColumnScope.SheetHandle(close: (() -> Unit)?, style: FlareSheetPresentation, onDrag: (Float) -> Unit) {
    val currentClose by rememberUpdatedState(close)
    val actions = style == FlareSheetPresentation.Actions
    val message = style == FlareSheetPresentation.Message
    val insets = if (actions) Modifier.padding(top = FlareSizes.spacing2sm, bottom = FlareSizes.spacingXs)
        else Modifier.padding(vertical = FlareSizes.spacingSm)
    val colors = flareColors()
    val tint = when {
        message -> colors.textDisabled
        actions -> colors.borderPrimary
        else -> colors.borderHover
    }
    val handle = Modifier.fillMaxWidth().pointerInput(close != null) {
        if (currentClose == null) return@pointerInput
        var distance = 0f
        detectVerticalDragGestures(
            onDragStart = { distance = 0f },
            onDragCancel = { onDrag(0f) },
            onDragEnd = {
                if (distance >= FlareSizes.touchTargetMin.toPx()) currentClose?.invoke() else onDrag(0f)
            },
        ) { change, delta ->
            change.consume()
            distance = (distance + delta).coerceAtLeast(0f)
            onDrag(distance)
        }
    }
    Box(handle.then(insets), contentAlignment = Alignment.Center) {
        Box(
            Modifier.size(
                width = if (message) FlareSizes.componentMessageSheetHandleWidth else FlareSizes.iconSizeXl,
                height = FlareSizes.componentMessageSheetHandleHeight,
            ).background(tint, RoundedCornerShape(FlareSizes.radiusFull)),
        )
    }
}

@Composable
private fun ActionSheetTitle(title: String, close: (() -> Unit)?) {
    FlarePageHeader(
        title = title,
        onBack = null,
        subPage = false,
        actions = {
            if (close != null) IconButton("close", contentDescription = flareStrings().close, onClick = close)
        },
    )
}

@Composable
private fun SheetTitle(title: String) {
    Text(
        title,
        color = flareColors().textTertiary,
        fontSize = FlareSizes.fontSizeMd,
        fontWeight = FontWeight.Medium,
        textAlign = TextAlign.Center,
        modifier = Modifier.fillMaxWidth()
            .padding(start = FlareSizes.spacingLg, end = FlareSizes.spacingLg, bottom = FlareSizes.spacingSm)
            .semantics { heading() },
    )
}

/** Whether a sheet draws its title: a title, not hidden, and not a filled sheet whose content brings its own header. */
internal fun flareSheetDrawsTitle(title: String?, titleHidden: Boolean, fill: Boolean, ownHeader: Boolean): Boolean =
    !title.isNullOrEmpty() && !titleHidden && !(fill && ownHeader)

/** What the content of one [BottomSheet] declares to it: how many parts of it draw their own header row. */
@Stable
internal class FlareSheetHeaderSlot(val fill: Boolean, val handlesBack: Boolean = false) {
    var owners by mutableIntStateOf(0)
    val owned: Boolean get() = owners > 0
    val backs = mutableStateListOf<Pair<Any, () -> Unit>>()
    val back: (() -> Unit)? get() = backs.lastOrNull()?.second
}

/** The enclosing kit sheet's slot; null outside a [BottomSheet]. */
internal val LocalFlareSheetHeader = staticCompositionLocalOf<FlareSheetHeaderSlot?> { null }

/** Whether the enclosing kit sheet is in its fill mode (the content then fills the height it is given). */
@Composable
internal fun flareSheetFills(): Boolean = LocalFlareSheetHeader.current?.fill == true

/**
 * Declares that the content of the enclosing kit [BottomSheet] draws its own header row (a title with Cancel), as
 * [LocationPicker] and [ContactPicker] do. With the sheet's `fill` it then draws no visible title and keeps its title
 * as the accessible name only, so the two never repeat each other; without `fill`, or outside a sheet, it changes
 * nothing. A [Drawer] also consumes this declaration and invokes [back] before closing on Escape/system back.
 * Call it once from the content's composition; leaving the composition withdraws it. Spec:
 * Overlay/BottomSheet.
 */
@Composable
fun FlareSheetOwnHeader(back: (() -> Unit)? = null) {
    val slot = LocalFlareSheetHeader.current ?: return
    val currentBack by rememberUpdatedState(back)
    val token = remember { Any() }
    DisposableEffect(slot, back != null) {
        slot.owners += 1
        if (back != null) slot.backs.add(token to { currentBack?.invoke() })
        onDispose {
            slot.owners -= 1
            slot.backs.removeAll { it.first === token }
        }
    }
}
