package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Surface
import androidx.compose.material3.VerticalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

@Composable
internal fun FlarePaneDivider() {
    VerticalDivider(Modifier.fillMaxHeight(), color = flareColors().borderPrimary)
}

/**
 * The application frame: navigation beside (or under) the panes the host supplies.
 *
 * Inside a shell it takes the shell's responsive mode ([LocalFlareShellResponsiveMode]); on its own it resolves the
 * mode from its own box. It measures **its own box**, not the window, and decides from that width how many panes fit
 * ([resolveWorkspacePresentation]): below navigation + list + a usable chat ([paneModeMinWidth],
 * 752 dp with the tablet rail and the default list) it shows **one pane at a time** — the host's
 * [activePane] — and keeps the navigation rail; a detail is then a page the host routes to, not an overlay
 * over a screen-wide pane. A phone always shows one pane, and a pane other than the list is a page beyond the
 * destination's root ([FlareDestinationDepth]).
 *
 * With content and detail alone (no primary list) there is no chat to accommodate. In that case the two regions
 * share the tablet or desktop workspace from the rail breakpoint, and [activePane] chooses one on phones.
 *
 * [onLayoutChange] hands the host the presentation actually in use (pane mode + detail mode) on the first
 * resolution and whenever it changes, so a host never has to guess it back from a width.
 */
@Composable
fun AppLayout(
    primary: (@Composable () -> Unit)? = null,
    content: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    navigation: (@Composable () -> Unit)? = null,
    detail: (@Composable () -> Unit)? = null,
    activePane: FlareApplicationWorkspacePane = FlareApplicationWorkspacePane.Content,
    overlay: (@Composable () -> Unit)? = null,
    floating: (@Composable () -> Unit)? = null,
    onLayoutChange: ((FlareWorkspacePresentation) -> Unit)? = null,
    /** The list column's width beside the content (Vue `primary-width`); the pane decision counts it too. */
    primaryWidth: Dp = FlareSizes.primaryPaneDefaultWidth,
) {
    val colors = flareColors()
    val shellMode = LocalFlareShellResponsiveMode.current
    val panes = rememberSaveableStateHolder()
    val list: @Composable () -> Unit = { panes.SaveableStateProvider(FlareApplicationWorkspacePane.Primary.name) { primary?.invoke() } }
    val body: @Composable () -> Unit = { panes.SaveableStateProvider(FlareApplicationWorkspacePane.Content.name) { content() } }
    Box(modifier.fillMaxSize().background(colors.bgPrimary)) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val textScale = LocalDensity.current.fontScale
            val mode = shellMode ?: resolveApplicationResponsiveMode(maxWidth, textScale)
            val mobile = mode == FlareApplicationResponsiveMode.Mobile
            if (primary == null && detail != null) {
                ContentAndDetail(mode, activePane, primaryWidth, navigation, body, detail, onLayoutChange)
                return@BoxWithConstraints
            }
            val presentation = if (mobile) {
                resolveWorkspacePresentation(mode, hasDetail = detail != null)
            } else {
                resolveWorkspacePresentation(
                    mode,
                    hasDetail = detail != null,
                    width = maxWidth,
                    textScale = textScale,
                    navigationWidth = if (navigation == null) 0.dp else null,
                    primaryWidth = primaryWidth,
                )
            }
            ReportWorkspacePresentation(presentation, onLayoutChange)
            val singlePane = presentation.paneMode == FlareWorkspacePaneMode.SinglePane
            // One pane showing something other than the list is a page beyond the destination's root.
            FlareDestinationDepth(singlePane && primary != null && activePane != FlareApplicationWorkspacePane.Primary)
            val activeBody: @Composable () -> Unit = {
                when (activePane) {
                    FlareApplicationWorkspacePane.Primary -> if (primary != null) list() else body()
                    FlareApplicationWorkspacePane.Detail -> detail?.invoke() ?: body()
                    FlareApplicationWorkspacePane.Content -> body()
                }
            }
            if (mobile) {
                // A phone shows the host's active pane; its navigation is the shell's.
                activeBody()
            } else {
                Row(Modifier.fillMaxSize()) {
                    navigation?.invoke()
                    if (singlePane) {
                        // One pane: the host's active pane fills what is left of the rail.
                        Box(Modifier.weight(1f).fillMaxHeight()) { activeBody() }
                    } else {
                        if (primary != null) {
                            Box(Modifier.width(primaryWidth).fillMaxHeight()) { list() }
                            FlarePaneDivider()
                        }
                        Box(Modifier.weight(1f).fillMaxHeight()) { body() }
                        if (detail != null && presentation.detail == FlareWorkspaceDetailPresentation.Inline) {
                            FlarePaneDivider()
                            Box(Modifier.width(FlareSizes.detailPaneDefaultWidth).fillMaxHeight()) { detail() }
                        }
                    }
                }
                if (detail != null && presentation.detail == FlareWorkspaceDetailPresentation.Overlay &&
                    activePane == FlareApplicationWorkspacePane.Detail
                ) {
                    Surface(
                        Modifier.align(Alignment.CenterEnd).width(FlareSizes.detailPaneDefaultWidth).fillMaxHeight(),
                        color = colors.bgPrimary,
                        shadowElevation = FlareSizes.spacingSm,
                    ) { detail() }
                }
            }
        }
        overlay?.invoke()
        floating?.invoke()
    }
}

/** Without a chat column the list takes at most half the available space, up to the host's preferred width. */
internal fun contentDetailPresentation(mode: FlareApplicationResponsiveMode) =
    if (mode == FlareApplicationResponsiveMode.Mobile) {
        FlareWorkspacePresentation(FlareWorkspacePaneMode.SinglePane, FlareWorkspaceDetailPresentation.Route)
    } else {
        FlareWorkspacePresentation(FlareWorkspacePaneMode.DualPane, FlareWorkspaceDetailPresentation.Inline)
    }

private const val CONTENT_DETAIL_COLUMNS = 2

internal fun contentColumnWidth(available: Dp, preferred: Dp): Dp =
    minOf(preferred, available / CONTENT_DETAIL_COLUMNS)

@Composable
private fun ContentAndDetail(
    mode: FlareApplicationResponsiveMode,
    activePane: FlareApplicationWorkspacePane,
    preferredWidth: Dp,
    navigation: (@Composable () -> Unit)?,
    content: @Composable () -> Unit,
    detail: @Composable () -> Unit,
    onLayoutChange: ((FlareWorkspacePresentation) -> Unit)?,
) {
    val presentation = contentDetailPresentation(mode)
    ReportWorkspacePresentation(presentation, onLayoutChange)
    val single = presentation.paneMode == FlareWorkspacePaneMode.SinglePane
    val showDetail = activePane == FlareApplicationWorkspacePane.Detail
    FlareDestinationDepth(single && showDetail)
    Row(Modifier.fillMaxSize()) {
        if (!single) navigation?.invoke()
        BoxWithConstraints(Modifier.weight(1f).fillMaxHeight()) {
            val width = contentColumnWidth(maxWidth, preferredWidth)
            Row(Modifier.fillMaxSize()) {
                if (!single || !showDetail) {
                    Box((if (single) Modifier.weight(1f) else Modifier.width(width)).fillMaxHeight()) { content() }
                }
                if (!single) FlarePaneDivider()
                if (!single || showDetail) Box(Modifier.weight(1f).fillMaxHeight()) { detail() }
            }
        }
    }
}
