package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertTrue

/**
 * `spec/connection-notice-vectors.json`, the table the four kits run: statuses over time in, what the connection
 * notice shows at each moment out ([FlareConnectionNoticeTracker]), and the banner's words in both languages.
 */
class ConnectionNoticeTest {
    private val table = SpecTables.table("connection-notice-vectors.json")

    private inline fun <reified E : Enum<E>> named(name: String): E =
        enumValues<E>().first { it.name.equals(name, ignoreCase = true) }

    private fun status(raw: Map<*, *>) = FlareConnectionStatus(
        phase = named(raw.str("phase")!!),
        quality = raw.str("quality")?.let { named<FlareConnectionQuality>(it) },
        progress = (raw["progress"] as? Number)?.toDouble(),
        nextRetryAt = raw.long("nextRetryAt"),
        attempt = raw.int("attempt"),
        reason = raw.str("reason"),
        developmentMode = raw.bool("developmentMode") ?: false,
    )

    @Test fun theThresholdsAreTheSharedOnes() {
        val thresholds = table.obj("thresholds")!!
        assertEquals(setOf("labelDelayMs", "labelMinShownMs", "offlineStripDelayMs", "unstableStripAttempt"), thresholds.keys)
        assertEquals(thresholds.long("labelDelayMs"), FlareConnectionNoticeTracker.LABEL_DELAY_MS)
        assertEquals(thresholds.long("labelMinShownMs"), FlareConnectionNoticeTracker.LABEL_MIN_SHOWN_MS)
        assertEquals(thresholds.long("offlineStripDelayMs"), FlareConnectionNoticeTracker.OFFLINE_STRIP_DELAY_MS)
        assertEquals(thresholds.int("unstableStripAttempt"), FlareConnectionNoticeTracker.UNSTABLE_STRIP_ATTEMPT)
        assertTrue(table.items("cases").size >= 18, "the shared table lost cases")
    }

    /** The reason is the SDK's text: only the four actionRequired reasons are read, by their wire value. */
    @Test fun theReasonIsTheSdksTextAndOnlyTheActionReasonsAreRead() {
        assertEquals(FlareConnectionActionReason.UpgradeRequired, FlareConnectionStatus(FlareConnectionPhase.ActionRequired, reason = "upgradeRequired").actionReason)
        assertEquals("appUnavailable", FlareConnectionActionReason.AppUnavailable.wire)
        for (reason in FlareConnectionActionReason.entries) assertEquals(reason, FlareConnectionActionReason.parse(reason.wire))
        assertEquals(null, FlareConnectionStatus(FlareConnectionPhase.Switching, reason = "drain").actionReason)
        assertEquals(null, FlareConnectionStatus(FlareConnectionPhase.ActionRequired, reason = "accountSuspended").actionReason)
        assertEquals(null, FlareConnectionActionReason.parse("Kicked"))
        assertEquals(null, FlareConnectionActionReason.parse(null))
    }

    @Test fun everyMomentShowsWhatTheSharedTableSays() {
        for (case in table.items("cases")) {
            val name = case.str("name")!!
            val tracker = FlareConnectionNoticeTracker()
            case.items("steps").forEachIndexed { index, step ->
                val at = step.long("at")!!
                step.obj("status")?.let { tracker.observe(status(it), at) }
                val model = tracker.present(at)
                val expect = step.obj("expect")!!
                val label = "$name — step $index at $at"
                assertEquals(expect.str("label"), model.label?.name?.replaceFirstChar { it.lowercase() }, "$label label")
                assertEquals(expect.bool("visible") ?: false, model.visible, label)
                assertEquals(expect.str("text"), model.text?.name?.replaceFirstChar { it.lowercase() }, "$label text")
                assertEquals(expect.str("tone"), model.tone?.name?.lowercase(), "$label tone")
                assertFalse("progress" in expect, "$label progress belongs only to the SDK input")
                assertEquals(expect.str("action"), model.action?.name?.replaceFirstChar { it.lowercase() }, "$label action")
                assertEquals(expect.bool("badge") ?: false, model.badge, "$label badge")
                assertEquals(expect.long("next"), tracker.nextChangeAt(at), "$label next")
            }
        }
    }

    @Test fun theStripAndTheLabelSayTheKitsWords() {
        val zh = FlareStrings()
        val en = flareStringsEnglish()
        val offline = FlareConnectionNoticeModel(visible = true, text = FlareConnectionNoticeText.WaitingForNetwork)
        assertEquals("网络不可用，可查看本机消息，新消息会在联网后发出", offline.message(zh))
        assertEquals("No network. Messages here stay readable; new ones send once you're online.", offline.message(en))
        assertEquals("等待网络…", FlareConnectionNoticeModel(label = FlareConnectionLabelText.WaitingForNetwork).labelText(zh))
        assertEquals("收取中…", FlareConnectionNoticeModel(label = FlareConnectionLabelText.Syncing).labelText(zh))
        assertEquals(null, FlareConnectionNoticeModel.Hidden.message(zh))
        assertEquals(null, FlareConnectionNoticeModel.Hidden.labelText(zh))
        assertEquals("重试", FlareConnectionNoticeAction.Retry.label(zh))
        assertEquals("Retry", FlareConnectionNoticeAction.Retry.label(en))
        assertEquals("Sign in again", FlareConnectionNoticeAction.SignIn.label(en))
    }

    @Test fun everyLabelMessageAndActionHasChineseAndEnglishCopy() {
        val han = Regex("\\p{IsHan}")
        for (label in FlareConnectionLabelText.entries) {
            val model = FlareConnectionNoticeModel(label = label)
            assertTrue(han.containsMatchIn(model.labelText(FlareStrings())!!), "$label zh")
            assertFalse(han.containsMatchIn(model.labelText(flareStringsEnglish())!!), "$label en")
        }
        for (text in FlareConnectionNoticeText.entries) {
            val model = FlareConnectionNoticeModel(visible = true, text = text)
            assertTrue(han.containsMatchIn(model.message(FlareStrings())!!), "$text zh")
            assertFalse(han.containsMatchIn(model.message(flareStringsEnglish())!!), "$text en")
        }
        for (action in FlareConnectionNoticeAction.entries) {
            assertNotEquals(action.label(FlareStrings()), action.label(flareStringsEnglish()), "$action")
        }
    }
}
