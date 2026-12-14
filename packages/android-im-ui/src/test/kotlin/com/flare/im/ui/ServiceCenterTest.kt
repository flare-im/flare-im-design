package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ServiceCenterTest {
    private val menu = FlareMeMenu(
        listOf("Wallet", "Team space", "Work wallet", "Reports", "New").map {
            FlareMeMenuItem("plugin", it, title = it)
        },
    )
    private val categories = mapOf(
        "Wallet" to FlareServiceGroup.Assets,
        "Team space" to FlareServiceGroup.Collaboration,
        "Work wallet" to FlareServiceGroup.Identity,
        "Reports" to FlareServiceGroup.Activity,
        "New" to FlareServiceGroup.Other,
    )

    private fun services(pins: List<String>, hidden: List<String> = emptyList()) = assertNotNull(
        flareMePage(menu, layout = FlareServiceLayout(pins, categories, hidden)).services,
    )

    @Test fun onlyTheSdkProjectionDeterminesWhichItemsAndPinsRemain() {
        val next = categories - "Reports"
        val layout = FlareServiceLayout(
            listOf("Work wallet", "Reports", "Wallet", "Work wallet", "Team space", "Unknown"),
            next, listOf("Team space", "Reports", "Unknown"),
        )
        val page = flareMePage(menu, layout = layout)
        val services = assertNotNull(page.services)
        assertEquals(listOf("Work wallet", "Wallet"), services.items.map { it.key })
        assertEquals(listOf("Wallet", "Work wallet", "New"), page.allServices.map { it.key })
        assertEquals(listOf("New"), services.others.map { it.key })
        assertEquals(listOf("Team space"), services.hidden.map { it.key })
        assertEquals(FlareServiceGroup.Collaboration, services.groupFor(services.hidden.single()))
        assertTrue(services.heading)
        assertTrue(services.all)
        assertNull(flareMePage(menu, layout = layout.copy(groups = emptyMap())).services)
    }

    @Test fun emptyPinsKeepTheDirectoryAndAllHiddenKeepsManagement() {
        val none = services(emptyList())
        assertTrue(none.items.isEmpty())
        assertFalse(none.heading)
        assertTrue(none.all)
        assertEquals(none.catalog, none.others)
        val hidden = services(emptyList(), categories.keys.reversed())
        assertTrue(hidden.catalog.isEmpty())
        assertFalse(hidden.heading)
        assertFalse(hidden.all)
        assertEquals(categories.keys.toList(), hidden.hidden.map { it.key })
        assertFalse(ServiceSections(hidden, "", null).showTiles)
    }

    @Test fun searchIgnoresTheTabAndExcludesHiddenServices() {
        val services = services(listOf("Work wallet"), hidden = listOf("Reports"))
        val search = ServiceSections(services, "  WaLLET ", FlareServiceGroup.Collaboration)
        assertEquals(listOf("Wallet", "Work wallet"), search.rows.map { it.key })
        assertFalse(search.showTiles)
        assertTrue(ServiceSections(services, "reports", null).rows.isEmpty())
        val tab = ServiceSections(services, "", FlareServiceGroup.Collaboration)
        assertEquals(listOf("Team space"), tab.groups.values.flatten().map { it.key })
        assertFalse(tab.showTiles)
        val fallback = ServiceSections(services, "  ", FlareServiceGroup.Activity)
        assertEquals(categories.values.filterNot { it == FlareServiceGroup.Activity }, fallback.categories.toList())
        assertNull(fallback.selected)
        assertTrue(fallback.showTiles)
    }

    @Test fun theVisibleArrowsFollowThePinnedPositionAndTraversalOrder() {
        val up = FlareServiceAction.MoveUp
        val down = FlareServiceAction.MoveDown
        assertTrue(serviceMoves(null, 4).isEmpty())
        assertTrue(serviceMoves(0, 1).isEmpty())
        assertEquals(listOf(down), serviceMoves(0, 4))
        assertEquals(listOf(up, down), serviceMoves(1, 4))
        assertEquals(listOf(up), serviceMoves(3, 4))
    }
}
