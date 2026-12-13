package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class ConversationFilterVectorsTest {
    @Test fun sharedFiltersRetainOnlyExistingRowsInPlace() {
        val table = SpecTables.table("conversation-filter-vectors.json")
        val rows = table.items("rows").map { item ->
            val id = item.str("id")!!
            ConversationRowData(
                id = id, title = id, unreadCount = item.int("unreadCount")!!,
                muted = item.bool("muted")!!, mentioned = item.bool("mentioned")!!,
            )
        }
        val cases = table.items("cases")
        assertTrue(cases.size >= 8)
        for (case in cases) {
            val filter = ConversationFilter.fromId(case.str("filter"))
            assertEquals(case.str("filter"), filter.id, case.str("id"))
            val visible = filterConversations(rows, filter, case.str("retainedId"))
            assertEquals(case["expected"] as List<*>, visible.map { it.id }, case.str("id"))
        }
    }
}
