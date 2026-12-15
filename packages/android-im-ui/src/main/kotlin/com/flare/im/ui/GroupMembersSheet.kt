package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.TextFieldValue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch

/** Cursor and visible rows are supplied by the host, including the first roster page. */
data class FlareGroupMemberPage(val members: List<Contact>, val nextCursor: String)

internal class GroupMemberWindow(initial: List<Contact>, cursor: String) {
    var rows by mutableStateOf(initial)
        private set
    var next by mutableStateOf(cursor)
        private set
    var loading by mutableStateOf(false)
        private set
    var failed by mutableStateOf(false)
        private set

    suspend fun load(read: suspend (String) -> FlareGroupMemberPage) {
        if (loading) return
        loading = true
        failed = false
        try {
            val page = read(next)
            currentCoroutineContext().ensureActive()
            rows = (rows + page.members).associateBy { it.id }.values.toList()
            next = page.nextCursor.takeUnless { it == next }.orEmpty()
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            failed = true
        } finally {
            loading = false
        }
    }
}

@Composable
internal fun GroupMembersSheet(
    model: FlareGroupDetailModel, onClose: () -> Unit, onSelect: (Contact) -> Unit,
    load: (suspend (String, String) -> FlareGroupMemberPage)?,
) {
    val strings = flareStrings()
    var input by remember { mutableStateOf(TextFieldValue()) }
    var keyword by remember { mutableStateOf("") }
    val roster = remember(model.groupId, model.members, model.membersCursor) {
        GroupMemberWindow(model.members, model.membersCursor)
    }
    val searching = keyword.isNotEmpty() && load != null
    val page = if (searching) remember(roster, keyword) { GroupMemberWindow(emptyList(), "") } else roster
    val scope = rememberCoroutineScope()
    suspend fun fetch() {
        if (load != null) page.load { load(keyword, it) }
    }
    LaunchedEffect(page) {
        if (searching) {
            delay(250)
            fetch()
        }
    }
    BottomSheet(onClose = onClose, title = strings.groupDetailMembersTitle(model.memberCount), fill = true) {
        Box(Modifier.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm)) {
            SearchBar(value = input, onValueChange = { value ->
                input = value
                value.flareCommittedSearchQuery()?.let { keyword = it }
            }, placeholder = strings.groupDetailSearchMembers, loading = page.loading)
        }
        Box(Modifier.weight(1f).fillMaxWidth()) {
            ContactList(
                items = if (load == null) groupMembersMatching(page.rows, keyword) else page.rows,
                indexed = false, loading = page.loading, onSelect = onSelect,
                empty = { if (!page.failed) EmptyState(title = strings.groupDetailNoMatchingMembers) },
            )
        }
        if (page.failed) StatusBanner(
            text = strings.groupDetailMemberLoadFailed, tone = FlareStatusTone.Warning,
            actionText = strings.retry, onAction = { scope.launch { fetch() } },
        ) else if (page.next.isNotEmpty() && load != null) Button(
            label = strings.loadMore, loading = page.loading, disabled = page.loading,
            onClick = { scope.launch { fetch() } },
        )
    }
}
