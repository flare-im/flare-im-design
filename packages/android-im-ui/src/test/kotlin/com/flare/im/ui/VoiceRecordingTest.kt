package com.flare.im.ui

import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class VoiceRecordingTest {
    @Test fun countdownOnlyCoversTheLastTenSecondsAndUsesTheSelectedLanguage() {
        assertEquals(null, voiceCountdown(54_999, FlareAppStrings.enUS))
        assertEquals("Sending in 10 s", voiceCountdown(55_000, FlareAppStrings.enUS))
        assertEquals("1 秒后自动发送", voiceCountdown(64_999, FlareAppStrings.zhCN))
        assertEquals(null, voiceCountdown(65_000, FlareAppStrings.zhCN))
        assertEquals("Hold the left mouse button to talk", FlareAppStrings.enUS.voiceHoldMouseTip)
        assertEquals("松开保留", FlareAppStrings.zhCN.voiceReleaseKeep)
    }

    @Test fun aBlockingReadCannotAddAudioAfterReleaseOrInflateAResumedSegment() {
        val buffer = 4096
        assertEquals(249, voiceDurationMs(voiceSegmentBytes(0, 2 * buffer, 249)))
        assertEquals(250, voiceDurationMs(voiceSegmentBytes(0, 2 * buffer, 250)))
        assertEquals(349, voiceDurationMs(voiceSegmentBytes(3200, 3200 + 2 * buffer, 249)))
        assertEquals(3200, voiceSegmentBytes(3200, 3200 + buffer, -10))
        assertEquals(buffer, voiceSegmentBytes(0, buffer, 300))
    }

    @Test fun releaseAndLimitHaveOneOutcomeEvenDuringTheLastWrite() {
        for (input in VoiceHold.entries) {
            val state = VoiceRecording()
            state.begin(input)
            state.move(input.cancelDp.toFloat())
            assertFalse(state.cancelling)
            state.move(input.cancelDp + 1f)
            assertTrue(state.cancelling)
            state.move(0f)
            state.release(blocked = false)
            state.pause()
            assertFalse(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
            assertEquals(VoiceRecordingPhase.Paused, state.phase)
            assertFalse(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
        }
    }

    @Test fun interruptionBeatsTheLastBufferEvenAfterFocusReturns() {
        val state = VoiceRecording()
        assertTrue(state.begin())
        state.pause()
        assertFalse(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
        assertEquals(VoiceRecordingPhase.Paused, state.phase)
        assertTrue(state.claimSend(blocked = false))
    }

    @Test fun theReadyLabelAndWavCapacityUseTheCaptureLimit() {
        assertEquals("最长 65 秒", voiceLimitLabel(FlareStrings()))
        assertEquals("Up to 65 s", voiceLimitLabel(flareStringsEnglish()))
        assertEquals(VOICE_LIMIT_MS, voiceDurationMs(VOICE_CAPACITY))
        assertTrue(voiceDurationMs(VOICE_CAPACITY - Short.SIZE_BYTES) < VOICE_LIMIT_MS)
        val header = ByteBuffer.wrap(voiceWavHeader(VOICE_CAPACITY)).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(16_000, header.getInt(24))
        assertEquals(32_000, header.getInt(28))
        assertEquals(VOICE_CAPACITY, header.getInt(40))
        val samples = byteArrayOf(0, 0, 0, 64, 0, -128)
        assertEquals(0.0, voicePeak(samples, 0, 2))
        assertEquals(0.5, voicePeak(samples, 2, 2))
        assertEquals(1.0, voicePeak(samples, 0, samples.size))
        assertEquals("0:08", voiceClock(8))
        assertEquals("1:05", voiceClock(VOICE_LIMIT_MS / 1000))
    }

    @Test fun discardPausesAndRequiresConfirmationEvenWhenTheLastBufferFillsTheLimit() {
        val state = VoiceRecording()
        assertTrue(state.begin())
        state.pause(discard = true)
        assertFalse(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
        assertEquals(VoiceRecordingPhase.ConfirmDiscard, state.phase)
        assertFalse(state.claimSend(blocked = false))
        state.cancelDiscard()
        assertEquals(VoiceRecordingPhase.Paused, state.phase)
        assertEquals(VOICE_LIMIT_MS, state.elapsedMs)
        assertFalse(state.begin())
        state.pause(discard = true)
        assertEquals(VoiceRecordingPhase.ConfirmDiscard, state.phase)
    }

    @Test fun aShortClipCanContinueAndOnlyAValidDurationEnablesSend() {
        val state = VoiceRecording()
        assertTrue(state.begin())
        state.pause()
        assertFalse(state.completed(249, autoSendAtLimit = true, blocked = false))
        assertTrue(state.tooShort)
        assertEquals("说话时间太短", FlareStrings().voiceTooShort)
        assertFalse(state.claimSend(blocked = false))
        assertTrue(state.begin())
        state.pause()
        assertFalse(state.completed(250, autoSendAtLimit = true, blocked = false))
        assertFalse(state.tooShort)
        assertTrue(state.claimSend(blocked = false))
        assertFalse(state.claimSend(blocked = false))
    }

    @Test fun reachingTheLimitClaimsOnlyOneSendAndARetryIsExplicit() {
        val state = VoiceRecording()
        assertTrue(state.begin())
        assertTrue(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
        assertEquals(VoiceRecordingPhase.Sending, state.phase)
        assertFalse(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
        assertFalse(state.claimSend(blocked = false))
        val failure = FlareStrings().inlineVoiceComposerSendFailed
        state.sendFailed(failure)
        assertEquals(VoiceRecordingPhase.Paused, state.phase)
        assertEquals(failure, state.error)
        assertFalse(state.begin())
        assertTrue(state.claimSend(blocked = false))
    }

    @Test fun blockedOrStandaloneCaptureStaysPausedAndNeverSubmitsItself() {
        for ((automatic, blocked) in listOf(true to true, false to false)) {
            val state = VoiceRecording()
            assertTrue(state.begin())
            assertFalse(state.completed(VOICE_LIMIT_MS, autoSendAtLimit = automatic, blocked = blocked))
            assertEquals(VoiceRecordingPhase.Paused, state.phase)
            assertFalse(state.claimSend(blocked = true))
            assertTrue(state.claimSend(blocked = false))
        }
    }
}
