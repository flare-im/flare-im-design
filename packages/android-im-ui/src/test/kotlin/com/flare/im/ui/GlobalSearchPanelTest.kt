package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class GlobalSearchPanelTest {
    private val query = FlareSearchCriteria("word", "all")
    private val result = FlareSearchSnapshot(
        query, FlareSearchState.Success,
        SearchResultKind.entries.reversed().map {
            SearchResultGroup(it, it.name, listOf(SearchResultItem("shared", it, it.name)))
        },
    )

    @Test fun localRowsFollowTheVectorOrderEvenWhenDifferentKindsShareAnId() {
        val options = globalSearchLines(result, listOf("old"), remote = false)
            .filterIsInstance<SearchLine.Option>().map { it.action }
        assertEquals(
            listOf(SearchResultKind.Contact, SearchResultKind.Group, SearchResultKind.Message, SearchResultKind.Service),
            options.filterIsInstance<FlareSearchAction.Open>().map { it.item.kind },
        )
        assertEquals(FlareSearchAction.Lookup, options.last())
    }

    @Test fun clearingReplacesStaleResultsWithRecentOnly() {
        val cleared = result.copy(criteria = query.copy(query = "  "))
        assertEquals(
            listOf(SearchLine.History, SearchLine.Option(FlareSearchAction.Recent("last"))),
            globalSearchLines(cleared, listOf("last"), remote = false),
        )
        assertTrue(globalSearchLines(cleared, emptyList(), remote = false).isEmpty())
    }

    @Test fun noAutomaticLookupOnEmptyResultsErrorsOrLoading() {
        val empty = result.copy(groups = emptyList())
        val lookup = SearchLine.Option(FlareSearchAction.Lookup)
        assertEquals(listOf(SearchLine.LocalEmpty, lookup), globalSearchLines(empty, emptyList(), false))
        assertEquals(listOf(SearchLine.Empty), globalSearchLines(empty, emptyList(), true))
        assertEquals(listOf(lookup), globalSearchLines(empty.copy(state = FlareSearchState.Failure), emptyList(), false))
        assertTrue(globalSearchLines(result.copy(state = FlareSearchState.Loading), emptyList(), false).isEmpty())
        assertNull(searchKeyTarget(Key.Enter, listOf(lookup), -1, composing = false))
    }

    @Test fun arrowsSkipHeadingsAndEnterOpensTheFirstOrSelectedResult() {
        val rows = globalSearchLines(result, emptyList(), remote = false)
        val first = searchKeyTarget(Key.DirectionDown, rows, -1, false)!!
        val second = searchKeyTarget(Key.DirectionDown, rows, first, false)!!
        assertEquals(1, first)
        assertEquals(first, searchKeyTarget(Key.Enter, rows, -1, false))
        assertEquals(3, second)
        assertEquals(second, searchKeyTarget(Key.Enter, rows, second, false))
        assertEquals(first, searchKeyTarget(Key.DirectionUp, rows, second, false))
        assertEquals(rows.lastIndex, searchKeyTarget(Key.DirectionUp, rows, first, false))
        assertEquals(first, searchKeyTarget(Key.DirectionDown, rows, rows.lastIndex, false))
        assertNull(searchKeyTarget(Key.Enter, rows, 0, false))
    }

    @Test fun wideSearchUsesTheSharedWidthAndLeavesMarginsOnSmallerWindows() {
        val requested = FlareSizes.componentGlobalSearchModalWidth
        assertEquals(720.dp, flareModalWidth(requested, 1024.dp))
        assertEquals(720.dp - FlareSizes.spacingXl * 2, flareModalWidth(requested, 720.dp))
    }

    @Test fun composingTextCannotSubmitOrStealTheCandidateKeys() {
        val value = TextFieldValue("  ni ", composition = TextRange(2, 4))
        assertNull(value.flareCommittedSearchQuery())
        assertEquals("ni", value.copy(composition = null).flareCommittedSearchQuery())
        assertEquals("", TextFieldValue(" ").flareCommittedSearchQuery())
        val rows = globalSearchLines(result, emptyList(), false)
        for (key in listOf(Key.DirectionUp, Key.DirectionDown, Key.Enter, Key.NumPadEnter)) {
            assertNull(searchKeyTarget(key, rows, 1, composing = true))
        }
    }
}
