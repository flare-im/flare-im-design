package com.flare.im.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

internal enum class VoiceRecordingPhase { Ready, Recording, Pausing, Paused, ConfirmDiscard, Sending }
internal enum class VoiceHold(val cancelDp: Int) { Touch(80), Mouse(48) }
private enum class Finish { Limit, Pause, Send, Keep, Cancel, Confirm }

/** One recording. The only path into Sending is [claimSend], shared by manual and automatic submission. */
internal class VoiceRecording {
    var phase by mutableStateOf(VoiceRecordingPhase.Ready)
        private set
    var elapsedMs by mutableIntStateOf(0)
        private set
    var error by mutableStateOf<String?>(null)
    var pendingPermission by mutableStateOf(false)
    var hold by mutableStateOf<VoiceHold?>(null)
        private set
    var cancelling by mutableStateOf(false)
        private set
    private var finish = Finish.Limit

    val tooShort get() = phase == VoiceRecordingPhase.Paused && elapsedMs < VOICE_MIN_MS
    val atLimit get() = elapsedMs >= VOICE_LIMIT_MS
    val sending get() = phase == VoiceRecordingPhase.Sending

    fun begin(input: VoiceHold? = null): Boolean {
        if (phase != VoiceRecordingPhase.Ready && phase != VoiceRecordingPhase.Paused || atLimit) return false
        error = null
        hold = input
        cancelling = false
        finish = Finish.Limit
        phase = VoiceRecordingPhase.Recording
        return true
    }

    val cancelled get() = finish == Finish.Cancel || finish == Finish.Limit && cancelling

    fun move(upDp: Float) {
        if (phase == VoiceRecordingPhase.Recording) hold?.let { cancelling = upDp > it.cancelDp }
    }

    fun release(blocked: Boolean, cancel: Boolean = false) {
        if (phase != VoiceRecordingPhase.Recording || hold == null) return
        finish = when {
            cancel || cancelling -> Finish.Cancel
            blocked -> Finish.Keep
            else -> Finish.Send
        }
        phase = VoiceRecordingPhase.Pausing
    }

    fun pause(discard: Boolean = false) {
        if (phase == VoiceRecordingPhase.Recording) {
            finish = if (discard) Finish.Confirm else Finish.Pause
            phase = VoiceRecordingPhase.Pausing
        } else if (phase == VoiceRecordingPhase.Pausing && (finish == Finish.Send || finish == Finish.Keep)) {
            // The host can lose focus or switch conversations while the WAV is being sealed.
            finish = Finish.Pause
        } else if (phase == VoiceRecordingPhase.Paused && discard) phase = VoiceRecordingPhase.ConfirmDiscard
    }

    fun cancelDiscard() {
        if (phase == VoiceRecordingPhase.ConfirmDiscard) phase = VoiceRecordingPhase.Paused
    }

    /** Decide once when the completed recording becomes available, even if a pause and the limit coincide. */
    fun completed(durationMs: Int, autoSendAtLimit: Boolean, blocked: Boolean): Boolean {
        if (phase != VoiceRecordingPhase.Recording && phase != VoiceRecordingPhase.Pausing) return false
        elapsedMs = durationMs
        hold = null
        phase = when {
            cancelled || (finish == Finish.Send || finish == Finish.Keep) && elapsedMs < VOICE_MIN_MS -> VoiceRecordingPhase.Ready
            finish == Finish.Confirm -> VoiceRecordingPhase.ConfirmDiscard
            else -> VoiceRecordingPhase.Paused
        }
        return (finish == Finish.Send || finish == Finish.Limit && autoSendAtLimit && atLimit) && claimSend(blocked)
    }

    fun captureFailed(message: String, hasPrevious: Boolean) {
        hold = null
        phase = if (hasPrevious) VoiceRecordingPhase.Paused else VoiceRecordingPhase.Ready
        error = message
    }

    fun claimSend(blocked: Boolean): Boolean {
        if (blocked || phase != VoiceRecordingPhase.Paused || tooShort) return false
        phase = VoiceRecordingPhase.Sending
        error = null
        return true
    }

    fun sendFailed(message: String) {
        phase = VoiceRecordingPhase.Paused
        error = message
    }
}

internal fun voiceLimitLabel(strings: FlareStrings): String =
    strings.voiceMaxDuration.replace("{seconds}", (VOICE_LIMIT_MS / 1000).toString())
