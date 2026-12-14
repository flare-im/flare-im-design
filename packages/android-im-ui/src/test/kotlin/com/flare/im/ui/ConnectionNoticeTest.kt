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
        assertEquals(setOf("switchingDelayMs", "reconnectingMinShownMs"), thresholds.keys)
        assertEquals(thresholds.long("switchingDelayMs"), FlareConnectionNoticeTracker.SWITCHING_DELAY_MS)
        assertEquals(thresholds.long("reconnectingMinShownMs"), FlareConnectionNoticeTracker.RECONNECTING_MIN_SHOWN_MS)
        assertTrue(table.items("cases").size >= 21, "the shared table lost cases")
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
                assertEquals(expect.bool("visible"), model.visible, label)
                assertEquals(expect.str("text"), model.text?.name?.replaceFirstChar { it.lowercase() }, "$label text")
                assertEquals(expect.str("tone"), model.tone?.name?.lowercase(), "$label tone")
                assertEquals(expect.bool("pulse") ?: false, model.pulse, "$label pulse")
                assertEquals(expect.int("countdown"), model.countdown, "$label countdown")
                assertFalse("progress" in expect, "$label progress belongs only to the SDK input")
                assertEquals(expect.str("action"), model.action?.name?.replaceFirstChar { it.lowercase() }, "$label action")
                assertEquals(expect.bool("badge") ?: false, model.badge, "$label badge")
                assertEquals(expect.long("next"), tracker.nextChangeAt(at), "$label next")
            }
        }
    }

    @Test fun syncingDoesNotSpeakShowABannerOrScheduleAWakeup() {
        val tracker = FlareConnectionNoticeTracker()
        tracker.observe(FlareConnectionStatus(FlareConnectionPhase.Connecting), 0)
        tracker.observe(FlareConnectionStatus(FlareConnectionPhase.Syncing, progress = 0.426), 1)
        for (at in listOf(1L, 10_000L)) {
            val model = tracker.present(at)
            assertEquals(FlareConnectionNoticeModel.Hidden, model)
            assertEquals(null, model.message(FlareStrings()))
            assertEquals("", model.bannerText(flareStringsEnglish()))
            assertEquals(null, tracker.nextChangeAt(at))
        }
    }

    @Test fun theBannerSaysTheMessageThenTheOptionalCountdown() {
        val zh = FlareStrings()
        assertEquals(
            "连接已断开，正在重连… 5 秒后重试",
            FlareConnectionNoticeModel(true, FlareConnectionNoticeText.Reconnecting, countdown = 5).bannerText(zh),
        )
        assertEquals("已在其他设备登录", FlareConnectionNoticeModel(true, FlareConnectionNoticeText.Kicked).bannerText(zh))
        // What a screen reader is told leaves the countdown out.
        assertEquals("连接已断开，正在重连…", FlareConnectionNoticeModel(true, FlareConnectionNoticeText.Reconnecting, countdown = 5).message(zh))
        assertEquals("", FlareConnectionNoticeModel.Hidden.bannerText(zh))
        val offline = FlareConnectionNoticeModel(true, FlareConnectionNoticeText.WaitingForNetwork)
        assertEquals("离线中 · 显示本机消息", offline.bannerText(zh))
        assertEquals("重连", FlareConnectionNoticeAction.Retry.label(zh))
        assertEquals("立即更新", FlareConnectionNoticeAction.Update.label(zh))
        val en = flareStringsEnglish()
        assertEquals("Offline · showing messages on this device", offline.bannerText(en))
        assertEquals("Reconnect", FlareConnectionNoticeAction.Retry.label(en))
        assertEquals(
            "Connection lost. Reconnecting… Retrying in 1s",
            FlareConnectionNoticeModel(true, FlareConnectionNoticeText.Reconnecting, countdown = 1).bannerText(en),
        )
        assertEquals("Sign in again", FlareConnectionNoticeAction.SignIn.label(en))
    }

    @Test fun everyMessageAndActionHasChineseAndEnglishCopy() {
        val han = Regex("\\p{IsHan}")
        for (text in FlareConnectionNoticeText.entries) {
            val model = FlareConnectionNoticeModel(true, text)
            assertTrue(han.containsMatchIn(model.bannerText(FlareStrings())), "$text zh")
            assertFalse(han.containsMatchIn(model.bannerText(flareStringsEnglish())), "$text en")
        }
        for (action in FlareConnectionNoticeAction.entries) {
            assertNotEquals(action.label(FlareStrings()), action.label(flareStringsEnglish()), "$action")
        }
    }
}
