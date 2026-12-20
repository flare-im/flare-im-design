package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.text.style.TextDecoration

/** Unified search results grouped by kind. Spec: Search/SearchResults. */
@Composable
fun SearchResults(
    groups: List<SearchResultGroup>,
    query: String,
    onOpen: ((SearchResultItem) -> Unit)? = null,
    onViewAll: ((SearchResultKind) -> Unit)? = null,
) {
    val nonEmpty = groups.filter { it.items.isNotEmpty() }
    if (nonEmpty.isEmpty()) {
        EmptyState(title = flareStrings().searchEmpty, description = flareStrings().searchEmptyHint, icon = "search")
        return
    }
    Column(Modifier.fillMaxWidth()) {
        nonEmpty.forEach { g ->
            SearchGroupTitle(g.label)
            g.items.forEach { item ->
                SearchResultRow(SearchRowContent.from(item), query, onOpen?.let { open -> { open(item) } })
            }
            val counted = g.total != null && g.total > g.items.size
            if (counted || g.hasMore) {
                SearchMoreRow(g, wide = false, onViewAll?.let { open -> { open(g.kind) } })
            }
        }
    }
}

@Composable
internal fun SearchMoreRow(group: SearchResultGroup, wide: Boolean, onSelect: (() -> Unit)?) {
    Text(
        flareSearchMoreText(group, flareStrings()),
        color = flareColors().primaryText,
        fontWeight = FontWeight.Medium,
        fontSize = FlareSizes.fontSizeMd,
        modifier = Modifier.fillMaxWidth()
            .then(if (onSelect != null) Modifier.clickable(role = Role.Button, onClick = onSelect) else Modifier)
            .padding(horizontal = if (wide) 21.dp else pageInset, vertical = FlareSizes.spacingSm),
    )
}

/** The truncated group's last row: the counted "查看全部 N" when the total is known, "查看更多" otherwise. */
internal fun flareSearchMoreText(group: SearchResultGroup, strings: FlareStrings): String {
    val total = group.total
    return if (total != null && total > group.items.size) strings.viewAll(total) else strings.searchViewMore
}

/** Keeps a message hit's first match in view in a long sentence (the Vue kit's excerpt): 24 before it, 128 in all. */
internal fun flareSearchExcerpt(text: String, query: String): String {
    val q = query.trim()
    val at = if (q.isEmpty()) -1 else text.indexOf(q, ignoreCase = true)
    val points = text.codePoints().toArray()
    if (at < 0 || points.size <= 128) return text
    val from = text.codePointCount(0, at)
    val start = maxOf(0, from - 24)
    val end = minOf(points.size, maxOf(start + 128, from + q.codePointCount(0, q.length) + 24))
    return (if (start > 0) "…" else "") + String(points, start, end - start) + (if (end < points.size) "…" else "")
}

internal fun highlightQuery(
    text: String, query: String, colors: FlareColors, underline: Boolean = false,
): AnnotatedString {
    val q = query.trim()
    if (q.isEmpty()) return AnnotatedString(text)
    return buildAnnotatedString {
        var start = 0
        Regex(Regex.escape(q), RegexOption.IGNORE_CASE).findAll(text).forEach { match ->
            append(text.substring(start, match.range.first))
            withStyle(SpanStyle(
                color = colors.primaryText, fontWeight = FontWeight.SemiBold,
                textDecoration = if (underline) TextDecoration.Underline else null,
            )) {
                append(match.value)
            }
            start = match.range.last + 1
        }
        append(text.substring(start))
    }
}

@Composable
internal fun SearchGroupTitle(label: String, wide: Boolean = false) {
    val horizontal = if (wide) FlareSizes.spacing2sm else 18.dp
    val size = if (wide) FlareSizes.fontSizeSm else FlareTextRoles.Section.fontSize
    Text(
        label,
        color = flareColors().textSecondary,
        fontWeight = FlareTextRoles.Section.fontWeight,
        fontSize = size,
        lineHeight = size * FlareTextRoles.ListRow.lineHeight,
        modifier = Modifier.padding(horizontal = horizontal)
            .padding(top = if (wide) FlareSizes.spacingMd else 18.dp, bottom = 5.dp)
            .semantics { heading() },
    )
}

internal data class SearchRowContent(
    val title: String,
    val subtitle: String? = null,
    val meta: String? = null,
    val icon: String? = null,
    val id: String? = null,
    val avatarUrl: String? = null,
    val group: Boolean = false,
    val message: Boolean = false,
    val avatarLocalPath: String? = null,
) {
    fun gap(wide: Boolean) = when {
        wide -> 11.dp
        else -> 9.dp
    }

    fun minHeight(wide: Boolean) = when {
        wide -> 54.dp
        id != null -> 59.dp
        else -> FlareSizes.componentListRowMinHeight
    }

    companion object {
        fun from(item: SearchResultItem, friendHint: String? = null): SearchRowContent = with(item) {
            when (kind) {
                SearchResultKind.Message -> SearchRowContent(title, subtitle, icon = "chats", message = true)
                SearchResultKind.Service -> SearchRowContent(title, subtitle, meta, icon = icon ?: "mini-app")
                SearchResultKind.Contact, SearchResultKind.Group -> {
                    val group = kind == SearchResultKind.Group
                    SearchRowContent(
                        title, subtitle = subtitle.takeIf { friendHint == null },
                        meta = if (group) meta else friendHint ?: meta,
                        id = id, avatarUrl = avatarUrl, group = group, avatarLocalPath = avatarLocalPath,
                    )
                }
            }
        }
    }
}

@Composable
internal fun SearchResultRow(
    row: SearchRowContent,
    query: String,
    onSelect: (() -> Unit)?,
    wide: Boolean = false,
    active: Boolean = false,
    onHover: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val accent = if (active) colors.primaryText else colors.textSecondary
    val tile = if (wide) Modifier.clip(RoundedCornerShape(9.dp)) else Modifier
    val hover = if (!wide || onHover == null) Modifier else Modifier.pointerInput(onHover) {
        awaitPointerEventScope {
            while (true) {
                if (awaitPointerEvent().type == PointerEventType.Move) onHover()
            }
        }
    }
    Row(
        tile.fillMaxWidth().heightIn(min = row.minHeight(wide))
            .then(if (active) Modifier.background(colors.bgSelected).semantics { selected = true } else Modifier)
            .then(hover)
            .then(if (onSelect != null) Modifier.clickable(role = Role.Button, onClick = onSelect) else Modifier)
            .padding(horizontal = if (wide) FlareSizes.spacingMd else 18.dp, vertical = if (wide) 7.dp else FlareSizes.spacingMd),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(row.gap(wide)),
    ) {
        if (row.icon != null) {
            FlareIcon(row.icon, size = FlareSizes.iconSizeMd, tint = if (wide) accent else colors.textPrimary)
        } else if (row.id != null) {
            Avatar(
                userId = row.id, displayName = row.title, avatarUrl = row.avatarUrl,
                size = if (wide) 36.dp else FlareSizes.componentListAvatarSize, group = row.group,
                localPath = row.avatarLocalPath,
            )
        }
        Column(Modifier.weight(1f)) { SearchRowLabel(row, query, wide, active) }
        if (!row.meta.isNullOrEmpty()) {
            Text(
                row.meta, color = colors.textSecondary,
                fontSize = FlareSizes.fontSizeMd,
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        if (onSelect != null) FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = accent)
    }
}

@Composable
private fun SearchRowLabel(row: SearchRowContent, query: String, wide: Boolean, active: Boolean) {
    val colors = flareColors()
    val role = if (wide) FlareTextRoles.ListRow else FlareTextRoles.ListRowMobile
    Text(
        highlightQuery(row.title, query, colors, underline = wide && active),
        color = if (active) colors.primaryText else colors.textPrimary,
        fontSize = role.fontSize, lineHeight = role.fontSize * role.lineHeight,
        fontWeight = if (active) FontWeight.SemiBold else role.fontWeight,
        maxLines = 1, overflow = TextOverflow.Ellipsis,
    )
    if (!row.subtitle.isNullOrEmpty()) {
        val subtitle = if (row.message) flareSearchExcerpt(row.subtitle, query) else row.subtitle
        Text(
            highlightQuery(subtitle, query, colors, underline = wide && active),
            modifier = Modifier.padding(top = 3.dp),
            color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
            lineHeight = FlareSizes.fontSizeLg * role.lineHeight,
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}
