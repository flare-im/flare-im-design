package com.flare.im.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

internal enum class VoiceRecordingPhase { Ready, Recording, Pausing, Paused, ConfirmDiscard, Sending }

/** One recording. The only path into Sending is [claimSend], shared by manual and automatic submission. */
internal class VoiceRecording {
    var phase by mutableStateOf(VoiceRecordingPhase.Ready)
        private set
    var elapsedMs by mutableIntStateOf(0)
        private set
    var error by mutableStateOf<String?>(null)
    var pendingPermission by mutableStateOf(false)
    private var discardRequested = false

    val tooShort get() = phase == VoiceRecordingPhase.Paused && elapsedMs < VOICE_MIN_MS
    val atLimit get() = elapsedMs >= VOICE_LIMIT_MS
    val sending get() = phase == VoiceRecordingPhase.Sending

    fun begin(): Boolean {
        if (phase != VoiceRecordingPhase.Ready && phase != VoiceRecordingPhase.Paused || atLimit) return false
        error = null
        phase = VoiceRecordingPhase.Recording
        return true
    }

    fun pause(discard: Boolean = false) {
        if (phase == VoiceRecordingPhase.Recording) {
            discardRequested = discard
            phase = VoiceRecordingPhase.Pausing
        } else if (phase == VoiceRecordingPhase.Paused && discard) phase = VoiceRecordingPhase.ConfirmDiscard
    }

    fun cancelDiscard() {
        if (phase == VoiceRecordingPhase.ConfirmDiscard) phase = VoiceRecordingPhase.Paused
    }

    /** Decide once when the completed recording becomes available, even if a pause and the limit coincide. */
    fun completed(durationMs: Int, autoSendAtLimit: Boolean, blocked: Boolean): Boolean {
        if (phase != VoiceRecordingPhase.Recording && phase != VoiceRecordingPhase.Pausing) return false
        elapsedMs = durationMs
        phase = if (discardRequested) VoiceRecordingPhase.ConfirmDiscard else VoiceRecordingPhase.Paused
        return autoSendAtLimit && atLimit && claimSend(blocked)
    }

    fun captureFailed(message: String, hasPrevious: Boolean) {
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
