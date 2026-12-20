package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.text.font.FontWeight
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
    val searchAccessibilityLabel: String = searchLabel,
    val searchOpen: Boolean = false,
    val avatarLocalPath: String? = null,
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
    val colors = flareColors()
    val scroll = rememberScrollState()
    val requesters = remember(items.size) { List(items.size) { FocusRequester() } }
    val enabled = items.indices.filter { items[it].enabled }
    Column(
        modifier.fillMaxHeight().background(flareColors().bgSecondary)
            .windowInsetsPadding(WindowInsets.systemBars.union(WindowInsets.displayCutout)
                .only(WindowInsetsSides.Start + WindowInsetsSides.Vertical))
            .width(navigationWidth(presentation))
            .drawBehind {
                val x = if (layoutDirection == androidx.compose.ui.unit.LayoutDirection.Ltr) size.width - 0.5.dp.toPx() else 0.5.dp.toPx()
                drawLine(colors.borderPrimary, Offset(x, 0f), Offset(x, size.height), 1.dp.toPx())
            }
            .verticalScroll(scroll).padding(start = 4.dp, end = 4.dp, top = 14.dp, bottom = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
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
    RailHint(name) {
        Box(
            Modifier.size(FlareSizes.touchTarget).clickable(role = Role.Button, onClick = header.onAvatar),
            contentAlignment = Alignment.Center,
        ) {
            Box(Modifier.border(1.dp, flareColors().textPrimary.copy(alpha = 0.05f), CircleShape)
                .clearAndSetSemantics { contentDescription = name }) {
                Avatar(header.userId, name, size = FlareSizes.avatarSize, avatarUrl = header.avatarUrl, localPath = header.avatarLocalPath)
            }
        }
    }
    Spacer(Modifier.height(11.dp))
    QuickMenu(
        items = header.newItems, label = header.newLabel, rail = true,
        expanded = header.newExpanded, onExpandedChange = header.onNewExpandedChange, onSelect = header.onNewAction,
    )
    Spacer(Modifier.height(FlareSizes.spacing2xs))
    val searchButton = remember { FocusRequester() }
    RailHint(header.searchLabel, Modifier.focusRequester(searchButton)) {
        val colors = flareColors()
        val shape = RoundedCornerShape(FlareSizes.radiusCard)
        FlareIconControl(
            label = header.searchAccessibilityLabel,
            onClick = { searchButton.requestFocus(); header.onSearch() },
            modifier = if (header.searchOpen) Modifier.background(colors.bgTertiary, shape) else Modifier,
            shape = shape,
        ) {
            FlareIcon("search", size = FlareSizes.iconSizeLg, tint = if (header.searchOpen) colors.textPrimary else colors.textSecondary)
        }
    }
    HorizontalDivider(
        Modifier.padding(top = 10.dp, bottom = 13.dp).width(FlareSizes.navigationRailDividerWidth),
        color = lerp(flareColors().borderPrimary, flareColors().textSecondary, 0.12f),
    )
}

/** A single solid disc inside the header or rail's larger target. */
@Composable
fun NewActionButton(contentDescription: String, expanded: Boolean, rail: Boolean = false, onClick: () -> Unit) {
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusCard)
    FlareIconControl(
        label = contentDescription, onClick = onClick,
        minSize = FlareSizes.touchTarget, shape = shape,
        modifier = if (expanded && rail) Modifier.background(colors.bgTertiary, shape) else Modifier,
    ) {
        val halo = if (expanded && !rail) Modifier.background(colors.bgSelected, CircleShape)
            .padding(FlareSizes.spacingXs) else Modifier
        Box(
            halo.size(if (rail) FlareSizes.navigationRailNewSize else FlareSizes.componentHeaderNewSize)
                .background(colors.primary, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            if (rail) RailAddIcon() else FlareIcon("add", size = FlareSizes.iconSizeMd, tint = Color.White)
        }
    }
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
internal fun ApplicationNavigationIcon(item: FlareApplicationNavigationItem, surface: Color) {
    val badge = item.badge
    Box(Modifier.size(49.dp, 29.dp), contentAlignment = Alignment.Center) {
        FlareIcon(item.icon, FlareSizes.iconSizeLg, LocalContentColor.current, item.accessibilityLabel)
        if (badge != null && (badge.kind != FlareApplicationNavigationBadge.Kind.Count || flareCountBadgeDrawn(badge.count, badge.more))) {
            val description = badge.label ?: when (badge.kind) {
                FlareApplicationNavigationBadge.Kind.Count -> flareCountBadgeText(badge.count, badge.more)
                FlareApplicationNavigationBadge.Kind.Mention -> flareStrings().composerMention
                FlareApplicationNavigationBadge.Kind.Dot -> null
            }
            Box(Modifier.align(Alignment.TopEnd).offset(x = 1.dp, y = -5.dp)
                .wrapContentSize(Alignment.TopEnd, unbounded = true)
                .clearAndSetSemantics { if (description != null) contentDescription = description }) {
                when (badge.kind) {
                    FlareApplicationNavigationBadge.Kind.Count -> Box(
                        Modifier.defaultMinSize(minWidth = 20.dp, minHeight = 20.dp)
                            .background(flareColors().errorText, CircleShape).border(2.dp, surface, CircleShape)
                            .padding(horizontal = 5.dp, vertical = 2.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(flareCountBadgeText(badge.count, badge.more), fontSize = FlareSizes.fontSizeXs,
                            lineHeight = FlareSizes.fontSizeXs * 1.25f, fontWeight = FontWeight.SemiBold, color = Color.White)
                    }
                    FlareApplicationNavigationBadge.Kind.Dot ->
                        Box(Modifier.size(FlareSizes.spacingSm).background(flareColors().errorText, CircleShape))
                    FlareApplicationNavigationBadge.Kind.Mention ->
                        FlareIcon(name = "mention", size = FlareSizes.iconSizeSm, tint = flareColors().errorText)
                }
            }
        }
    }
}
