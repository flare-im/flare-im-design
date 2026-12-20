package com.flare.im.ui

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp

/** Only activating [Lookup] authorizes a directory query. Editing always returns to local results. */
sealed interface FlareSearchAction {
    data class Open(val item: SearchResultItem) : FlareSearchAction
    data class OpenRecent(val conversation: ConversationRowData) : FlareSearchAction
    data object AddFriend : FlareSearchAction
    data object ServiceCenter : FlareSearchAction
    data object Lookup : FlareSearchAction
    data object Retry : FlareSearchAction
    data object Submit : FlareSearchAction
    data class ViewAll(val group: SearchResultGroup) : FlareSearchAction
}

internal sealed interface SearchLine {
    data class Heading(val title: String) : SearchLine
    data object RecentConversations : SearchLine
    data object QuickAccess : SearchLine
    data object LocalEmpty : SearchLine
    data object RemoteEmpty : SearchLine
    data object Empty : SearchLine
    data class Option(val action: FlareSearchAction) : SearchLine
}

private val SearchResultKind.section: FlareSearchSectionKind
    get() = when (this) {
        SearchResultKind.Contact -> FlareSearchSectionKind.Friends
        SearchResultKind.Group -> FlareSearchSectionKind.Groups
        SearchResultKind.Message -> FlareSearchSectionKind.Messages
        SearchResultKind.Service -> FlareSearchSectionKind.Services
    }

/** Keep row identity scoped to the section. An account, message and group may share an ID. */
internal fun globalSearchLines(
    snapshot: FlareSearchSnapshot,
    recentConversations: List<ConversationRowData>,
    directory: FlareSearchSnapshot?,
    hasServices: Boolean = true,
): List<SearchLine> = buildList {
    val query = snapshot.criteria.query
    if (snapshot.state == FlareSearchState.Loading || snapshot.state == FlareSearchState.Failure) return@buildList
    val groups = snapshot.groups.associateBy { it.kind.section }
    val hits = groups.mapValues { (_, group) -> group.items.associateBy { it.id } }
    val recent = recentConversations.take(RECENT_CONVERSATION_LIMIT).associateBy { it.id }
    val layout = flareLayoutGlobalSearch(query, hits.mapValues { it.value.keys.toList() }, recent.keys.toList())
    for (section in layout.sections) {
        if (section.kind == FlareSearchSectionKind.RecentConversations) {
            add(SearchLine.RecentConversations)
            section.ids.forEach { add(SearchLine.Option(FlareSearchAction.OpenRecent(recent.getValue(it)))) }
        } else {
            add(SearchLine.Heading(groups.getValue(section.kind).label))
            val items = hits.getValue(section.kind)
            section.ids.forEach { add(SearchLine.Option(FlareSearchAction.Open(items.getValue(it)))) }
            val group = groups.getValue(section.kind)
            if (group.hasMore) add(SearchLine.Option(FlareSearchAction.ViewAll(group)))
        }
    }
    if (layout.quickAccess) {
        add(SearchLine.QuickAccess)
        add(SearchLine.Option(FlareSearchAction.AddFriend))
        if (hasServices) add(SearchLine.Option(FlareSearchAction.ServiceCenter))
    }
    if (!layout.lookup) return@buildList
    val extra = directory?.takeIf { it.criteria == snapshot.criteria }
    if (extra == null) {
        if (layout.localEmpty) add(SearchLine.LocalEmpty)
        add(SearchLine.Option(FlareSearchAction.Lookup))
    } else if (extra.state == FlareSearchState.Success) {
        val groupsWithHits = extra.groups.filter { it.items.isNotEmpty() }
        if (groupsWithHits.isEmpty()) add(if (layout.localEmpty) SearchLine.Empty else SearchLine.RemoteEmpty)
        for (group in groupsWithHits) {
            add(SearchLine.Heading(group.label))
            group.items.forEach { add(SearchLine.Option(FlareSearchAction.Open(it))) }
        }
    }
}

/** Only the selected result's identity survives closing the panel. Never restore a lookup or a stale row index. */
internal fun SearchLine.selectionKey(): String? = when (val action = (this as? SearchLine.Option)?.action) {
    is FlareSearchAction.Open -> "${action.item.kind.name}:${action.item.id}"
    is FlareSearchAction.OpenRecent -> "recent:${action.conversation.id}"
    else -> null
}

internal fun initialSearchSelection(rows: List<SearchLine>, selected: String? = null): Int {
    if (selected != null) {
        val index = rows.indexOfFirst { it.selectionKey() == selected }
        if (index >= 0) return index
    }
    return rows.indexOfFirst { it is SearchLine.Option && it.action != FlareSearchAction.Lookup }
}

internal fun searchKeyTarget(key: Key, rows: List<SearchLine>, active: Int, composing: Boolean): Int? {
    if (composing) return null
    return when (key) {
        Key.Enter, Key.NumPadEnter -> if (active < 0) {
            rows.indexOfFirst { it is SearchLine.Option && it.action is FlareSearchAction.Open }.takeIf { it >= 0 }
        } else active.takeIf { rows.getOrNull(it) is SearchLine.Option }
        Key.DirectionDown, Key.DirectionUp -> verticalFocusTarget(key, rows.indices.filter { rows[it] is SearchLine.Option }, active)
        else -> null
    }
}

/**
 * Controlled global search for a full page or a [GlobalSearchOverlay]. The host owns the text,
 * local/remote snapshots and inbox order. Keep it in a SaveableStateProvider while opening a result.
 */
@Composable
fun GlobalSearchPanel(
    value: TextFieldValue,
    snapshot: FlareSearchSnapshot,
    filters: Map<String, String>,
    recentConversations: List<ConversationRowData>,
    directory: FlareSearchSnapshot?,
    onValueChange: (TextFieldValue) -> Unit,
    onFilter: (String) -> Unit,
    onAction: (FlareSearchAction) -> Unit,
    wide: Boolean,
    modifier: Modifier = Modifier,
    autofocus: Boolean = true,
    hasServices: Boolean = true,
) {
    val field = remember { FocusRequester() }
    LaunchedEffect(Unit) { if (autofocus) field.requestFocus() }
    val lines = remember(snapshot, recentConversations, directory, hasServices) {
        globalSearchLines(snapshot, recentConversations, directory, hasServices)
    }
    val composing = value.composition != null
    // Directory hits extend the same list without moving the user's scroll anchor.
    val scroll = rememberSaveable(snapshot.criteria, saver = LazyListState.Saver) { LazyListState() }
    // A refreshed service menu must never move the cursor onto the directory row.
    var selected by rememberSaveable(snapshot.criteria, wide) { mutableStateOf<String?>(null) }
    var active by remember(lines, wide) { mutableIntStateOf(if (wide) initialSearchSelection(lines, selected) else -1) }
    val select: (Int) -> Unit = { index ->
        active = index
        (lines.getOrNull(index) as? SearchLine.Option)?.let {
            if (wide) selected = it.selectionKey()
            onAction(it.action)
            if (it.action == FlareSearchAction.Lookup) field.requestFocus()
        }
    }
    val keys = searchNavigationKeys(lines, active, composing, scroll, select) { active = it }
    Column(modifier.fillMaxWidth()) {
        GlobalSearchHeader(
            value, onValueChange, snapshot, filters, field, keys, wide, onFilter, onAction,
        )
        SearchFeedback(snapshot) { onAction(FlareSearchAction.Retry) }
        val searching = LocalFlareAppStrings.current.addFriendSearching
        if (snapshot.state == FlareSearchState.Loading) {
            EmptyState(title = searching, loading = true)
            return@Column
        }
        val padding = if (wide) PaddingValues(9.dp, 4.dp, 9.dp, 12.dp) else PaddingValues(bottom = FlareSizes.spacingLg)
        LazyColumn(Modifier.fillMaxWidth().weight(1f), state = scroll, contentPadding = padding) {
            items(lines.size) { index ->
                SearchLineView(
                    lines[index], snapshot.criteria.query, active == index, wide,
                    onHover = { active = index },
                    onSelect = { if (!composing) select(index) },
                )
            }
            if (directory?.criteria == snapshot.criteria) item {
                if (directory.state == FlareSearchState.Loading) EmptyState(title = searching, loading = true)
                else SearchFeedback(directory) { onAction(FlareSearchAction.Lookup) }
            }
        }
    }
}

private fun searchNavigationKeys(
    lines: List<SearchLine>,
    active: Int,
    composing: Boolean,
    scroll: LazyListState,
    select: (Int) -> Unit,
    move: (Int) -> Unit,
): Modifier = Modifier.onPreviewKeyEvent { event ->
    val target = searchKeyTarget(event.key, lines, active, composing) ?: return@onPreviewKeyEvent false
    if (event.type == KeyEventType.KeyDown) {
        if (event.key == Key.Enter || event.key == Key.NumPadEnter) {
            select(target)
        } else {
            move(target)
            val layout = scroll.layoutInfo
            val row = layout.visibleItemsInfo.firstOrNull { it.index == target }
            if (row == null || row.offset < layout.viewportStartOffset || row.offset + row.size > layout.viewportEndOffset) {
                scroll.requestScrollToItem(target)
            }
        }
    }
    true
}

@Composable
private fun GlobalSearchHeader(
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    snapshot: FlareSearchSnapshot,
    filters: Map<String, String>,
    field: FocusRequester,
    keys: Modifier,
    wide: Boolean,
    onFilter: (String) -> Unit,
    onAction: (FlareSearchAction) -> Unit,
) {
    val strings = LocalFlareAppStrings.current
    val inset = if (wide) {
        Modifier.heightIn(min = FlareSizes.headerHeightMobile).padding(top = 7.dp, bottom = 5.dp)
    } else {
        Modifier.padding(horizontal = FlareSizes.spacingLg)
            .padding(top = FlareSizes.spacing2md, bottom = FlareSizes.spacingMd)
    }
    Box(inset) {
        SearchBar(
            value = value, onValueChange = onValueChange, placeholder = strings.searchLocalPlaceholder,
            loading = snapshot.state == FlareSearchState.Loading,
            onSubmit = { onAction(FlareSearchAction.Submit) },
            inputModifier = keys.focusRequester(field),
            onEscape = if (wide) LocalFlareOverlayFinish.current else null,
        )
    }
    if (wide) HorizontalDivider(color = flareColors().borderPrimary)
    FilterTabs(
        filters.map { FlareFilterTabOption(it.key, it.value) }, snapshot.criteria.filterId,
        onSelect = { onFilter(it); field.requestFocus() }, enabled = value.composition == null, search = true,
    )
}

@Composable
private fun SearchFeedback(snapshot: FlareSearchSnapshot, onRetry: () -> Unit) {
    val error = snapshot.error ?: snapshot.warning ?: return
    Box(Modifier.padding(horizontal = FlareSizes.spacingMd).padding(bottom = FlareSizes.spacingSm)) {
        StatusBanner(
            text = error,
            tone = if (snapshot.error == null) FlareStatusTone.Warning else FlareStatusTone.Danger,
            actionText = flareStrings().retry, onAction = onRetry,
        )
    }
}

@Composable
private fun SearchLineView(
    line: SearchLine, query: String, active: Boolean, wide: Boolean,
    onHover: () -> Unit, onSelect: () -> Unit,
) {
    val strings = LocalFlareAppStrings.current
    when (line) {
        is SearchLine.Heading -> SearchGroupTitle(line.title, wide)
        SearchLine.RecentConversations -> SearchGroupTitle(strings.searchRecentConversations, wide)
        SearchLine.QuickAccess -> SearchGroupTitle(strings.searchQuickAccess, wide)
        SearchLine.RemoteEmpty -> Text(
            flareStrings().noResults, modifier = Modifier.fillMaxWidth().padding(FlareSizes.spacingLg),
            textAlign = TextAlign.Center, color = flareColors().textTertiary, fontSize = FlareSizes.fontSizeMd,
        )
        SearchLine.Empty, SearchLine.LocalEmpty -> Text(
            if (line == SearchLine.LocalEmpty) strings.searchLocalOnly else flareStrings().noResults,
            modifier = Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingLg, vertical = 40.dp),
            textAlign = TextAlign.Center,
            color = flareColors().textSecondary, fontSize = FlareSizes.fontSizeMd,
        )
        is SearchLine.Option -> {
            val row = when (val action = line.action) {
                is FlareSearchAction.ViewAll -> return SearchMoreRow(action.group, wide, onSelect)
                is FlareSearchAction.Open -> SearchRowContent.from(action.item, friendHint = strings.searchMessageFriend)
                is FlareSearchAction.OpenRecent -> with(action.conversation) {
                    SearchRowContent(title, id = id, avatarUrl = avatarUrl, group = kind == FlareConversationKind.Group, avatarLocalPath = avatarLocalPath)
                }
                FlareSearchAction.AddFriend -> SearchRowContent(strings.shellAddFriend, icon = "person-add")
                FlareSearchAction.ServiceCenter -> SearchRowContent(strings.meServiceCenter, icon = "mini-app")
                FlareSearchAction.Lookup -> SearchRowContent(
                    strings.searchLookupRemote, subtitle = strings.searchLookupRemoteHint, icon = "globe",
                )
                else -> error("Not a result row")
            }
            SearchResultRow(
                row, if (line.action == FlareSearchAction.Lookup) "" else query, onSelect,
                wide = wide, active = active, onHover = onHover,
            )
        }
    }
}
