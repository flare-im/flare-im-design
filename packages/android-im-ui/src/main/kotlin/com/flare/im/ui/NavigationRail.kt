package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.hoverable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Popup

/**
 * Account and global tools above an [IMAppKit] rail. The host supplies localized labels (including
 * the shortcut in [searchLabel]) and owns [newExpanded] so a keyboard command can open the same menu.
 */
data class FlareNavigationRailHeader(
    val userId: String,
    val displayName: String,
    val avatarUrl: String? = null,
    val onAvatar: () -> Unit,
    val newLabel: String,
    val newItems: List<FlareActionItem>,
    val newExpanded: Boolean,
    val onNewExpandedChange: (Boolean) -> Unit,
    val onNewAction: (String) -> Unit,
    val searchLabel: String,
    val onSearch: () -> Unit,
)

/** The IM shell keeps its rail at desktop widths. */
internal fun imShellNavigation(mode: FlareApplicationResponsiveMode): FlareApplicationNavigationPresentation =
    if (mode == FlareApplicationResponsiveMode.Mobile) FlareApplicationNavigationPresentation.Bottom
    else FlareApplicationNavigationPresentation.Rail

internal fun navigationWidth(presentation: FlareApplicationNavigationPresentation) = when (presentation) {
    FlareApplicationNavigationPresentation.Bottom -> 0.dp
    FlareApplicationNavigationPresentation.Rail -> FlareSizes.navigationRailWidth
    FlareApplicationNavigationPresentation.Sidebar -> FlareSizes.primaryPaneMinWidth
    FlareApplicationNavigationPresentation.ExpandedSidebar -> FlareSizes.primaryPaneDefaultWidth
}

@Composable
internal fun ApplicationNavigationRail(
    items: List<FlareApplicationNavigationItem>,
    header: FlareNavigationRailHeader?,
    presentation: FlareApplicationNavigationPresentation,
    modifier: Modifier,
    tab: @Composable (FlareApplicationNavigationItem, Modifier) -> Unit,
) {
    val scroll = rememberScrollState()
    val requesters = remember(items.size) { List(items.size) { FocusRequester() } }
    val enabled = items.indices.filter { items[it].enabled }
    Column(
        modifier.fillMaxHeight().background(flareColors().bgSecondary)
            .windowInsetsPadding(WindowInsets.systemBars.union(WindowInsets.displayCutout)
                .only(WindowInsetsSides.Start + WindowInsetsSides.Vertical))
            .width(navigationWidth(presentation))
            .verticalScroll(scroll).padding(vertical = FlareSizes.spacingMd),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        if (header != null) {
            LaunchedEffect(header.newExpanded) {
                // A keyboard command can open the menu while the trigger is scrolled out of view.
                if (header.newExpanded) scroll.scrollTo(0)
            }
            RailTools(header)
        }
        Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            items.forEachIndexed { index, item ->
                key(item.id) {
                    tab(item, Modifier.fillMaxWidth().focusRequester(requesters[index]).onPreviewKeyEvent { event ->
                        val next = verticalFocusTarget(event.key, enabled, index) ?: return@onPreviewKeyEvent false
                        if (event.type == KeyEventType.KeyDown) requesters[next].requestFocus()
                        true
                    })
                }
            }
        }
    }
}

@Composable
private fun RailTools(header: FlareNavigationRailHeader) {
    val name = header.displayName.ifBlank { header.userId }
    val newButton = remember { FocusRequester() }
    LaunchedEffect(header.newExpanded) {
        // Opening from a keyboard shortcut must leave the trigger focused when the popup closes.
        if (header.newExpanded) newButton.requestFocus()
    }
    RailHint(name) {
        Box(
            Modifier.size(FlareSizes.touchTarget).clickable(role = Role.Button, onClick = header.onAvatar),
            contentAlignment = Alignment.Center,
        ) {
            Box(Modifier.clearAndSetSemantics { contentDescription = name }) {
                Avatar(header.userId, name, size = FlareSizes.avatarSize, avatarUrl = header.avatarUrl)
            }
        }
    }
    Box(Modifier.size(FlareSizes.touchTarget).focusRequester(newButton).navigationFocusRing()) {
        IconButton(
            icon = "add",
            contentDescription = header.newLabel,
            variant = FlareIconButtonVariant.Solid,
            customSize = FlareSizes.navigationRailNewSize,
            onClick = { header.onNewExpandedChange(true) },
        )
        ActionMenu(
            expanded = header.newExpanded,
            items = header.newItems,
            label = header.newLabel,
            placement = FlareActionMenuPlacement.End,
            onDismiss = {
                header.onNewExpandedChange(false)
                newButton.requestFocus()
            },
            onSelect = header.onNewAction,
        )
    }
    val searchButton = remember { FocusRequester() }
    RailHint(header.searchLabel, Modifier.focusRequester(searchButton)) {
        IconButton(
            icon = "search",
            contentDescription = header.searchLabel,
            customSize = FlareSizes.touchTarget,
            onClick = {
                searchButton.requestFocus()
                header.onSearch()
            },
        )
    }
    HorizontalDivider(Modifier.width(FlareSizes.navigationRailDividerWidth), color = flareColors().borderPrimary)
}

/** Pointer hover and keyboard focus reveal the same name without shifting the navigation. */
@Composable
private fun RailHint(label: String, modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val interaction = remember { MutableInteractionSource() }
    val hovered by interaction.collectIsHoveredAsState()
    var focused by remember { mutableStateOf(false) }
    Box(modifier.size(FlareSizes.touchTarget).hoverable(interaction).navigationFocusRing { focused = it }) {
        content()
        if (hovered || focused) {
            val colors = flareColors()
            Popup(popupPositionProvider = remember {
                ActionMenuPositionProvider(shadowRoom = 0, edgeMargin = 0, placement = FlareActionMenuPlacement.End)
            }) {
                Text(
                    label,
                    modifier = Modifier.clearAndSetSemantics {}
                        .background(colors.textPrimary, RoundedCornerShape(FlareSizes.radiusSm))
                        .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacingXs),
                    color = colors.bgPrimary,
                    fontSize = FlareSizes.fontSizeSm,
                )
            }
        }
    }
}

@Composable
internal fun Modifier.navigationFocusRing(onFocus: (Boolean) -> Unit = {}): Modifier {
    var focused by remember { mutableStateOf(false) }
    val outline = if (focused) Modifier.border(
        FlareSizes.componentFocusRingWidth, flareColors().borderSelected, RoundedCornerShape(FlareSizes.radiusMd),
    ) else Modifier
    return onFocusChanged {
        focused = it.hasFocus
        onFocus(it.hasFocus)
    }.then(outline)
}

@Composable
internal fun ApplicationNavigationIcon(item: FlareApplicationNavigationItem) {
    val badge = item.badge
    Box(Modifier.size(FlareSizes.iconSizeLg)) {
        FlareIcon(name = item.icon, size = FlareSizes.iconSizeLg, tint = LocalContentColor.current,
            contentDescription = item.accessibilityLabel)
        if (badge != null && (badge.kind != FlareApplicationNavigationBadge.Kind.Count || flareCountBadgeDrawn(badge.count, badge.more))) {
            val description = badge.label ?: when (badge.kind) {
                FlareApplicationNavigationBadge.Kind.Count -> flareCountBadgeText(badge.count, badge.more)
                FlareApplicationNavigationBadge.Kind.Mention -> flareStrings().composerMention
                FlareApplicationNavigationBadge.Kind.Dot -> null
            }
            Box(Modifier.matchParentSize().offset(x = FlareSizes.spacingMd, y = -FlareSizes.spacing2xs)
                .wrapContentSize(unbounded = true)
                .clearAndSetSemantics { if (description != null) contentDescription = description }) {
                when (badge.kind) {
                    FlareApplicationNavigationBadge.Kind.Count -> UnreadBadge(badge.count, badge.more)
                    FlareApplicationNavigationBadge.Kind.Dot ->
                        Box(Modifier.size(FlareSizes.spacingSm).background(flareColors().error, CircleShape))
                    FlareApplicationNavigationBadge.Kind.Mention ->
                        FlareIcon(name = "mention", size = FlareSizes.iconSizeSm, tint = flareColors().errorText)
                }
            }
        }
    }
}
