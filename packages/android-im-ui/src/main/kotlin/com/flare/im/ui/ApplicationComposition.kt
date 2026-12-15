package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

enum class FlareApplicationResponsiveMode { Mobile, Tablet, Desktop, WideDesktop }

enum class FlareApplicationNavigationPresentation { Bottom, Rail, Sidebar, ExpandedSidebar }

enum class FlareApplicationWorkspacePane { Primary, Content, Detail }

enum class FlareApplicationViewStatus { Loading, Ready, Empty, Error, Offline }

/**
 * A navigation item's badge. A [Kind.Count] badge reads [count], or 99+ above 99 or when [more] says there are more than
 * the count (the server had more than it counted) — [flareCountBadgeText], `spec/count-badge-vectors.json`.
 */
data class FlareApplicationNavigationBadge(
    val kind: Kind = Kind.Count,
    val count: Int = 0,
    val label: String? = null,
    val more: Boolean = false,
) {
    enum class Kind { Dot, Count, Mention }
}

data class FlareApplicationNavigationItem(
    val id: String,
    val label: String,
    /** A semantic icon name from the registry (`docs/ICON-LIBRARY.md`), not a platform glyph. */
    val icon: String,
    val accessibilityLabel: String = label,
    val badge: FlareApplicationNavigationBadge? = null,
    val enabled: Boolean = true,
    val visible: Boolean = true,
    val order: Int? = null,
    val capability: String? = null,
    val intent: FlareNavigationIntent? = null,
)

data class FlareApplicationNavigationGroup(
    val id: String,
    val items: List<FlareApplicationNavigationItem>,
    val label: String? = null,
)

data class FlareApplicationViewState<T>(
    val status: FlareApplicationViewStatus = FlareApplicationViewStatus.Ready,
    val value: T? = null,
    /** What went wrong, for [FlareApplicationViewStatus.Error] and `Offline`; never the empty words (FR-057). */
    val error: String? = null,
    /** What an empty list should say. Without it the container falls back to its own words. */
    val emptyTitle: String? = null,
    /**
     * A failed refresh over content that is still worth showing: the rows stay and the failure is a
     * banner above them, instead of replacing everything a person was reading (FR-057).
     */
    val stale: Boolean = false,
    val hasMore: Boolean = false,
)

/** What a container draws for a state: the rows, the rows under a banner, or a state of its own. */
enum class FlareViewPresentation { Content, ContentWithNotice, State }

/** How a list container presents a state (`spec/view-state-vectors.json`, the same table on four kits). */
fun flareViewPresentation(status: FlareApplicationViewStatus, stale: Boolean): FlareViewPresentation {
    if (status == FlareApplicationViewStatus.Ready) return FlareViewPresentation.Content
    val failed = status == FlareApplicationViewStatus.Error || status == FlareApplicationViewStatus.Offline
    return if (stale && failed) FlareViewPresentation.ContentWithNotice else FlareViewPresentation.State
}

data class FlareCapabilitySet(val values: Set<String> = emptySet()) {
    fun contains(capability: String): Boolean = capability in values
}

/**
 * The default IM tabs — 消息 / 通讯录 / 我 — labelled from [strings] and drawn from the icon registry
 * (Vue `FLARE_DEFAULT_IM_NAVIGATION` ids and names). A host that overrides [LocalFlareStrings] gets its
 * own wording without rebuilding the list; a host that wants other tabs passes its own items.
 */
fun flareDefaultIMNavigation(strings: FlareStrings = FlareStrings()): List<FlareApplicationNavigationItem> = listOf(
    FlareApplicationNavigationItem("chats", strings.navigationChats, "chats", order = 0),
    FlareApplicationNavigationItem("contacts", strings.navigationContacts, "people", order = 1),
    FlareApplicationNavigationItem("profile", strings.navigationProfile, "person", order = 2),
)

/** The default contact-directory sections from [strings] and the registry. */
fun flareDefaultContactNavigation(strings: FlareStrings = FlareStrings()): List<FlareApplicationNavigationItem> = listOf(
    FlareApplicationNavigationItem("friends", strings.navigationFriends, "person", order = 0),
    FlareApplicationNavigationItem("groups", strings.navigationGroups, "people", order = 1),
    FlareApplicationNavigationItem("newFriends", strings.navigationNewFriends, "person-add", order = 2),
    FlareApplicationNavigationItem("favorites", strings.favorites, "star", order = 3),
)

fun resolveNavigationItems(
    defaults: List<FlareApplicationNavigationItem>,
    items: List<FlareApplicationNavigationItem>? = null,
    capabilities: FlareCapabilitySet = FlareCapabilitySet(),
): List<FlareApplicationNavigationItem> {
    val seen = mutableSetOf<String>()
    return (items ?: defaults)
        .withIndex()
        .filter { (_, item) -> item.id.isNotEmpty() && item.visible && seen.add(item.id) }
        .filter { (_, item) -> item.capability == null || capabilities.contains(item.capability) }
        .sortedWith(compareBy<IndexedValue<FlareApplicationNavigationItem>> { it.value.order ?: it.index }.thenBy { it.index })
        .map { it.value }
}

data class FlareApplicationFeatures(
    val search: Boolean = true,
    val contacts: Boolean = true,
    val groups: Boolean = true,
    val calls: Boolean = false,
    val media: Boolean = true,
    val savedMessages: Boolean = true,
    val settings: Boolean = true,
)

data class FlareIMAppConfiguration(
    val features: FlareApplicationFeatures = FlareApplicationFeatures(),
    val capabilities: FlareCapabilitySet = FlareCapabilitySet(),
    val locale: String? = null,
)

fun interface FlareDataSource<Request, Result> {
    suspend fun load(request: Request): FlareApplicationViewState<Result>
}

interface FlareIMHostAdapter {
    suspend fun execute(intent: FlareNavigationIntent): Result<Unit>
}

sealed interface FlareNavigationIntent {
    data class OpenConversation(val conversationId: String) : FlareNavigationIntent
    data class OpenContact(val contactId: String) : FlareNavigationIntent
    data class OpenGroup(val groupId: String) : FlareNavigationIntent
    data class OpenSearch(val query: String = "") : FlareNavigationIntent
    data object OpenSettings : FlareNavigationIntent
    data class Custom(val id: String, val payload: Map<String, String> = emptyMap()) : FlareNavigationIntent
}

data class FlareMessageActionExtension(
    val id: String,
    val label: String,
    val capability: String? = null,
    val group: String? = null,
    val order: Int? = null,
    val visible: Boolean = true,
    val enabled: (messageId: String) -> Boolean = { true },
    val available: (messageId: String) -> Boolean = { true },
    val intent: String? = null,
    val accessibilityLabel: String = label,
    val disabledReason: String? = null,
    val invoke: (messageId: String) -> Unit,
)

/** Shared breakpoints with Vue/Flutter/SwiftUI: 600 / 900 / 1500 on width divided by the text scale. */
fun resolveApplicationResponsiveMode(width: Dp, textScale: Float = 1f): FlareApplicationResponsiveMode {
    val effective = width.value / textScale.coerceAtLeast(1f)
    return when {
        effective < FlareSizes.navigationRailMinWidth.value -> FlareApplicationResponsiveMode.Mobile
        effective < FlareSizes.appShellCompactMinWidth.value -> FlareApplicationResponsiveMode.Tablet
        effective < FlareSizes.appShellExpandedMinWidth.value -> FlareApplicationResponsiveMode.Desktop
        else -> FlareApplicationResponsiveMode.WideDesktop
    }
}

enum class FlareWorkspacePaneMode { SinglePane, DualPane, TriplePane }

enum class FlareWorkspaceDetailPresentation { Hidden, Inline, Overlay, Route }

data class FlareWorkspacePresentation(val paneMode: FlareWorkspacePaneMode, val detail: FlareWorkspaceDetailPresentation)

/** Width the navigation presentation for [mode] occupies beside the panes. */
fun resolveNavigationWidth(mode: FlareApplicationResponsiveMode): Dp =
    navigationWidth(resolveApplicationNavigationPresentation(mode))

/**
 * Width that [paneMode] needs side by side — the one pane rule of every layout in the kit (FR-110,
 * `spec/application-layout-vectors.json` `panes`). Two panes: navigation + list + a usable chat
 * ([FlareSizes.chatMinWidth] times the text scale, never less than the minimum); three: that plus the detail.
 * Navigation, list and detail are drawn at fixed widths, so only the chat grows with the text.
 * A 72dp rail + 320dp list + 360dp chat = 752dp. One pane needs nothing.
 */
fun paneModeMinWidth(
    paneMode: FlareWorkspacePaneMode,
    navigationWidth: Dp = 0.dp,
    primaryWidth: Dp = FlareSizes.primaryPaneDefaultWidth,
    detailWidth: Dp = FlareSizes.detailPaneDefaultWidth,
    textScale: Float = 1f,
): Dp {
    if (paneMode == FlareWorkspacePaneMode.SinglePane) return 0.dp
    val scale = if (textScale.isFinite()) textScale.coerceAtLeast(1f) else 1f
    val two = navigationWidth.value.coerceAtLeast(0f) + primaryWidth.value.coerceAtLeast(0f) +
        FlareSizes.chatMinWidth.value * scale
    return (if (paneMode == FlareWorkspacePaneMode.DualPane) two else two + detailWidth.value.coerceAtLeast(0f)).dp
}

/** The most panes that fit side by side in [width] (a third only when there is a detail to show). */
fun resolvePaneMode(
    width: Dp,
    hasDetail: Boolean = false,
    textScale: Float = 1f,
    navigationWidth: Dp = 0.dp,
    primaryWidth: Dp = FlareSizes.primaryPaneDefaultWidth,
    detailWidth: Dp = FlareSizes.detailPaneDefaultWidth,
): FlareWorkspacePaneMode {
    fun needs(mode: FlareWorkspacePaneMode) =
        paneModeMinWidth(mode, navigationWidth, primaryWidth, detailWidth, textScale).value
    return when {
        !(width.value >= needs(FlareWorkspacePaneMode.DualPane)) -> FlareWorkspacePaneMode.SinglePane
        hasDetail && width.value >= needs(FlareWorkspacePaneMode.TriplePane) -> FlareWorkspacePaneMode.TriplePane
        else -> FlareWorkspacePaneMode.DualPane
    }
}

/**
 * Shared rule (spec/application-layout-vectors.json): the pane rule above with the navigation [mode] draws, and
 * the detail inline only when three panes fit.
 */
fun resolveWorkspacePresentation(
    mode: FlareApplicationResponsiveMode,
    hasDetail: Boolean = false,
    width: Dp? = null,
    textScale: Float = 1f,
    navigationWidth: Dp? = null,
    primaryWidth: Dp = FlareSizes.primaryPaneDefaultWidth,
    detailWidth: Dp = FlareSizes.detailPaneDefaultWidth,
): FlareWorkspacePresentation {
    val routed = if (hasDetail) FlareWorkspaceDetailPresentation.Route else FlareWorkspaceDetailPresentation.Hidden
    if (mode == FlareApplicationResponsiveMode.Mobile) return FlareWorkspacePresentation(FlareWorkspacePaneMode.SinglePane, routed)
    val measured = width != null && width.value.isFinite()
    fun fit(detail: Boolean) = resolvePaneMode(
        width ?: 0.dp, detail, textScale, navigationWidth ?: resolveNavigationWidth(mode), primaryWidth, detailWidth,
    )
    if (mode == FlareApplicationResponsiveMode.Tablet) {
        // A tablet's layout has no detail column: two panes at most, and a detail over them. One pane makes the
        // detail a page the host routes to. A width the caller does not know keeps two panes.
        return if (measured && fit(false) == FlareWorkspacePaneMode.SinglePane) {
            FlareWorkspacePresentation(FlareWorkspacePaneMode.SinglePane, routed)
        } else {
            FlareWorkspacePresentation(
                FlareWorkspacePaneMode.DualPane,
                if (hasDetail) FlareWorkspaceDetailPresentation.Overlay else FlareWorkspaceDetailPresentation.Hidden,
            )
        }
    }
    val paneMode = when {
        measured -> fit(hasDetail)
        hasDetail -> FlareWorkspacePaneMode.TriplePane
        else -> FlareWorkspacePaneMode.DualPane
    }
    return when (paneMode) {
        FlareWorkspacePaneMode.TriplePane -> FlareWorkspacePresentation(paneMode, FlareWorkspaceDetailPresentation.Inline)
        // Two panes: a detail opens over the chat rather than crushing the navigation.
        FlareWorkspacePaneMode.DualPane -> FlareWorkspacePresentation(
            paneMode,
            if (hasDetail) FlareWorkspaceDetailPresentation.Overlay else FlareWorkspaceDetailPresentation.Hidden,
        )
        FlareWorkspacePaneMode.SinglePane -> FlareWorkspacePresentation(paneMode, routed)
    }
}

fun resolveApplicationNavigationPresentation(
    mode: FlareApplicationResponsiveMode,
): FlareApplicationNavigationPresentation = when (mode) {
    FlareApplicationResponsiveMode.Mobile -> FlareApplicationNavigationPresentation.Bottom
    FlareApplicationResponsiveMode.Tablet -> FlareApplicationNavigationPresentation.Rail
    FlareApplicationResponsiveMode.Desktop -> FlareApplicationNavigationPresentation.Sidebar
    FlareApplicationResponsiveMode.WideDesktop -> FlareApplicationNavigationPresentation.ExpandedSidebar
}

fun resolveMessageActionExtensions(
    extensions: List<FlareMessageActionExtension>,
    capabilities: FlareCapabilitySet,
    messageId: String,
): List<FlareMessageActionExtension> = extensions
    .withIndex()
    .filter { (_, extension) -> extension.visible }
    .filter { (_, extension) -> extension.capability == null || capabilities.contains(extension.capability) }
    .filter { (_, extension) -> extension.available(messageId) }
    .sortedWith(compareBy<IndexedValue<FlareMessageActionExtension>> { it.value.order ?: it.index }.thenBy { it.index })
    .map { it.value }

/** Bottom and rail share their tab labels, badges, selection and re-selection callback. */
@Composable
fun AdaptiveNavigation(
    groups: List<FlareApplicationNavigationGroup>,
    activeId: String,
    responsiveMode: FlareApplicationResponsiveMode,
    onNavigate: (String) -> Unit,
    modifier: Modifier = Modifier,
    presentation: FlareApplicationNavigationPresentation = resolveApplicationNavigationPresentation(responsiveMode),
    railHeader: FlareNavigationRailHeader? = null,
) {
    val colors = flareColors()
    val items = groups.flatMap { it.items }.filter { it.visible }
    val bottom = presentation == FlareApplicationNavigationPresentation.Bottom
    @Composable
    fun tab(item: FlareApplicationNavigationItem, bounds: Modifier) {
        val active = item.id == activeId
        val tint = if (active) colors.primaryText else colors.textSecondary
        val surface = when { bottom -> colors.bgPrimary; active -> colors.bgSelected; else -> colors.bgSecondary }
        val font = if (bottom) FlareSizes.fontSizeXs else FlareSizes.fontSizeSm
        Column(
            bounds.heightIn(min = if (bottom) 52.8.dp else 60.dp)
                .clip(RoundedCornerShape(if (bottom) FlareSizes.radiusMd else 11.dp)).background(surface)
                .navigationFocusRing()
                .selectable(selected = item.id == activeId, enabled = item.enabled, role = Role.Tab) { onNavigate(item.id) }
                .flareDimmed(if (item.enabled) 1f else FlareOpacity.disabled)
                .padding(vertical = FlareSizes.spacingXs, horizontal = FlareSizes.spacing3xs),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(if (bottom) 2.dp else 3.dp, Alignment.CenterVertically),
        ) {
            CompositionLocalProvider(LocalContentColor provides tint) { ApplicationNavigationIcon(item, surface) }
            Text(item.label, color = tint, fontSize = font,
                fontWeight = if (!bottom && active) FontWeight.SemiBold else FontWeight.Medium,
                lineHeight = font * 1.25f, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
    if (presentation == FlareApplicationNavigationPresentation.Bottom) {
        Column(modifier.fillMaxWidth().background(colors.bgPrimary)) {
            HorizontalDivider(color = colors.borderPrimary)
            Row(
                Modifier.fillMaxWidth().windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(start = FlareSizes.spacingSm, end = FlareSizes.spacingSm, top = FlareSizes.spacing2xs).selectableGroup(),
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
            ) {
                items.forEach { tab(it, Modifier.weight(1f)) }
            }
        }
    } else {
        ApplicationNavigationRail(items, railHeader, presentation, modifier) { item, bounds -> tab(item, bounds) }
    }
}

/**
 * Reports [presentation] to the host after composition: once on the first resolution, then on every change.
 * Shared by the application frames and [ResponsiveLayout], so both layout families report panes the same way.
 */
@Composable
internal fun ReportWorkspacePresentation(
    presentation: FlareWorkspacePresentation,
    onLayoutChange: ((FlareWorkspacePresentation) -> Unit)?,
) {
    val report by rememberUpdatedState(onLayoutChange)
    LaunchedEffect(presentation) { report?.invoke(presentation) }
}

@Composable
fun MobileAppShell(
    groups: List<FlareApplicationNavigationGroup>,
    activeNavigationId: String,
    onNavigate: (String) -> Unit,
    hideNavigation: Boolean = false,
    content: @Composable () -> Unit,
) {
    Column(Modifier.fillMaxSize()) {
        // The bottom bar pads itself above the system navigation; the page above it must not pad for it again.
        Box(Modifier.weight(1f).fillMaxWidth().then(if (hideNavigation) Modifier else Modifier.consumeWindowInsets(WindowInsets.navigationBars))) { content() }
        if (!hideNavigation) {
            AdaptiveNavigation(groups, activeNavigationId, FlareApplicationResponsiveMode.Mobile, onNavigate)
        }
    }
}

/**
 * The desktop shell: navigation beside the host's content. It arranges no panes of its own — the
 * navigation column and one content slot — so there is no presentation for it to report; a host that
 * needs that composes [WorkspaceFrame] or [IMAppKit], which do arrange panes.
 */
@Composable
fun DesktopAppShell(
    groups: List<FlareApplicationNavigationGroup>,
    activeNavigationId: String,
    responsiveMode: FlareApplicationResponsiveMode = FlareApplicationResponsiveMode.Desktop,
    onNavigate: (String) -> Unit,
    content: @Composable () -> Unit,
) {
    Row(Modifier.fillMaxSize()) {
        AdaptiveNavigation(groups, activeNavigationId, responsiveMode, onNavigate)
        // A desktop shell is told its presentation rather than measuring for it; frames inside read it.
        Box(Modifier.weight(1f).fillMaxHeight()) {
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides responsiveMode) { content() }
        }
    }
}

/**
 * One host state per pane, plus the cross-pane banner. Contacts, settings,
 * search and media all come through here, so the fallback text stays generic
 * and the panes resolve through the same [WorkspacePane] the inbox uses.
 */
data class FlareWorkspaceState(
    val primary: FlareWorkspacePaneState = FlareWorkspacePaneState(),
    val content: FlareWorkspacePaneState = FlareWorkspacePaneState(),
    val detail: FlareWorkspacePaneState = FlareWorkspacePaneState(),
    val banner: FlareWorkspaceBanner? = null,
)

private fun FlareWorkspaceState.pane(pane: FlareApplicationWorkspacePane): FlareWorkspacePaneState = when (pane) {
    FlareApplicationWorkspacePane.Primary -> primary
    FlareApplicationWorkspacePane.Content -> content
    FlareApplicationWorkspacePane.Detail -> detail
}

private fun paneSkeleton(pane: FlareApplicationWorkspacePane): SkeletonVariant = when (pane) {
    FlareApplicationWorkspacePane.Primary -> SkeletonVariant.Conversation
    FlareApplicationWorkspacePane.Content -> SkeletonVariant.Message
    FlareApplicationWorkspacePane.Detail -> SkeletonVariant.Profile
}

private fun paneSkeletonRows(pane: FlareApplicationWorkspacePane): Int = when (pane) {
    FlareApplicationWorkspacePane.Primary -> 6
    FlareApplicationWorkspacePane.Content -> 5
    FlareApplicationWorkspacePane.Detail -> 1
}

/** The registry icon name each workspace pane shows when it is empty. */
private fun paneIcon(pane: FlareApplicationWorkspacePane): String = when (pane) {
    FlareApplicationWorkspacePane.Primary -> "folder"
    FlareApplicationWorkspacePane.Content -> "chats"
    FlareApplicationWorkspacePane.Detail -> "info"
}

@Composable
fun WorkspaceFrame(
    primary: @Composable () -> Unit,
    content: @Composable () -> Unit,
    detail: (@Composable () -> Unit)? = null,
    activePane: FlareApplicationWorkspacePane = FlareApplicationWorkspacePane.Content,
    state: FlareWorkspaceState = FlareWorkspaceState(),
    onRetry: ((FlareApplicationWorkspacePane) -> Unit)? = null,
    onEmptyAction: ((FlareApplicationWorkspacePane) -> Unit)? = null,
    onBannerAction: (() -> Unit)? = null,
    /** The presentation the frame settled on (pane mode + detail mode); see [AppLayout]. */
    onLayoutChange: ((FlareWorkspacePresentation) -> Unit)? = null,
) {
    val strings = flareStrings()
    val banner = state.banner
    val bannerAction = workspaceBannerActionVisible(banner, onBannerAction != null)

    @Composable
    fun pane(key: FlareApplicationWorkspacePane, body: @Composable () -> Unit) = WorkspacePane(
        state = state.pane(key),
        skeleton = paneSkeleton(key),
        skeletonRows = paneSkeletonRows(key),
        emptyIcon = paneIcon(key),
        emptyText = strings.workspaceFrameEmpty,
        failureText = strings.workspaceFrameFailure,
        loadingText = strings.workspaceFrameLoading,
        onRetry = onRetry?.let { handler -> { handler(key) } },
        onEmptyAction = onEmptyAction?.let { handler -> { handler(key) } },
        content = body,
    )

    Column(Modifier.fillMaxSize()) {
        if (banner != null && workspaceBannerVisible(banner)) {
            Column(Modifier.fillMaxWidth().padding(FlareSizes.spacingSm)) {
                StatusBanner(
                    text = banner.message,
                    tone = workspaceBannerTone(banner.tone),
                    actionText = if (bannerAction) banner.actionLabel else null,
                    onAction = if (bannerAction) onBannerAction else null,
                )
            }
        }
        Box(Modifier.weight(1f).fillMaxWidth()) {
            AppLayout(
                primary = { pane(FlareApplicationWorkspacePane.Primary, primary) },
                content = { pane(FlareApplicationWorkspacePane.Content, content) },
                detail = detail?.let { body -> { pane(FlareApplicationWorkspacePane.Detail, body) } },
                activePane = activePane,
                onLayoutChange = onLayoutChange,
            )
        }
    }
}


/**
 * The application shell (FR-095). It measures its own box — not the window — for the responsive mode and hands that
 * mode down ([LocalFlareShellResponsiveMode]), draws the navigation the mode calls for, and shows one destination per
 * navigation item from [destination]. A destination arranges its own panes ([AppLayout], [WorkspaceFrame],
 * [ConversationWorkspace]).
 *
 * A destination's saveable state is kept while another is active, the way navigation back stacks keep it: coming back
 * finds what the destination kept with `rememberSaveable` — the list's scroll position, the chat that was open. The
 * phone navigation steps aside while the active destination shows a page beyond its root ([FlareDestinationDepth]).
 */
@Composable
fun IMAppKit(
    configuration: FlareIMAppConfiguration,
    groups: List<FlareApplicationNavigationGroup>,
    activeNavigationId: String,
    onNavigate: (String) -> Unit,
    railHeader: FlareNavigationRailHeader? = null,
    destination: @Composable (id: String) -> Unit,
) {
    val roots = groups.map { it.copy(items = resolveNavigationItems(it.items, capabilities = configuration.capabilities)) }
    val holder = rememberSaveableStateHolder()
    val active = rememberShellDestination(roots.flatMap { group -> group.items.map { it.id } }, activeNavigationId, holder, onNavigate)
    val registry = remember(active) { FlareDestinationDepthRegistry() }
    val searchTaps = remember { SearchTapScope() }
    val focus = LocalFocusManager.current
    BoxWithConstraints(Modifier.fillMaxSize().background(flareColors().bgPrimary)
        .dismissSearchOnOutsideTap(searchTaps) { focus.clearFocus() }) {
        // Navigation follows the shell width. Each pane frame applies text scale to its own fit calculation.
        val mode = resolveApplicationResponsiveMode(maxWidth)
        val navigation = imShellNavigation(mode)
        val mobile = navigation == FlareApplicationNavigationPresentation.Bottom
        // Reserve the rail when measuring so hiding it cannot immediately create a second pane.
        val single = resolvePaneMode(maxWidth, textScale = LocalDensity.current.fontScale,
            navigationWidth = navigationWidth(navigation)) == FlareWorkspacePaneMode.SinglePane
        val hideRail = !mobile && !flareShellNavigationVisible(mode, registry.depth, single)
        // One structure for every mode, so the destination keeps its place when the window crosses a breakpoint: the
        // navigation column is an optional sibling before it, the bottom bar one after.
        Row(Modifier.fillMaxSize()) {
            if (!mobile && !hideRail) AdaptiveNavigation(roots, active, mode, onNavigate,
                presentation = navigation, railHeader = railHeader)
            Column(Modifier.weight(1f).fillMaxHeight()) {
                val keyboardVisible = WindowInsets.ime.getBottom(LocalDensity.current) > 0
                val atRoot = flareShellNavigationVisible(mode, registry.depth)
                val bottomBar = mobile && atRoot && !keyboardVisible
                // The bottom bar pads itself above the system navigation; the page above it must not pad for it again.
                Box(Modifier.weight(1f).fillMaxWidth().then(
                    when {
                        bottomBar -> Modifier.consumeWindowInsets(WindowInsets.navigationBars)
                        mobile && atRoot && keyboardVisible -> Modifier.imePadding()
                        else -> Modifier
                    },
                )) {
                    CompositionLocalProvider(
                        LocalFlareShellResponsiveMode provides if (hideRail) FlareApplicationResponsiveMode.Mobile else mode,
                        LocalFlareDestinationDepth provides registry,
                        LocalSearchTapScope provides searchTaps,
                    ) {
                        holder.SaveableStateProvider(active) { destination(active) }
                    }
                }
                if (bottomBar) {
                    AdaptiveNavigation(roots, active, mode, onNavigate)
                }
            }
        }
    }
}

/**
 * [status] sits between the filters and the rows (a permission soft-ask, a notice). With [onRefresh] the rows take a
 * pull from the top (touch is how this kit is used, so there is no refresh key); [refreshing] keeps the indicator up
 * and stops a second pull. A list with no rows that failed shows the failure as the screen's own error state.
 */
@Composable
fun ConversationListContainer(
    state: FlareApplicationViewState<List<Any>> = FlareApplicationViewState(),
    onRetry: (() -> Unit)? = null,
    onLoadMore: (() -> Unit)? = null,
    retryLabel: String = "",
    loadMoreLabel: String = "",
    /** The container's own words for an empty list; `state.emptyTitle` overrides it per state. */
    emptyTitle: String = "",
    errorDescription: String? = null,
    header: (@Composable () -> Unit)? = null,
    search: (@Composable () -> Unit)? = null,
    filters: (@Composable () -> Unit)? = null,
    pinned: (@Composable () -> Unit)? = null,
    archived: (@Composable () -> Unit)? = null,
    status: (@Composable () -> Unit)? = null,
    refreshing: Boolean = false,
    onRefresh: (() -> Unit)? = null,
    /** Empty inbox actions and copy belong to the host. */
    empty: (@Composable () -> Unit)? = null,
    /** For an active full-page failure: focus its heading, then the first available result after retry. */
    focusErrorTitle: Boolean = false,
    content: @Composable () -> Unit,
) {
    Column(Modifier.fillMaxSize().background(flareColors().bgPrimary)) {
        header?.invoke(); search?.invoke(); filters?.invoke(); status?.invoke()
        if (state.status == FlareApplicationViewStatus.Ready) pinned?.invoke()
        val presentation = flareViewPresentation(state.status, state.stale)
        val rows: @Composable () -> Unit = {
            if (onRefresh != null && presentation != FlareViewPresentation.State) {
                PullRefresh(refreshing, onRefresh, content)
            } else content()
        }
        val results = remember { FocusRequester() }
        var retrying by remember { mutableStateOf(false) }
        LaunchedEffect(state.status, focusErrorTitle) {
            if (!focusErrorTitle) retrying = false
            if (retrying && (state.status == FlareApplicationViewStatus.Ready || state.status == FlareApplicationViewStatus.Empty)) {
                // Lazy rows are attached during layout. Leaving the list cancels this effect.
                withFrameNanos { }
                retrying = false
                results.requestFocus()
            }
        }
        val resultFocus = if (focusErrorTitle && presentation != FlareViewPresentation.ContentWithNotice &&
            (state.status == FlareApplicationViewStatus.Ready || state.status == FlareApplicationViewStatus.Empty)
        ) Modifier.focusRequester(results).focusProperties { canFocus = true } else Modifier
        Box(Modifier.weight(1f).fillMaxWidth().then(resultFocus)) {
            when (presentation) {
                // Keep the rows at one composition site so a failed refresh preserves the scroll anchor.
                FlareViewPresentation.Content, FlareViewPresentation.ContentWithNotice -> Column(Modifier.fillMaxSize()) {
                    if (presentation == FlareViewPresentation.ContentWithNotice) StatusBanner(
                        text = state.error.orEmpty(),
                        strip = state.status == FlareApplicationViewStatus.Offline,
                        tone = if (state.status == FlareApplicationViewStatus.Error) FlareStatusTone.Danger else FlareStatusTone.Neutral,
                        actionText = retryLabel.takeIf { onRetry != null && it.isNotBlank() },
                        onAction = onRetry,
                    )
                    Box(Modifier.weight(1f).fillMaxWidth()) {
                        CompositionLocalProvider(LocalConversationResultFocus provides results.takeIf { focusErrorTitle }) {
                            rows()
                        }
                    }
                }
                FlareViewPresentation.State -> when (state.status) {
                    FlareApplicationViewStatus.Empty, FlareApplicationViewStatus.Error -> Box(
                        Modifier.fillMaxSize().verticalScroll(rememberScrollState()), contentAlignment = Alignment.Center,
                    ) {
                        if (state.status == FlareApplicationViewStatus.Empty) {
                            if (empty != null) empty() else EmptyState(state.emptyTitle ?: emptyTitle, icon = "chats")
                        } else EmptyState(
                            title = state.error.orEmpty(),
                            description = errorDescription,
                            actionText = retryLabel.takeIf { onRetry != null && it.isNotBlank() },
                            icon = if (errorDescription != null) "cloud-off" else "warning",
                            onAction = { retrying = focusErrorTitle; onRetry?.invoke() },
                            tone = if (errorDescription != null) FlareEmptyStateTone.Normal else FlareEmptyStateTone.Error,
                            focusTitle = focusErrorTitle,
                        )
                    }
                    FlareApplicationViewStatus.Offline -> StatusBanner(
                        text = state.error.orEmpty(), strip = true,
                        tone = FlareStatusTone.Neutral,
                        actionText = retryLabel.takeIf { onRetry != null && it.isNotBlank() },
                        onAction = onRetry,
                    )
                    else -> BoxWithConstraints(Modifier.fillMaxSize().clearAndSetSemantics {}) {
                        val count = conversationSkeletonRows(maxHeight, flareCompactOverlays())
                        if (count == null) Skeleton(SkeletonVariant.Conversation, still = true)
                        else Skeleton(SkeletonVariant.Conversation, rows = count, still = true)
                    }
                }
            }
        }
        if (state.status == FlareApplicationViewStatus.Ready) archived?.invoke()
        if (state.hasMore && onLoadMore != null && loadMoreLabel.isNotBlank()) {
            Box(Modifier.fillMaxWidth().padding(FlareSizes.spacingSm)) {
                Button(label = loadMoreLabel, size = FlareControlSize.Lg, block = true, onClick = onLoadMore)
            }
        }
    }
}

@Composable
fun FriendListContainer(
    state: FlareApplicationViewState<List<Any>> = FlareApplicationViewState(),
    onRetry: (() -> Unit)? = null,
    retryLabel: String = "",
    emptyTitle: String = "",
    header: (@Composable () -> Unit)? = null,
    search: (@Composable () -> Unit)? = null,
    /** Under the search field, above the list (the phone directory's 群聊 / 新的好友 / 黑名单 entries). */
    filters: (@Composable () -> Unit)? = null,
    content: @Composable () -> Unit,
) = ConversationListContainer(
    state = state,
    onRetry = onRetry,
    retryLabel = retryLabel,
    emptyTitle = emptyTitle,
    header = header,
    search = search,
    filters = filters,
    content = content,
)
