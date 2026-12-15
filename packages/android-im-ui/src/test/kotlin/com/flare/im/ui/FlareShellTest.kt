package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * The shell contract (FR-095) as far as it is arithmetic: which destinations a shell keeps, when its phone navigation
 * shows, and how a destination counts the pages beyond its root. The composition itself (the saveable state holder,
 * the navigation in place) runs on a device: see the instrumented `ShellContractTest`.
 */
class FlareShellTest {
    @Test fun aShellKeepsEveryDestinationOpenedSoFarAndAddsTheActiveOne() {
        val known = listOf("chats", "contacts", "me")
        assertEquals(listOf("chats"), resolveNavigationVisit(known, "chats", emptyList()).visited)
        assertEquals(listOf("chats", "contacts"), resolveNavigationVisit(known, "contacts", listOf("chats")).visited)
        val revisit = resolveNavigationVisit(known, "chats", listOf("chats", "contacts"))
        assertEquals(listOf("contacts", "chats"), revisit.visited)
    }

    @Test fun aDestinationWhoseNavigationItemIsGoneIsDropped() {
        val history = listOf("chats", "contacts")
        assertEquals(listOf("contacts"), resolveNavigationVisit(listOf("contacts"), "contacts", history).visited)
        assertEquals("contacts", resolveNavigationVisit(listOf("contacts"), "chats", history).active)
        // No items yet (configuration not loaded): every visit is kept.
        assertEquals(listOf("chats", "contacts", "draft"), resolveNavigationVisit(emptyList(), "draft", history).visited)
    }

    @Test fun navigationVisitsFollowTheSharedTable() {
        val cases = SpecTables.table("navigation-visit-vectors.json").items("cases")
        assertTrue(cases.size >= 7)
        fun Map<*, *>.ids(key: String) = (get(key) as List<*>).map { it as String }
        for (case in cases) {
            val expected = case.obj("expected")!!
            val visit = resolveNavigationVisit(case.ids("items"), case.str("active")!!, case.ids("visited"))
            assertEquals(expected.str("active"), visit.active, case.str("id"))
            assertEquals(expected.ids("visited"), visit.visited, case.str("id"))
        }
    }

    @Test fun imNavigationUsesOneRailAtEveryWideBreakpoint() {
        for (width in listOf(FlareSizes.navigationRailMinWidth, FlareSizes.appShellCompactMinWidth, FlareSizes.appShellExpandedMinWidth)) {
            val presentation = imShellNavigation(resolveApplicationResponsiveMode(width))
            assertEquals(FlareApplicationNavigationPresentation.Rail, presentation)
            assertEquals(FlareSizes.navigationRailWidth, navigationWidth(presentation))
        }
        assertEquals(FlareApplicationNavigationPresentation.Bottom, imShellNavigation(FlareApplicationResponsiveMode.Mobile))
    }

    @Test fun navigationStepsAsideOnlyWhenDrillingIntoASinglePane() {
        assertEquals(true, flareShellNavigationVisible(FlareApplicationResponsiveMode.Mobile, 0))
        assertEquals(false, flareShellNavigationVisible(FlareApplicationResponsiveMode.Mobile, 1))
        assertEquals(false, flareShellNavigationVisible(FlareApplicationResponsiveMode.Mobile, 2))
        for (mode in listOf(FlareApplicationResponsiveMode.Tablet, FlareApplicationResponsiveMode.Desktop, FlareApplicationResponsiveMode.WideDesktop)) {
            assertEquals(true, flareShellNavigationVisible(mode, 1), mode.name)
            assertEquals(false, flareShellNavigationVisible(mode, 1, singlePane = true), mode.name)
            assertEquals(true, flareShellNavigationVisible(mode, 0, singlePane = true), mode.name)
        }
    }

    @Test fun aDestinationCountsItsPagesAndNeverGoesBelowItsRoot() {
        val registry = FlareDestinationDepthRegistry()
        registry.enter()
        registry.enter()
        assertEquals(2, registry.depth)
        registry.leave()
        registry.leave()
        registry.leave()
        assertEquals(0, registry.depth)
    }
}
