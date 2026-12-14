package com.flare.im.ui

import android.view.KeyEvent
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ComposerParityTest {
    @Test fun offlineExplainsSendsAndPreservesReadOnlyReasons() {
        val zh = FlareStrings()
        val en = flareStringsEnglish()
        assertNull(composerSendDisabledReason(false, null, false, zh))
        assertEquals("网络已断开，恢复连接后可发送", composerSendDisabledReason(false, null, true, zh))
        assertEquals("Offline. Reconnect to send.", composerSendDisabledReason(true, " ", true, en))
        assertEquals("离线时录音会保留，恢复连接后可发送", zh.inlineVoiceComposerOffline)
        assertEquals("Your recording stays here. Reconnect to send.", en.inlineVoiceComposerOffline)
        assertEquals("Read only", composerSendDisabledReason(true, "Read only", true, en))
        assertEquals("Read only", composerSendDisabledReason(true, "Read only", false, en))
    }

    @Test fun offlineRestrictsEveryTileButLeavesThePanelAndLocalToolsAvailable() {
        val strings = FlareStrings()
        val reason = strings.composerOffline
        val actions = defaultComposerActions(strings) + listOf(
            FlareComposerAction("plugin:poll", icon = "poll", kind = FlareComposerActionKind.Plugin),
            FlareComposerAction("restricted", icon = "phone", enabled = false, disabledReason = "Unavailable"),
        )
        val blocked = actions.withComposerRestriction(reason)
        assertEquals(actions.map { it.id }, blocked.map { it.id })
        assertTrue(blocked.none { it.enabled })
        assertTrue(blocked.dropLast(1).all { it.disabledReason == reason })
        assertEquals("Unavailable", blocked.last().disabledReason)
        assertEquals(actions, actions.withComposerRestriction(null))
        assertTrue(actions.first().enabled)
        fun tools(hasPanel: Boolean) = composerToolKeys(
            strings, disabled = false, canEmoji = true, canVoice = true, canImage = true,
            canMore = true, richMode = false, panelOpen = if (hasPanel) false else null, sendBlocked = true,
        ).filter { it.enabled }.map { it.id }
        assertEquals(listOf("emoji", "mention", "voice", "richText", "more"), tools(true))
        assertEquals(listOf("emoji", "mention", "voice", "richText"), tools(false))
    }

    @Test fun offlineBlocksImmediateStickerSendsButKeepsDraftEdits() {
        val sent = mutableListOf<Pair<String, String>>()
        val send: (String, String) -> Unit = { pack, id -> sent += pack to id }
        assertNull(composerStickerSender(disabled = false, sendBlocked = true, send))
        assertNull(composerStickerSender(disabled = true, sendBlocked = false, send))
        assertEquals("a[smile]b", composerEmojiEdit("ab", 1 to 1, "smile", null)?.text)
        assertTrue(sent.isEmpty())
        composerStickerSender(disabled = false, sendBlocked = false, send)?.invoke("classic", "one")
        assertEquals(listOf("classic" to "one"), sent)
    }

    @Test fun offlineKeepsPausedAndLimitClipsUntilExplicitSendAfterReconnect() {
        for (duration in listOf(1000, VOICE_LIMIT_MS)) {
            val state = VoiceRecording()
            assertTrue(state.begin())
            if (duration < VOICE_LIMIT_MS) state.pause()
            assertFalse(state.completed(duration, autoSendAtLimit = true, blocked = true))
            assertFalse(state.claimSend(blocked = true))
            assertEquals(VoiceRecordingPhase.Paused, state.phase)
            assertEquals(duration, state.elapsedMs)
            assertTrue(state.claimSend(blocked = false))
            assertFalse(state.claimSend(blocked = false))
        }
    }

    @Test fun enterBelongsToHardwareWithoutShiftOrAnImeCandidate() {
        for (key in listOf(KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER)) {
            assertTrue(composerHardwareSubmit(key, shift = false, composing = false, software = false))
            assertFalse(composerHardwareSubmit(key, shift = true, composing = false, software = false))
            assertFalse(composerHardwareSubmit(key, shift = false, composing = true, software = false))
            assertFalse(composerHardwareSubmit(key, shift = false, composing = false, software = true))
        }
        assertFalse(composerHardwareSubmit(KeyEvent.KEYCODE_SPACE, false, false, false))
    }

    @Test fun textEditHidesRichFormatting() {
        val keys = composerToolKeys(
            FlareStrings(), disabled = false, canEmoji = true, canVoice = false, canImage = true,
            canMore = false, richMode = false, panelOpen = null, editing = true,
        )
        assertFalse(keys.any { it.id == "richText" })
    }

    @Test fun onlyImagesAndVideosAskForCaptions() {
        val zh = FlareStrings()
        val en = flareStringsEnglish()
        assertEquals("添加图片说明", FlareMediaKind.Image.captionPlaceholder(zh))
        assertEquals("Add a video caption", FlareMediaKind.Video.captionPlaceholder(en))
        assertNull(FlareMediaKind.File.captionPlaceholder(zh))
    }

    @Test fun scrubbingClampsToDurationAndUsesWholeSeconds() {
        assertEquals(0, videoSeekPosition(-1f, 1000))
        assertEquals(0, videoSeekPosition(570f, 0))
        assertEquals(331, videoSeekPosition(331f, 1999))
        assertEquals(1999, videoSeekPosition(2400f, 1999))
        assertEquals("1:00", videoClock(60999))
    }
}
