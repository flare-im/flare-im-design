package com.flare.im.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch

/**
 * Directory — contacts grouped A-Z with sticky group headers and a side index
 * bar for quick jump. When space is tight, drag over the index or use its accessibility
 * actions to reach letters between the visible labels. Spec: Contacts/ContactList (`ContactList`).
 *
 * Chinese names index by the pinyin initial of their first character and Latin names by their letter; anything
 * else goes under "#", listed last. Names are ordered by pinyin inside a letter. [Contact.indexKey] overrides both.
 *
 * [selectable] turns the rows into checkboxes: a row is checked when its id is in
 * [selectedIds] and a tap runs [onToggleSelect] instead of [onSelect]. [trailing]
 * renders per-row content at the row end (see [ContactItem]). With [selectedItems] a selectable list leads with a
 * horizontally scrolling strip of the people chosen so far (avatar, name, ✕; a tap takes the person out), named by
 * `selectedCount`. The strip lists [selectedItems] whatever [items] holds, so a search that hides a chosen person does
 * not hide the choice (Vue `FlareContactList` multi-select).
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun ContactList(
    items: List<Contact>,
    /** Hide only the side index for searches and pickers. Letter headings remain visible. */
    indexed: Boolean = true,
    loading: Boolean = false,
    onSelect: ((Contact) -> Unit)? = null,
    selectable: Boolean = false,
    selectedIds: Set<String> = emptySet(),
    onToggleSelect: ((Contact) -> Unit)? = null,
    trailing: (@Composable (Contact) -> Unit)? = null,
    /**
     * Replaces the kit's own empty state, for a directory that is empty for a reason only the host
     * knows — a filter, a permission, an invitation to add someone.
     */
    empty: (@Composable () -> Unit)? = null,
    selectedItems: List<Contact> = emptyList(),
    /** The contact shown beside the list, drawn selected (Vue `active-id`). */
    activeId: String? = null,
    /** The same anchor is used by the index, root navigation and the list itself. */
    listState: LazyListState = rememberLazyListState(),
    /** Joined group hits follow the local friend matches and share their scroll position. */
    groupMatches: List<GroupSummary> = emptyList(),
    onOpenGroup: ((GroupSummary) -> Unit)? = null,
    /** A group action independent of the row tap, such as viewing its profile. */
    groupTrailing: (@Composable (GroupSummary) -> Unit)? = null,
    /** Optional fields scroll with the list, so a keyboard never strands a picker above the actions. */
    header: (@Composable () -> Unit)? = null,
) {
    val colors = flareColors()
    if (selectable && selectedItems.isNotEmpty()) {
        Column(Modifier.fillMaxSize()) {
            ContactSelectionStrip(selectedItems, onToggleSelect)
            Box(Modifier.weight(1f).fillMaxWidth()) {
                ContactList(items, indexed, loading, onSelect, selectable, selectedIds, onToggleSelect, trailing, empty,
                    activeId = activeId, listState = listState, header = header,
                    groupMatches = groupMatches, onOpenGroup = onOpenGroup, groupTrailing = groupTrailing)
            }
        }
        return
    }
    val grouped = remember(items) { contactIndexGroups(items) }
    val index = if (indexed && grouped.size > 1) {
        ContactIndexLayout(with(LocalDensity.current) { indexLineHeight.toDp() })
    } else null
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.CenterEnd) {
        LazyColumn(state = listState, modifier = Modifier.fillMaxSize()) {
            if (header != null) item { header() }
            if (items.isEmpty() && groupMatches.isEmpty()) item {
                val bounds = if (header == null) Modifier.fillParentMaxSize() else Modifier.fillMaxWidth()
                Box(bounds, contentAlignment = Alignment.Center) {
                    if (loading) BusySpinner(FlareSizes.iconSizeXl, colors.primaryText, flareStrings().loading)
                    else if (empty != null) empty()
                    else EmptyState(title = flareStrings().noContacts)
                }
            }
            for ((letter, people) in grouped) {
                stickyHeader(key = "h-$letter") {
                    SettingsHeading(letter, Modifier.background(colors.bgPrimary))
                }
                items(people, key = { it.id }) { contact ->
                    ContactItem(
                        item = contact,
                        onSelect = onSelect?.let { cb -> { cb(contact) } },
                        selectable = selectable,
                        selected = contact.id in selectedIds,
                        onToggleSelect = onToggleSelect?.let { cb -> { cb(contact) } },
                        trailing = trailing?.let { slot -> {
                            // Custom controls own their taps. Keep those clear of the floating index.
                            Box(Modifier.padding(end = index?.labelInset ?: 0.dp)) { slot(contact) }
                        } },
                        active = contact.id == activeId,
                    )
                }
            }
            if (groupMatches.isNotEmpty()) {
                item(key = "matches/groups") { SettingsHeading(LocalFlareAppStrings.current.searchGroups) }
                items(groupMatches, key = { "matches/group/${it.id}" }) { group ->
                    ContactItem(Contact(group.id, group.name, avatarUrl = group.avatarUrl, avatarLocalPath = group.avatarLocalPath), group = true,
                        onSelect = onOpenGroup?.let { { it(group) } },
                        trailing = groupTrailing?.let { slot -> { slot(group) } })
                }
            }
        }
        if (index != null) {
            val headers = remember(grouped, header != null) {
                contactHeaderIndices(grouped).mapValues { (_, index) -> index + if (header != null) 1 else 0 }
            }
            val scope = rememberCoroutineScope()
            ContactIndexBar(headers.keys.toList(), index) { letter ->
                scope.launch { listState.scrollToItem(headers.getValue(letter)) }
            }
        }
    }
}

/** The chosen people over a selectable [ContactList]: a chip each (24 avatar, name up to 180, ✕); a tap unselects. */
@Composable
private fun ContactSelectionStrip(selected: List<Contact>, onToggleSelect: ((Contact) -> Unit)?) {
    val colors = flareColors()
    val label = flareStrings().selectedCount(selected.size)
    Row(
        Modifier.fillMaxWidth()
            .horizontalScroll(androidx.compose.foundation.rememberScrollState())
            .semantics { contentDescription = label }
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingXs),
        horizontalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(FlareSizes.spacingXs),
    ) {
        for (c in selected) {
            Row(
                Modifier.widthIn(max = 180.dp)
                    .clip(androidx.compose.foundation.shape.RoundedCornerShape(FlareSizes.radiusFull))
                    .background(colors.bgSecondary)
                    // A chosen person reads as a checked box: tapping it takes them out.
                    .toggleable(
                        value = true, enabled = onToggleSelect != null, role = androidx.compose.ui.semantics.Role.Checkbox,
                        onValueChange = { onToggleSelect?.invoke(c) },
                    )
                    .padding(
                        start = FlareSizes.spacing3xs, end = FlareSizes.spacingSm,
                        top = FlareSizes.spacing3xs, bottom = FlareSizes.spacing3xs,
                    ),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(FlareSizes.spacingXs),
            ) {
                Avatar(userId = c.id, displayName = c.name, size = FlareSizes.iconSizeLg, avatarUrl = c.avatarUrl, localPath = c.avatarLocalPath)
                Text(c.name, color = colors.textPrimary, fontSize = FlareSizes.fontSizeSm, maxLines = 1,
                    overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                FlareIcon(name = "close", size = FlareSizes.iconSizeXs, tint = colors.textTertiary)
            }
        }
    }
}
