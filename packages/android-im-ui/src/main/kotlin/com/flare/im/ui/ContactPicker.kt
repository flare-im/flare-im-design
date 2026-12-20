package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp

/** One person [ContactPicker] offers. [isSelf] marks the user themselves, whose name carries `contactPickerSelfSuffix`. */
data class FlareContactPickerEntry(
    val userId: String,
    val name: String,
    val avatarUrl: String? = null,
    val subtitle: String? = null,
    val isSelf: Boolean = false,
    val avatarLocalPath: String? = null,
)

/**
 * One tab of [ContactPicker]. The ids [FRIENDS] and [GROUP_MEMBERS] take the kit's tab names when [label] is null; any
 * other id needs its [label].
 */
data class FlareContactPickerGroup(
    val id: String,
    val label: String? = null,
    val entries: List<FlareContactPickerEntry>,
) {
    /** The tab's name: the host's label, else the kit's for a known id, else the id. */
    fun resolvedLabel(strings: FlareStrings): String = label?.takeIf { it.isNotEmpty() } ?: when (id) {
        FRIENDS -> strings.contactPickerFriends
        GROUP_MEMBERS -> strings.contactPickerGroupMembers
        else -> id
    }

    companion object {
        const val FRIENDS = "friends"
        const val GROUP_MEMBERS = "groupMembers"
    }
}

/** The name a row shows: the user's own carries `contactPickerSelfSuffix`. */
internal fun contactPickerDisplayName(entry: FlareContactPickerEntry, strings: FlareStrings): String =
    if (entry.isSelf) entry.name + strings.contactPickerSelfSuffix else entry.name

/** The entries matching [query] (case-insensitive, in the name or the subtitle); all of them for a blank query. */
internal fun filterContactPickerEntries(entries: List<FlareContactPickerEntry>, query: String): List<FlareContactPickerEntry> {
    val needle = query.trim().lowercase()
    if (needle.isEmpty()) return entries
    return entries.filter { it.name.lowercase().contains(needle) || it.subtitle?.lowercase()?.contains(needle) == true }
}

/** The picked entries in the order they were picked, each once, found in whichever group holds them. */
internal fun contactPickerPicked(ids: List<String>, groups: List<FlareContactPickerGroup>): List<FlareContactPickerEntry> {
    val byId = LinkedHashMap<String, FlareContactPickerEntry>()
    for (group in groups) for (entry in group.entries) byId.putIfAbsent(entry.userId, entry)
    return ids.mapNotNull { byId[it] }
}

/** [ids] with [userId] added at the end, or taken out. */
internal fun contactPickerToggled(ids: List<String>, userId: String, maxSelected: Int? = null): List<String> = when {
    userId in ids -> ids - userId
    maxSelected != null && ids.size >= maxSelected -> ids
    else -> ids + userId
}

internal fun contactPickerSelection(
    ids: List<String>, groups: List<FlareContactPickerGroup>, capacity: Int?, remote: Boolean,
): List<String> {
    val current = if (remote || ids.isEmpty()) ids else contactPickerPicked(ids, groups).map { it.userId }
    return if (capacity == null) current else current.take(capacity.coerceAtLeast(0))
}

internal fun contactPickerConfirm(label: String, size: Int, limit: Int?): String = when {
    size == 0 -> label
    limit == null -> "$label ($size)"
    else -> "$label ($size/$limit)"
}

/** Whether [userId]'s row spins: the host is [sending] and a single-mode tap answered with it ([pending]). */
internal fun contactPickerRowPending(userId: String, pending: String?, sending: Boolean, multiple: Boolean): Boolean =
    sending && !multiple && pending == userId

/** The list's tallest, so it stays bounded in a host that does not bound it. */
private val CONTACT_PICKER_LIST_MAX_HEIGHT = 420.dp

/**
 * Contact picker — choose the person a contact card shares. Spec: Contacts/ContactPicker (`ContactPicker`).
 *
 * A title with a cancel key, tabs for the groups when there is more than one (friends, group members), a search field
 * ([searchable]) over the open tab's names and subtitles, and a lazy list; a tab with no one, or a search that matches
 * no one, shows `contactPickerEmpty`. The user's own row reads "name（我）".
 *
 * One person ([multiple] off): a tap on a row calls [onSelect] with that entry. Several: rows are checkboxes and the
 * confirm key calls [onSelect] with the entries in the order they were picked.
 *
 * It draws its own header (Cancel, the title) and declares it ([FlareSheetOwnHeader]): put it in
 * `BottomSheet(fill = true)` and the sheet keeps its title as the accessible name only, while the list fills the
 * sheet's height.
 *
 * While the host sends the card ([sending], the same meaning as [LocationPicker]'s), the tapped row — in [multiple] mode
 * the confirm key — spins and the rows take no clicks; once it is cleared, single mode forgets that row and multiple mode
 * keeps its choice for a retry.
 */
@Composable
fun ContactPicker(
    groups: List<FlareContactPickerGroup>,
    searchable: Boolean = true,
    multiple: Boolean = false,
    title: String? = null,
    onSelect: ((List<FlareContactPickerEntry>) -> Unit)? = null,
    onCancel: (() -> Unit)? = null,
    /** The host is sending the card for the chosen person: the tapped row (multiple mode: the confirm key) spins. */
    sending: Boolean = false,
    /** A remote source owns matching when supplied; the picker never filters a partial page again. */
    onSearch: ((String) -> Unit)? = null,
    loading: Boolean = false,
    error: String? = null,
    onRetry: (() -> Unit)? = null,
    maxSelected: Int? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    var activeGroup by remember { mutableStateOf(groups.firstOrNull()?.id.orEmpty()) }
    var query by remember { mutableStateOf("") }
    var selection by remember { mutableStateOf(emptyList<String>()) }
    val snapshots = remember { mutableMapOf<String, FlareContactPickerEntry>() }
    val picked = remember(selection, groups, maxSelected, onSearch != null) {
        contactPickerSelection(selection, groups, maxSelected, onSearch != null)
    }
    LaunchedEffect(picked) {
        if (selection != picked) selection = picked
        snapshots.keys.retainAll(picked.toSet())
    }
    val list = rememberLazyListState()
    // The row a single-mode tap answered with: it spins while the host sends, and is forgotten once the send settles.
    var pending by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(sending) { if (!sending) pending = null }
    val open = groups.firstOrNull { it.id == activeGroup } ?: groups.firstOrNull()
    val entries = if (onSearch != null) open?.entries.orEmpty() else filterContactPickerEntries(open?.entries.orEmpty(), if (searchable) query else "")
    LaunchedEffect(open?.id, query) { list.scrollToItem(0) }
    val currentGroups by rememberUpdatedState(groups)
    val blocked by rememberUpdatedState(sending || loading || !error.isNullOrBlank())
    val select by rememberUpdatedState(onSelect)
    fun choose(entry: FlareContactPickerEntry) {
        if (blocked) return
        val current = currentGroups.flatMap { it.entries }.firstOrNull { it.userId == entry.userId } ?: return
        pending = current.userId
        select?.invoke(listOf(current))
    }
    val fills = flareSheetFills()
    FlareSheetOwnHeader()

    Column(Modifier.fillMaxWidth()) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = FlareSizes.controlHeightLg).padding(horizontal = FlareSizes.spacingMd),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
                Button(label = strings.cancel, variant = FlareButtonVariant.Text, maintainTouchTarget = true,
                    size = FlareControlSize.Sm, onClick = onCancel) {
                    Text(strings.cancel, color = colors.textSecondary, fontSize = FlareSizes.fontSizeXl)
                }
            }
            Text(
                title ?: strings.contactPickerTitle, color = colors.textPrimary, fontSize = FlareSizes.fontSize2xl,
                fontWeight = FontWeight.SemiBold, modifier = Modifier.semantics { heading() },
            )
            Box(Modifier.weight(1f), contentAlignment = Alignment.CenterEnd) {
                if (multiple) Button(
                    label = contactPickerConfirm(strings.confirm, picked.size, maxSelected),
                    size = FlareControlSize.Sm, disabled = picked.isEmpty() || loading || !error.isNullOrBlank(),
                    loading = sending, maintainTouchTarget = true,
                    onClick = {
                        if (!blocked) {
                            val current = contactPickerPicked(picked, currentGroups).associateBy { it.userId }
                            val rows = picked.mapNotNull { current[it] ?: snapshots[it]?.takeIf { onSearch != null } }
                            if (rows.isNotEmpty()) select?.invoke(rows)
                        }
                    },
                )
            }
        }
        if (searchable) {
            Box(Modifier.padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingXs)) {
                SearchBar(value = query, onValueChange = { query = it; onSearch?.invoke(it) }, placeholder = strings.contactPickerSearch)
            }
        }
        if (groups.size > 1) {
            Box(Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd)) {
                FilterTabs(
                    options = groups.map { FlareFilterTabOption(it.id, it.resolvedLabel(strings)) },
                    selected = open?.id.orEmpty(), quiet = true, onSelect = { activeGroup = it },
                )
            }
        }
        // In a filled sheet the list takes the height left; elsewhere it stays bounded.
        val listModifier = if (fills) Modifier.weight(1f) else Modifier.weight(1f, fill = false).heightIn(max = CONTACT_PICKER_LIST_MAX_HEIGHT)
        if (loading) {
            Box(listModifier.fillMaxWidth()) { EmptyState(title = strings.loading, loading = true) }
        } else if (!error.isNullOrBlank()) {
            Box(listModifier.fillMaxWidth()) { EmptyState(title = error, tone = FlareEmptyStateTone.Error,
                actionText = if (onRetry != null) strings.retry else null, onAction = onRetry) }
        } else if (entries.isEmpty()) {
            Box(listModifier.fillMaxWidth()) { EmptyState(title = strings.contactPickerEmpty, icon = if (query.isBlank()) "people" else "search") }
        } else {
            LazyColumn(listModifier, state = list) {
                items(entries, key = { it.userId }) { entry ->
                    val chosen = entry.userId in picked
                    val limited = multiple && maxSelected != null && picked.size >= maxSelected && !chosen
                    ContactPickerRow(
                        entry = entry, multiple = multiple, chosen = chosen,
                        pending = contactPickerRowPending(entry.userId, pending, sending, multiple),
                        enabled = !blocked && !limited,
                    ) {
                        if (!multiple) choose(entry)
                        else if (!blocked) {
                            selection = contactPickerToggled(selection, entry.userId, maxSelected)
                            if (onSearch != null && entry.userId in selection) snapshots[entry.userId] = entry
                        }
                    }
                }
            }
        }
    }
}

/** The entire 60 dp row handles selection. The optional subtitle sits below the name. */
@Composable
private fun ContactPickerRow(
    entry: FlareContactPickerEntry, multiple: Boolean, chosen: Boolean, pending: Boolean,
    enabled: Boolean, onTap: () -> Unit,
) {
    val colors = flareColors()
    val click = if (multiple) {
        Modifier.toggleable(chosen, enabled = enabled, role = Role.Checkbox) { onTap() }
    } else Modifier.clickable(enabled = enabled, role = Role.Button, onClick = onTap)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 60.dp)
            .background(if (chosen || pending) colors.bgSelected else Color.Transparent)
            .then(click).semantics { if (pending) selected = true }.padding(horizontal = FlareSizes.spacingLg),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
    ) {
        if (multiple) FlareCheckboxMark(chosen)
        Avatar(userId = entry.userId, displayName = entry.name, size = FlareSizes.controlHeightMd, avatarUrl = entry.avatarUrl, localPath = entry.avatarLocalPath)
        Column(Modifier.weight(1f)) {
            val label = contactPickerDisplayName(entry, flareStrings())
            val styled = buildAnnotatedString {
                append(entry.name)
                withStyle(SpanStyle(color = colors.textTertiary)) { append(label.removePrefix(entry.name)) }
            }
            Text(styled, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl, maxLines = 1, overflow = TextOverflow.Ellipsis)
            entry.subtitle?.trim()?.takeIf { it.isNotBlank() }?.let {
                Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        if (pending) BusySpinner(FlareSizes.iconSizeSm, colors.primaryText, flareStrings().loading)
    }
}
