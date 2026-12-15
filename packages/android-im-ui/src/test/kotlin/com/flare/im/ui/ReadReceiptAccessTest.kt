package com.flare.im.ui

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancel
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ReadReceiptAccessTest {
    @Test fun changingAccessDropsReadersAndUnavailableNextPageDropsEveryone() {
        val scope = CoroutineScope(Dispatchers.Unconfined)
        try {
            val calls = mutableListOf<FlareReadReceiptColumn>()
            val list = FlareReadReceiptListState(scope) { column, cursor ->
                calls += column
                when (cursor) {
                    null -> FlareReadReceiptMembers(listOf(Contact("a", "A")), "next", 7)
                    "next" -> FlareReadReceiptMembers(listOf(Contact("b", "B")), "last", 9)
                    else -> null
                }
            }
            list.open("message")
            assertEquals(1, list.pages?.read?.people?.size)
            calls.clear()
            list.open("message", unreadOnly = true)
            assertTrue(requireNotNull(list.pages).read.people.isEmpty())
            list.loadMore(FlareReadReceiptColumn.Read)
            list.loadMore(FlareReadReceiptColumn.Unread)
            assertEquals(9, list.pages?.unread?.count)
            assertEquals(listOf("a", "b"), list.pages?.unread?.people?.map { it.id })
            list.loadMore(FlareReadReceiptColumn.Unread)
            assertEquals(FlareReadReceiptPages(FlareReadReceiptState.Unavailable), list.pages)
            assertEquals(List(3) { FlareReadReceiptColumn.Unread }, calls)
        } finally {
            scope.cancel()
        }
    }

    @Test fun restrictedSheetNeverRendersTheReadTabOrRows() {
        val view = flareReadReceiptPresentation(
            FlareReadReceiptState.Ready, 3, 0, 10, 0, true, false, null, null,
            FlareReadReceiptColumn.Read, unreadOnly = true,
        )
        assertEquals(listOf(FlareReadReceiptColumn.Unread to 0), view.tabs)
        assertEquals(0, view.rows)
        assertEquals(FlareReadReceiptColumn.Unread, view.empty)
    }
}
