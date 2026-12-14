package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics

enum class FlareScreenSurface { Canvas, Surface, Brand }

internal fun flareContentMaxWidth(value: Dp?): Dp? = value?.takeIf { it.value.isFinite() && it.value > 0f }

/**
 * FlareScreen — the base page scaffold for Flare business pages.
 *
 * Themed page surface (auto light/dark via [flareColors], which reads
 * `isSystemInDarkTheme()` unless the app forces a theme), optional header
 * (back / large title / actions), and a scrollable body. Mirrors the Vue
 * contract — business code writes `FlareScreen(title = "设置", onBack = pop) { … }`
 * and gets a consistent, fully themeable page with no hard-coded page colours.
 */
@Composable
fun FlareScreen(
    title: String? = null,
    onBack: (() -> Unit)? = null,
    surface: FlareScreenSurface = FlareScreenSurface.Surface,
    padded: Boolean = false,
    scroll: Boolean = true,
    actions: (@Composable () -> Unit)? = null,
    windowInsets: WindowInsets = WindowInsets.safeDrawing,
    contentMaxWidth: Dp? = null,
    leading: (@Composable () -> Unit)? = null,
    /** Secondary content immediately after [title], separate from the right-aligned [actions]. */
    titleAccessory: (@Composable () -> Unit)? = null,
    subPage: Boolean = onBack != null,
    content: @Composable () -> Unit,
) {
    val colors = flareColors()
    val width = flareContentMaxWidth(contentMaxWidth ?: FlareSizes.readableWidth.takeIf { subPage })
    val columnWidth = if (width == null) Modifier else Modifier.widthIn(max = width)
    val base = if (surface == FlareScreenSurface.Surface) colors.bgPrimary else colors.bgSecondary
    val hasHeader = title != null || onBack != null || actions != null || leading != null
    FlareNativeBackEffect(enabled = onBack != null && LocalFlareSheetHeader.current?.handlesBack != true) { onBack?.invoke() }
    // A page with a way back is not its destination's root: a shell hides its phone navigation under it.
    FlareDestinationDepth(active = onBack != null)
    if (onBack != null) FlareSheetOwnHeader(back = onBack)

    val bg = if (surface == FlareScreenSurface.Brand) {
        Modifier.background(Brush.verticalGradient(listOf(lerp(colors.primary, base, 0.84f), base, base)))
    } else {
        Modifier.background(base)
    }

    Column(Modifier.fillMaxSize().then(bg).windowInsetsPadding(windowInsets)) {
        if (hasHeader) FlarePageHeader(title, onBack, { actions?.invoke() }, subPage, { leading?.invoke() }, titleAccessory)
        Box(Modifier.fillMaxWidth().weight(1f), contentAlignment = Alignment.TopCenter) {
            Column(
                columnWidth.fillMaxSize()
                    .then(if (scroll) Modifier.verticalScroll(rememberScrollState()) else Modifier)
                    .then(if (padded) Modifier.padding(FlareSizes.spacingLg) else Modifier),
            ) {
                CompositionLocalProvider(LocalFlareScreenTitle provides title) { content() }
            }
        }
    }
}

internal fun screenTitleRole(phone: Boolean, subPage: Boolean): FlareTextRole = when {
    !phone -> FlareTextRoles.ScreenTitle
    subPage -> FlareTextRoles.SubPageTitleMobile
    else -> FlareTextRoles.ScreenTitleMobile
}

/** A full-width page edge that does not consume any of the header's height. */
internal fun Modifier.pageBottomLine(colors: FlareColors) = drawBehind {
    val width = 1.dp.toPx()
    drawRect(colors.borderPrimary, topLeft = Offset(0f, size.height - width), size = Size(size.width, width))
}

/** The title spans the pane. Only the body is capped to the readable width. */
@Composable
internal fun FlarePageHeader(
    title: String?,
    onBack: (() -> Unit)?,
    actions: (@Composable androidx.compose.foundation.layout.RowScope.() -> Unit)?,
    subPage: Boolean,
    leading: (@Composable androidx.compose.foundation.layout.RowScope.() -> Unit)? = null,
    titleAccessory: (@Composable () -> Unit)? = null,
    backLabel: String = flareStrings().back,
    modifier: Modifier = Modifier,
) {
    val colors = flareColors()
    val phone = flareCompactOverlays()
    val role = screenTitleRole(phone, subPage)
    val edge = when {
        onBack != null -> if (phone) 5.dp else FlareSizes.spacingXs
        phone && !subPage -> 19.dp
        else -> pageInset
    }
    val divider = if (subPage) Modifier.pageBottomLine(colors) else Modifier
    CompositionLocalProvider(LocalFlareHeaderIcons provides true) {
        Row(
            modifier.fillMaxWidth().heightIn(min = FlareSizes.screenHeaderHeight).then(divider)
                .padding(start = edge, end = if (phone) FlareSizes.spacingMd else FlareSizes.spacing2sm),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (onBack != null) IconButton(icon = "back", contentDescription = backLabel, tint = colors.textPrimary, onClick = onBack)
            leading?.invoke(this)
            Row(
                Modifier.weight(1f).padding(start = if (onBack != null) 3.dp else 0.dp),
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (title != null) Text(
                    title, color = colors.textPrimary, fontSize = role.fontSize, fontWeight = role.fontWeight,
                    letterSpacing = if (phone && !subPage) FlareTextRoles.ScreenTitleMobile.fontSize * 0.01f else 0.sp,
                    lineHeight = role.fontSize * role.lineHeight, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false).semantics { heading() },
                )
                titleAccessory?.invoke()
            }
            actions?.invoke(this)
        }
    }
}

/** The title of the surrounding page, for components that suppress a duplicate section heading. */
internal val LocalFlareScreenTitle = staticCompositionLocalOf<String?> { null }

/** Keeps floating notices and toasts below the header at the current breakpoint. */
val FlareSizes.screenHeaderHeight: Dp
    @Composable get() = if (flareCompactOverlays()) headerHeightMobile else headerHeight
