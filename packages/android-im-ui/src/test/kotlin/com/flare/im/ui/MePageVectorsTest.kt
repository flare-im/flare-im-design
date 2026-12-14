package com.flare.im.ui

import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class MePageVectorsTest {
    private val table = SpecTables.table("me-page-vectors.json")

    private fun row(item: Map<*, *>) = SettingsItem(
        key = item.str("key")!!, label = item.str("label")!!, icon = item.str("icon"),
        kind = FlareSettingKind.Navigation, detail = item.str("detail"), tag = item.str("tag"),
    )

    @Test fun everyCaseGivesThePageTheVectorSays() {
        val cases = table.items("cases")
        assertTrue(cases.size >= 8)
        for (case in cases) {
            val id = case.str("id")
            val labels = case.obj("labels").orEmpty().map { (key, value) ->
                FlareMeMenuBuiltin.entries.first { it.id == key } to value as String
            }.toMap()
            val summaries = case.obj("summaries").orEmpty().map { (key, value) -> key as String to value as String }.toMap()
            val menu = FlareMeMenu.parse(case.obj("menu")!!)
            val page = flareMePage(menu, labels, summaries, case.str("locale")!!)
            val expected = case.obj("expect")!!
            val services = expected.obj("services")
            assertEquals(services?.bool("heading"), page.services?.heading, id)
            assertEquals(services?.bool("all"), page.services?.all, id)
            assertEquals(services?.items("items")?.map(::row), page.services?.items, id)
            assertEquals(expected.items("records").map(::row), page.records, id)
            assertEquals(expected.obj("settings")?.let(::row), page.settings, id)
        }
    }

    @Test fun headingsAndBuiltinsUseTheSharedCopy() {
        for ((language, raw) in table.obj("copy")!!) {
            val expected = raw as Map<*, *>
            val app = FlareAppStrings.forEnglish(language == "en")
            val strings = if (language == "en") flareStringsEnglish() else FlareStrings()
            assertEquals(expected.str("servicesHeading"), app.meServicesHeading)
            assertEquals(expected.str("allServices"), app.meAllServices)
            assertEquals(expected.str("moments"), app.meMyMoments)
            assertEquals(expected.str("reports"), strings.meMenuReports)
            assertEquals(expected.str("invite"), strings.meMenuInvite)
            assertEquals(expected.str("settings"), strings.meMenuSettings)
            assertEquals(expected.str("pluginFallback"), strings.meMenuPluginFallback)
            assertEquals(expected.str("upgrade"), strings.pluginUpgradeBadge)
        }
    }

    @Test fun theDirectoryKeepsServicesPastThePreviewAndTheirUpgradePositions() {
        val case = table.items("cases").single { it.str("id") == "five-services-first-three" }
        val menu = FlareMeMenu.parse(case.obj("menu")!!)
        val plugins = menu.items.filter { it.kind == "plugin" }
        val upgrade = plugins[3]
        val page = flareMePage(menu.copy(items = menu.items.map {
            if (it == upgrade) it.copy(upgrade = FlareMeMenuUpgrade()) else it
        }), locale = "en-US")
        assertEquals(plugins.map { it.id }, page.allServices.map { it.key })
        assertEquals(page.allServices.take(3), page.services?.items)
        assertEquals(plugins.map { it.title }, page.allServices.map { it.label })
        assertEquals(listOf(null, null, null, "Update needed", null), page.allServices.map { it.tag })
    }

    @Test fun onlyPersonalRecordsReadSummaries() {
        val reads = mutableListOf<String>()
        val summaries = object : Map<String, String> by emptyMap<String, String>() {
            override fun get(key: String): String {
                reads += key
                return if (key == "invite") "   " else "  status "
            }
        }
        val case = table.items("cases").single { it.str("id") == "one-service-direct-no-summary" }
        val page = flareMePage(FlareMeMenu.parse(case.obj("menu")!!), summaries = summaries)
        assertEquals(listOf("moments", "reports", "invite"), reads)
        assertEquals(listOf("status", "status", null), page.records.map { it.detail })
        assertNull(page.settings?.detail)
        assertNull(page.allServices.single().detail)
    }

    @Test fun overridesAndFallbacksRespectSdkOrderAndSkipDuplicates() {
        val menu = FlareMeMenu(listOf(
            FlareMeMenuItem("builtin", "settings"),
            FlareMeMenuItem("builtin", "favorites"),
            FlareMeMenuItem("shortcut", "moments"),
            FlareMeMenuItem("builtin", "reports", order = 20),
            FlareMeMenuItem("plugin", "plugin:x", title = "   "),
            FlareMeMenuItem("builtin", "moments", order = 10),
            FlareMeMenuItem("builtin", "reports", icon = "tag"),
            FlareMeMenuItem("plugin", "plugin:x", title = "ignored"),
            FlareMeMenuItem("plugin", "plugin:y", title = "  Y "),
        ))
        val labels = mapOf(FlareMeMenuBuiltin.Reports to "  Cases  ", FlareMeMenuBuiltin.Moments to "  ")
        val page = flareMePage(menu, labels, locale = "en")
        assertEquals(listOf("reports", "moments"), page.records.map { it.key })
        assertEquals(listOf("Cases", "My moments"), page.records.map { it.label })
        assertEquals("Settings", page.settings?.label)
        assertEquals(listOf("Plugin", "Y"), page.allServices.map { it.label })
        assertTrue(page.allServices.all { it.icon == FLARE_ICON_FALLBACK })
    }

    @Test fun wideShellOmitsTheRepeatedAvatar() {
        assertTrue(meIdentityShowsAvatar(null))
        assertTrue(meIdentityShowsAvatar(FlareApplicationResponsiveMode.Mobile))
        assertFalse(meIdentityShowsAvatar(FlareApplicationResponsiveMode.Tablet))
        assertFalse(meIdentityShowsAvatar(FlareApplicationResponsiveMode.Desktop))
        assertFalse(meIdentityShowsAvatar(FlareApplicationResponsiveMode.WideDesktop))
        assertEquals(64.dp, FlareSizes.componentMeIdentityAvatarSize)
    }

    @Test fun accountLabelUsesOnlyThePublicHandle() {
        val user = UserProfile("internal", "A")
        for (kit in listOf(FlareStrings(), flareStringsEnglish())) {
            assertNull(kit.profileAccountLabel(user.flareId))
            assertNull(kit.profileAccountLabel(" "))
            assertEquals("Flare ID · public", kit.profileAccountLabel(" public "))
        }
    }

    @Test fun largeServiceLabelsSwitchToFullWidthRows() {
        val label = FlareSizes.fontSizeLg.value.dp
        assertFalse(stackMeServices(label))
        assertTrue(stackMeServices(FlareSizes.iconSizeLg))
        assertTrue(stackMeServices(label * 2))
    }

    @Test fun theMenuReadsTheSdkJson() {
        val parsed = FlareMeMenu.parse(
            """{"items":[{"kind":"builtin","id":"moments","icon":"moments","order":10,"target":{"route":"moments"}},""" +
                """{"kind":"plugin","id":"plugin:w","contributionId":"w","title":"钱包","icon":"wallet","order":100,"target":{"pluginId":"p","page":"wallet"}}],"complete":true}""",
        )
        assertEquals(
            FlareMeMenu(listOf(FlareMeMenuItem("builtin", "moments", "moments", null, 10), FlareMeMenuItem("plugin", "plugin:w", "wallet", "钱包", 100)), complete = true),
            parsed,
        )
        assertEquals(FlareMeMenu(emptyList(), complete = false), FlareMeMenu.parse("not json"))
    }

    @Test fun theMenuReadsTheUpgradePlaceholderAndTheRowDrawsItsTag() {
        val parsed = FlareMeMenu.parse(
            """{"items":[{"kind":"plugin","id":"plugin:w","title":"钱包","upgrade":{"minBuild":41020}},""" +
                """{"kind":"plugin","id":"plugin:r","title":"红包","upgrade":null},{"kind":"plugin","id":"plugin:t","title":"任务","upgrade":{}}],"complete":true}""",
        )
        assertEquals(FlareMeMenuUpgrade(41020), parsed.items[0].upgrade)
        assertEquals(null, parsed.items[1].upgrade)
        assertEquals(FlareMeMenuUpgrade(null), parsed.items[2].upgrade)
        assertEquals("需更新", settingsRowTag(SettingsItem("n", "n", tag = " 需更新 ")))
        assertEquals(null, settingsRowTag(SettingsItem("t", "t", kind = FlareSettingKind.Toggle, tag = "需更新")))
        assertEquals(null, settingsRowTag(SettingsItem("b", "b", tag = "  ")))
    }

    @Test fun unknownIconNamesFallBackToThePluginGlyph() {
        assertEquals("wallet", flareIconNameOrFallback("wallet"))
        assertEquals("settings", flareIconNameOrFallback(" settings "))
        assertEquals("red-packet", flareIconNameOrFallback("red-packet"))
        assertEquals("plugin", flareIconNameOrFallback("coins-stack"))
        assertEquals("plugin", flareIconNameOrFallback("Wallet"))
        assertNull(flareIconNameOrFallback(""))
    }
}
