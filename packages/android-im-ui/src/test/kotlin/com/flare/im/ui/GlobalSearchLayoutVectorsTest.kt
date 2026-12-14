package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class GlobalSearchLayoutVectorsTest {
    private fun strings(value: Any?): List<String> = (value as List<*>).map { it as String }
    private fun kind(raw: String) = FlareSearchSectionKind.valueOf(raw.replaceFirstChar { it.uppercase() })

    @Test fun globalSearchLayout() {
        val cases = SpecTables.table("global-search-layout-vectors.json").items("cases")
        assertTrue(cases.size >= 5)
        for (case in cases) {
            val results = case.obj("results")!!.entries.associate { (key, ids) ->
                kind(key as String) to strings(ids)
            }
            val layout = flareLayoutGlobalSearch(case.str("query")!!, results, strings(case["recentConversations"]))
            val expected = case.obj("expected")!!
            val sections = expected.items("sections").map {
                FlareSearchSection(kind(it.str("kind")!!), strings(it["ids"]))
            }
            assertEquals(
                FlareGlobalSearchLayout(
                    sections, expected.bool("quickAccess")!!, expected.bool("lookup")!!, expected.bool("localEmpty")!!,
                ),
                layout, case.str("id"),
            )
        }
    }
}
