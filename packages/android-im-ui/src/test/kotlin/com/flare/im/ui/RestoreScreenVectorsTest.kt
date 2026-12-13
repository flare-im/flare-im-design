package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class RestoreScreenVectorsTest {
    private fun enumName(raw: String) = raw.replaceFirstChar { it.uppercase() }
    private fun rawName(value: Enum<*>?) = value?.name?.replaceFirstChar { it.lowercase() }

    @Test fun restoreScreen() {
        val table = SpecTables.table("restore-screen-vectors.json")
        assertEquals(FLARE_RESTORE_SLOW_AFTER_MS, table.long("slowAfterMs"))
        assertTrue(table.items("cases").isNotEmpty())
        for (case in table.items("cases")) {
            val screen = flareResolveRestoreScreen(FlareRestoreState.valueOf(enumName(case.str("state")!!)), case.long("elapsedMs")!!)
            val expected = case.obj("expected")!!
            assertEquals(listOf(expected.str("screen"), expected.str("status"), expected.str("action")),
                listOf(rawName(screen.kind), rawName(screen.status), rawName(screen.action)), case.str("id"))
        }
    }

    @Test fun restoreCopyMatchesBothLanguages() {
        val copy = SpecTables.table("restore-screen-vectors.json").obj("copy")!!
        for (language in listOf("zh", "en")) {
            val app = FlareAppStrings.forEnglish(language == "en")
            val kit = if (language == "en") flareStringsEnglish() else FlareStrings()
            assertEquals(copy.obj(language), mapOf(
                "restoreInProgress" to app.restoreInProgress,
                "restoreSlow" to app.restoreSlow,
                "restoreFailedTitle" to app.restoreFailedTitle,
                "sessionExpiredTitle" to app.restoreExpiredTitle,
                "retry" to kit.retry,
                "signIn" to app.restoreSignInAgain,
            ), language)
        }
    }
}
