package com.flare.im.ui

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlin.math.roundToInt

internal enum class FlareVoicePhase { Idle, Preparing, Playing, Paused, Failed }

internal interface FlareVoiceEngine {
    fun open(url: String, onPrepared: (durationMs: Int) -> Unit, onCompleted: () -> Unit, onError: () -> Unit)
    fun start(speed: Double)
    fun pause()
    fun seekTo(positionMs: Int)
    val positionMs: Int
    fun release()
}

/** One player per timeline. Late callbacks cannot change the player that replaced them. */
@Stable
internal class FlareVoicePlayback(private val newEngine: () -> FlareVoiceEngine) {
    var activeKey: String? by mutableStateOf(null)
        private set
    var phase: FlareVoicePhase by mutableStateOf(FlareVoicePhase.Idle)
        private set
    var positionMs: Int by mutableIntStateOf(0)
        private set
    var speed: Double by mutableDoubleStateOf(1.0)
        private set
    var recording: Boolean by mutableStateOf(false)
        private set

    val durations = mutableStateMapOf<String, Int>()
    private var engine: FlareVoiceEngine? = null
    private var pendingSeek: Double? = null

    fun phaseOf(key: String): FlareVoicePhase = if (activeKey == key) phase else FlareVoicePhase.Idle

    fun setRecorderActive(active: Boolean) {
        if (active) stop()
        recording = active
    }

    fun toggle(key: String, src: String) {
        if (recording) return
        when (phaseOf(key)) {
            FlareVoicePhase.Playing -> control { it.pause(); phase = FlareVoicePhase.Paused }
            FlareVoicePhase.Paused -> control { it.start(speed); phase = FlareVoicePhase.Playing }
            FlareVoicePhase.Preparing -> stop()
            FlareVoicePhase.Idle, FlareVoicePhase.Failed -> prepare(key, src)
        }
    }

    fun cycleSpeed() {
        if (recording) return
        speed = when (speed) {
            1.0 -> 1.5
            1.5 -> 2.0
            else -> 1.0
        }
        // MediaPlayer starts when a positive playback rate is set. Defer while paused.
        if (phase == FlareVoicePhase.Playing) control { it.start(speed) }
    }

    /** Seeking a fresh clip prepares it silently. A paused clip stays paused until the user asks to play. */
    fun seek(key: String, src: String, progress: Double) {
        if (recording || !progress.isFinite()) return
        val fraction = progress.coerceIn(0.0, 1.0)
        when (phaseOf(key)) {
            FlareVoicePhase.Idle, FlareVoicePhase.Failed -> prepare(key, src, fraction)
            FlareVoicePhase.Preparing -> pendingSeek = fraction
            FlareVoicePhase.Playing, FlareVoicePhase.Paused -> control { seekPrepared(it, key, fraction) }
        }
    }

    private fun seekPrepared(player: FlareVoiceEngine, key: String, fraction: Double) {
        val duration = durations[key] ?: return
        positionMs = (fraction * duration).roundToInt()
        player.seekTo(positionMs)
    }

    private fun prepare(key: String, src: String, seek: Double? = null) {
        stop()
        activeKey = key
        val url = flarePlayableMediaUrl(src)
        if (url == null) {
            phase = FlareVoicePhase.Failed
            return
        }
        phase = FlareVoicePhase.Preparing
        pendingSeek = seek
        val current = newEngine()
        engine = current
        current.open(
            url,
            onPrepared = { duration ->
                if (engine === current) control { player ->
                    if (duration > 0) durations[key] = duration
                    pendingSeek?.let { seekPrepared(player, key, it) }
                    pendingSeek = null
                    if (seek == null) {
                        player.start(speed)
                        phase = FlareVoicePhase.Playing
                    } else phase = FlareVoicePhase.Paused
                }
            },
            onCompleted = { if (engine === current) stop() },
            onError = { if (engine === current) fail() },
        )
    }

    fun tick() {
        if (phase == FlareVoicePhase.Playing) control { positionMs = it.positionMs }
    }

    private inline fun control(action: (FlareVoiceEngine) -> Unit) {
        val current = engine ?: return
        try {
            action(current)
        } catch (_: RuntimeException) {
            if (engine === current) fail()
        }
    }

    private fun fail() {
        releaseEngine()
        phase = FlareVoicePhase.Failed
    }

    fun stop() {
        releaseEngine()
        activeKey = null
        phase = FlareVoicePhase.Idle
        positionMs = 0
        pendingSeek = null
    }

    private fun releaseEngine() {
        val current = engine ?: return
        engine = null
        current.release()
    }
}

/** MediaPlayer and its callbacks run on the main thread. Acquisition is asynchronous. */
internal class MediaPlayerVoiceEngine(private val context: Context) : FlareVoiceEngine {
    private val player = MediaPlayer()

    override fun open(url: String, onPrepared: (durationMs: Int) -> Unit, onCompleted: () -> Unit, onError: () -> Unit) {
        player.setAudioAttributes(
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build(),
        )
        player.setOnPreparedListener { onPrepared(runCatching { it.duration }.getOrDefault(0)) }
        player.setOnCompletionListener { onCompleted() }
        player.setOnErrorListener { _, _, _ -> onError(); true }
        try {
            player.setDataSource(context, Uri.parse(url))
            player.prepareAsync()
        } catch (_: Exception) {
            onError()
        }
    }

    override fun start(speed: Double) {
        if (!player.isPlaying) player.start()
        player.playbackParams = player.playbackParams.setSpeed(speed.toFloat())
    }

    override fun seekTo(positionMs: Int) = player.seekTo(positionMs.toLong(), MediaPlayer.SEEK_CLOSEST)

    override fun pause() = player.pause()

    override val positionMs: Int get() = player.currentPosition

    override fun release() = player.release()
}
