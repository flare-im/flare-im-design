package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class MessageMenuLayoutVectorsTest {
    private fun strs(value: Any?): List<String> = (value as List<*>).map { it as String }

    @Test fun messageMenuLayout() {
        val cases = SpecTables.table("message-menu-layout-vectors.json").items("cases")
        assertTrue(cases.isNotEmpty())
        for (case in cases) {
            val layout = flareLayoutMessageMenu(strs(case["actions"]))
            val expected = case.obj("expected")!!
            assertEquals(
                FlareMessageMenuLayout(strs(expected["quick"]), strs(expected["list"]), strs(expected["danger"])),
                layout,
                case.str("id"),
            )
        }
    }
}
