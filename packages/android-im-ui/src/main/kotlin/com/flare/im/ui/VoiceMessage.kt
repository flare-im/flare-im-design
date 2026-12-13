package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics

/** The play control of a [VoiceMessage], named for what a tap does next: retry after a failure, pause while playing, else play. */
internal fun voiceMessageControl(strings: FlareStrings, playing: Boolean, failed: Boolean): FlareIconControlSpec = when {
    failed -> FlareIconControlSpec("voice", "refresh", strings.retry)
    playing -> FlareIconControlSpec("voice", "pause", strings.pause)
    else -> FlareIconControlSpec("voice", "play", strings.play)
}

/** What a [VoiceMessage] shows beside its waveform, and what TalkBack reads when that differs ([spoken]). */
internal data class VoiceMessageTime(val text: String, val spoken: String? = null)

/**
 * The failure; elapsed / total while playing or paused part-way; the duration (`12"`, read as seconds)
 * otherwise; the word for a voice message while the duration is still unknown.
 */
internal fun voiceMessageTime(strings: FlareStrings, seconds: Int, elapsedSeconds: Int, playing: Boolean, failed: Boolean): VoiceMessageTime = when {
    failed -> VoiceMessageTime(strings.voicePlaybackFailed)
    (playing || elapsedSeconds > 0) && seconds > 0 -> VoiceMessageTime("${voiceClock(elapsedSeconds.coerceIn(0, seconds))} / ${voiceClock(seconds)}")
    seconds > 0 -> VoiceMessageTime("$seconds\"", strings.voiceDuration(seconds))
    else -> VoiceMessageTime(strings.voiceMessage)
}

internal fun voiceClock(seconds: Int): String = "%d:%02d".format(seconds / 60, seconds % 60)

/** Standalone voice body. A host that only handles play gets the same player without interactive seek or speed. */
@Composable
fun VoiceMessage(
    seconds: Int = 1,
    playing: Boolean = false,
    onPlay: (() -> Unit)? = null,
    elapsedSeconds: Int = 0,
    failed: Boolean = false,
) {
    val time = voiceMessageTime(flareStrings(), seconds, elapsedSeconds, playing, failed)
    Box(time.spoken?.let { spoken -> Modifier.semantics { contentDescription = spoken } } ?: Modifier) {
        VoicePlayer(
            durationLabel = time.text,
            progress = voiceProgress(elapsedSeconds, seconds),
            playing = playing,
            failed = failed,
            onToggle = onPlay,
        )
    }
}

internal fun voiceProgress(position: Int, duration: Int): Double =
    if (duration <= 0) 0.0 else position.coerceIn(0, duration).toDouble() / duration

/** Count down from the real duration when available. A subsecond voice still shows one second before it finishes. */
internal fun voiceRemainingLabel(strings: FlareStrings, durationMs: Int, positionMs: Int): String =
    if (durationMs <= 0) strings.voiceMessage
    else voiceClock(kotlin.math.ceil((durationMs - positionMs.coerceIn(0, durationMs)) / 1000.0).toInt())

/** The timeline owns one player per list and dispatches events with the original message key. */
@Composable
internal fun TimelineVoicePlayer(
    content: FlareAudioContent,
    key: String,
    playback: FlareVoicePlayback?,
    outbound: Boolean,
    onPlay: (() -> Unit)?,
) {
    val phase = playback?.phaseOf(key) ?: FlareVoicePhase.Idle
    val durationMs = playback?.durations?.get(key) ?: content.durationSec * 1000
    val positionMs = if (playback?.activeKey == key) playback.positionMs else 0
    val enabled = playback?.recording != true
    VoicePlayer(
        durationLabel = voiceRemainingLabel(flareStrings(), durationMs, positionMs),
        progress = voiceProgress(positionMs, durationMs),
        playing = phase == FlareVoicePhase.Preparing || phase == FlareVoicePhase.Playing,
        failed = phase == FlareVoicePhase.Failed,
        speed = playback?.speed ?: 1.0,
        outbound = outbound,
        onToggle = onPlay.takeIf { enabled },
        onSeek = playback?.takeIf { enabled }?.let { voice -> { voice.seek(key, content.url, it) } },
        onCycleSpeed = playback?.takeIf { enabled }?.let { it::cycleSpeed },
    )
}
