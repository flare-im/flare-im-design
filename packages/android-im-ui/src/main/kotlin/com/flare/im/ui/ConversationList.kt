package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.unit.dp

/** The lazy column is a focus group. Register the result inside it, on the first visible row. */
internal val LocalConversationResultFocus = compositionLocalOf<FocusRequester?> { null }

/**
 * The inbox — a lazily rendered list of [ConversationRow]s. Spec:
 * Conversation/ConversationList (`ConversationList`). `LazyColumn` is virtualised
 * (O(visible)).
 *
 * Rows render in host order (the core already sorts pinned conversations first); a pinned row keeps
 * its pin mark but is never moved by the list.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun ConversationList(
    items: List<ConversationRowData>,
    activeId: String? = null,
    loading: Boolean = false,
    emptyText: String? = null,
    /** Null takes the kit's copy (`conversationRowDraft` / `conversationRowMention`), like [ConversationRow]. */
    draftLabel: String? = null,
    mentionLabel: String? = null,
    emptyDescription: String? = null,
    /** Hoist the anchor for navigation, including a return to the top of an already visible root. */
    listState: LazyListState = rememberLazyListState(),
    onSelect: ((ConversationRowData) -> Unit)? = null,
    onLongPress: ((ConversationRowData) -> Unit)? = null,
) {
    val strings = flareStrings()
    val emptyText = emptyText ?: strings.noConversations
    if (items.isEmpty()) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            if (loading) {
                BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
            } else {
                EmptyState(title = emptyText, description = emptyDescription)
            }
        }
    } else {
        val result = LocalConversationResultFocus.current
        val first = remember(result, listState) { listState.firstVisibleItemIndex.coerceAtMost(items.lastIndex) }
        LazyColumn(Modifier.fillMaxSize(), state = listState) {
            itemsIndexed(items, key = { _, item -> item.id }) { index, item ->
                val target = if (index == first && result != null && onSelect != null)
                    Modifier.focusRequester(result).focusProperties { canFocus = true } else Modifier
                Box(target) {
                    ConversationRow(
                        draftLabel = draftLabel,
                        mentionLabel = mentionLabel,
                        item = item,
                        active = item.id == activeId,
                        onSelect = onSelect?.let { cb -> { cb(item) } },
                        onLongPress = onLongPress?.let { cb -> { cb(item) } },
                    )
                }
            }
        }
    }
}

/**
 * Host-rows variant of [ConversationList] — for screens that build each row
 * themselves (to keep per-row long-press menus, swipe actions, or a store
 * subscription) while still getting the kit's standardised empty / loading
 * treatment and lazy list wrapper. Bring your own [items] + [key] and a
 * [rowContent] composable; supply [empty] for the no-items state.
 *
 * Complements [ConversationList] (the self-contained variant): reach for this
 * when the host owns the row visuals/affordances and only wants the kit to
 * standardise the container.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun <T> ConversationListContainer(
    items: List<T>,
    key: (T) -> Any,
    modifier: Modifier = Modifier,
    loading: Boolean = false,
    contentPadding: PaddingValues = PaddingValues(0.dp),
    emptyText: String? = null,
    emptyDescription: String? = null,
    empty: (@Composable () -> Unit)? = null,
    rowContent: @Composable (T) -> Unit,
) {
    val strings = flareStrings()
    val emptyText = emptyText ?: strings.noConversations
    if (items.isEmpty()) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            when {
                loading -> BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
                empty != null -> empty()
                else -> EmptyState(title = emptyText, description = emptyDescription)
            }
        }
    } else {
        LazyColumn(
            modifier = modifier.fillMaxSize(),
            contentPadding = contentPadding,
        ) {
            items(items, key = key) { item -> rowContent(item) }
        }
    }
}
