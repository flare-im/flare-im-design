package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.text.input.TextFieldValue

/** Only activating [Lookup] authorizes a directory query. Editing always returns to local results. */
sealed interface FlareSearchAction {
    data class Open(val item: SearchResultItem) : FlareSearchAction
    data class Recent(val term: String) : FlareSearchAction
    data object Lookup : FlareSearchAction
    data object ClearRecent : FlareSearchAction
    data object Retry : FlareSearchAction
    data object Submit : FlareSearchAction
    data object ShowLocal : FlareSearchAction
}

internal sealed interface SearchLine {
    data class Heading(val title: String) : SearchLine
    data object History : SearchLine
    data object LocalEmpty : SearchLine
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
    recent: List<String>,
    remote: Boolean,
): List<SearchLine> = buildList {
    val query = snapshot.criteria.query
    if (snapshot.state == FlareSearchState.Loading) return@buildList
    val groups = snapshot.groups.associateBy { it.kind.section }
    val hits = groups.mapValues { (_, group) -> group.items.associateBy { it.id } }
    val layout = flareLayoutGlobalSearch(query, hits.mapValues { it.value.keys.toList() }, recent)
    for (section in layout.sections) {
        if (section.kind == FlareSearchSectionKind.Recent) {
            add(SearchLine.History)
            section.ids.forEach { add(SearchLine.Option(FlareSearchAction.Recent(it))) }
        } else {
            add(SearchLine.Heading(groups.getValue(section.kind).label))
            val items = hits.getValue(section.kind)
            section.ids.forEach { add(SearchLine.Option(FlareSearchAction.Open(items.getValue(it)))) }
        }
    }
    if (layout.localEmpty && snapshot.state == FlareSearchState.Success) {
        add(if (remote) SearchLine.Empty else SearchLine.LocalEmpty)
    }
    if (layout.lookup && !remote) add(SearchLine.Option(FlareSearchAction.Lookup))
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
 * Controlled global search for a full page or a [Modal]. The host owns the text, local/remote
 * snapshots and history. Keep this panel in a SaveableStateProvider while opening a result.
 */
@Composable
fun GlobalSearchPanel(
    value: TextFieldValue,
    snapshot: FlareSearchSnapshot,
    filters: Map<String, String>,
    recent: List<String>,
    remote: Boolean,
    onValueChange: (TextFieldValue) -> Unit,
    onFilter: (String) -> Unit,
    onAction: (FlareSearchAction) -> Unit,
    onCancel: () -> Unit,
    modifier: Modifier = Modifier,
    autofocus: Boolean = true,
) {
    val strings = LocalFlareAppStrings.current
    val field = remember { FocusRequester() }
    LaunchedEffect(Unit) { if (autofocus) field.requestFocus() }
    val lines = remember(snapshot, recent, remote) { globalSearchLines(snapshot, recent, remote) }
    val composing = value.composition != null
    val waiting = snapshot.state == FlareSearchState.Loading
    // Keep both positions alive. A directory lookup is a detour from the last local row.
    val localList = rememberSaveable(snapshot.criteria, saver = LazyListState.Saver) { LazyListState() }
    val remoteList = rememberSaveable(snapshot.criteria, saver = LazyListState.Saver) { LazyListState() }
    val scroll = if (remote) remoteList else localList
    // A refreshed service menu must never move the cursor onto the directory row.
    var active by remember(lines) { mutableIntStateOf(-1) }
    val select = { index: Int ->
        active = index
        (lines.getOrNull(index) as? SearchLine.Option)?.let {
            onAction(it.action)
            if (it.action is FlareSearchAction.Recent || it.action == FlareSearchAction.Lookup) field.requestFocus()
        }
    }
    val keys = Modifier.onPreviewKeyEvent { event ->
        val target = searchKeyTarget(event.key, lines, active, composing) ?: return@onPreviewKeyEvent false
        if (event.type == KeyEventType.KeyDown) {
            if (event.key == Key.Enter || event.key == Key.NumPadEnter) {
                select(target)
            } else {
                active = target
                val layout = scroll.layoutInfo
                val row = layout.visibleItemsInfo.firstOrNull { it.index == target }
                if (row == null || row.offset < layout.viewportStartOffset || row.offset + row.size > layout.viewportEndOffset) {
                    scroll.requestScrollToItem(target)
                }
            }
        }
        true
    }
    Column(modifier.fillMaxWidth()) {
        Column(
            Modifier.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            SearchPanelField(
                value, onValueChange, field, strings.searchLocalPlaceholder, waiting,
                onSubmit = { onAction(FlareSearchAction.Submit) }, onCancel = onCancel, modifier = keys,
            )
            if (remote) {
                Button(label = flareStrings().back, variant = FlareButtonVariant.Text, onClick = { onAction(FlareSearchAction.ShowLocal) })
                SearchGroupTitle(strings.searchLookupRemote)
            } else FilterTabs(
                filters.map { FlareFilterTabOption(it.key, it.value) }, snapshot.criteria.filterId,
                onSelect = { onFilter(it); field.requestFocus() }, enabled = !composing,
            )
        }
        HorizontalDivider(color = flareColors().borderSecondary)
        SearchFeedback(snapshot) { onAction(FlareSearchAction.Retry) }
        key(remote) {
            LazyColumn(Modifier.fillMaxWidth().weight(1f), state = scroll) {
                items(lines.size) { index ->
                    SearchLineView(
                        lines[index], snapshot.criteria.query, active == index,
                        onClear = { active = -1; onAction(FlareSearchAction.ClearRecent); field.requestFocus() },
                        onSelect = { if (!composing) select(index) },
                    )
                }
            }
        }
    }
}

@Composable
private fun SearchFeedback(snapshot: FlareSearchSnapshot, onRetry: () -> Unit) {
    val error = snapshot.error ?: snapshot.warning ?: return
    StatusBanner(
        text = error,
        tone = if (snapshot.error == null) FlareStatusTone.Warning else FlareStatusTone.Danger,
        actionText = flareStrings().retry, onAction = onRetry,
    )
}

@Composable
private fun SearchLineView(
    line: SearchLine,
    query: String,
    active: Boolean,
    onClear: () -> Unit,
    onSelect: () -> Unit,
) {
    val colors = flareColors()
    val modifier = if (active) Modifier.background(colors.bgSelected).semantics { selected = true } else Modifier
    when (line) {
        is SearchLine.Heading -> SearchGroupTitle(line.title)
        SearchLine.History -> RecentSearchHeader(onClear)
        SearchLine.Empty -> EmptyState(title = flareStrings().searchEmpty, icon = "search")
        SearchLine.LocalEmpty -> Text(
            LocalFlareAppStrings.current.searchLocalOnly,
            modifier = Modifier.padding(FlareSizes.spacingLg),
            color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd,
        )
        is SearchLine.Option -> when (val action = line.action) {
            is FlareSearchAction.Open -> SearchResultRow(action.item, query, { onSelect() }, modifier)
            is FlareSearchAction.Recent -> RecentSearchRow(action.term, { onSelect() }, modifier)
            FlareSearchAction.Lookup -> Box(modifier.fillMaxWidth()) {
                Button(
                    label = LocalFlareAppStrings.current.searchLookupRemote, variant = FlareButtonVariant.Text,
                    block = true, maintainTouchTarget = true, onClick = onSelect,
                )
            }
            else -> error("Not a result row")
        }
    }
}
