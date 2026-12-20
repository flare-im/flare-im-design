package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextOverflow

/**
 * My groups — group avatar, name, member count.
 * Spec: Contacts/GroupList (`GroupList`).
 */
@Suppress("NAME_SHADOWING")
@Composable
fun GroupList(
    items: List<GroupSummary>,
    emptyText: String? = null,
    onSelect: ((GroupSummary) -> Unit)? = null,
    /** Replaces the whole empty state, so it can say what to do about there being no group. */
    empty: (@Composable () -> Unit)? = null,
    /** The group shown beside the list, drawn selected (Vue `active-id`). */
    activeId: String? = null,
    /** Actions scroll with the directory even when no rows are available. */
    header: (@Composable () -> Unit)? = null,
    trailing: (@Composable (GroupSummary) -> Unit)? = null,
) {
    val strings = flareStrings()
    val emptyText = emptyText ?: strings.noGroups
    LazyColumn(if (items.isEmpty()) Modifier.fillMaxSize() else Modifier.fillMaxWidth()) {
        if (header != null) item { header() }
        if (items.isEmpty()) item {
            val bounds = if (header == null) Modifier.fillParentMaxSize() else Modifier.fillMaxWidth()
            androidx.compose.foundation.layout.Box(bounds, contentAlignment = Alignment.Center) {
                if (empty != null) empty() else EmptyState(title = emptyText)
            }
        }
        items(items, key = { it.id }) { g ->
            GroupItem(g, onSelect, active = g.id == activeId, trailing = trailing)
        }
    }
}

@Composable
internal fun GroupItem(
    group: GroupSummary, onSelect: ((GroupSummary) -> Unit)?, active: Boolean = false,
    trailing: (@Composable (GroupSummary) -> Unit)? = null,
) {
    val colors = flareColors()
    val current = if (active) Modifier.background(colors.bgSelected).drawBehind {
        val line = 3.dp.toPx()
        val x = if (layoutDirection == LayoutDirection.Rtl) size.width - line else 0f
        drawRect(colors.primary, topLeft = Offset(x, 0f), size = Size(line, size.height))
    } else Modifier
    Row(
        Modifier.fillMaxWidth().then(current)
            .then(if (onSelect != null) Modifier.clickable { onSelect(group) } else Modifier)
            .padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Avatar(group.id, group.name, size = FlareSizes.avatarSize, avatarUrl = group.avatarUrl, localPath = group.avatarLocalPath)
        Spacer(Modifier.width(FlareSizes.spacingMd))
        Column(Modifier.weight(1f)) {
            Text(
                group.name, color = if (active) colors.primaryText else colors.textPrimary,
                fontWeight = if (active) FontWeight.SemiBold else FontWeight.Medium, fontSize = FlareSizes.fontSizeLg,
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Text(flareStrings().memberCount(group.memberCount), color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm)
        }

        trailing?.invoke(group)
    }
}
