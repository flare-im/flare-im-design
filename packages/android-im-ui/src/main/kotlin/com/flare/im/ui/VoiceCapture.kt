package com.flare.im.ui

import android.Manifest
import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import androidx.annotation.RequiresPermission
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs

/** The PCM buffer, ready-state label and recording controls all use the same capture limit. */
internal const val VOICE_LIMIT_MS = 65_000
internal const val VOICE_MIN_MS = 250
private const val SAMPLE_RATE = 16_000
private const val PCM_BYTES_PER_SECOND = SAMPLE_RATE * Short.SIZE_BYTES
internal const val VOICE_CAPACITY = VOICE_LIMIT_MS / 1000 * PCM_BYTES_PER_SECOND
private const val MIN_BUFFER_BYTES = 4096

internal fun voiceDurationMs(byteCount: Int): Int = (byteCount.toLong() * 1000 / PCM_BYTES_PER_SECOND).toInt()

/** Peak of a signed 16-bit PCM span. Read only samples that the microphone has already written. */
internal fun voicePeak(pcm: ByteArray, offset: Int, length: Int): Double {
    val samples = ByteBuffer.wrap(pcm, offset, length).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
    var peak = 0
    while (samples.hasRemaining()) peak = maxOf(peak, abs(samples.get().toInt()))
    return peak.toDouble() / -Short.MIN_VALUE
}

/** Lossless pause/resume. Microphone reads, WAV creation and cleanup run off the UI thread. */
internal class VoiceCapture {
    private val pcm by lazy { ByteArray(VOICE_CAPACITY) }
    private var recordedBytes = 0
    @Volatile private var stopping = false
    @Volatile private var closed = false
    @Volatile var durationMs = 0
        private set
    @Volatile var amplitudes = List(WAVE_SAMPLES) { 0.0 }
        private set
    var path: String? = null
        private set

    fun begin() {
        stopping = false
        durationMs = voiceDurationMs(recordedBytes)
    }

    fun pause() { stopping = true }

    @RequiresPermission(Manifest.permission.RECORD_AUDIO)
    suspend fun record(context: Context) {
        withContext(Dispatchers.IO) {
            val size = maxOf(MIN_BUFFER_BYTES, AudioRecord.getMinBufferSize(
                SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
            ))
            val audio = AudioRecord(
                MediaRecorder.AudioSource.MIC, SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, size,
            )
            var bytes = recordedBytes
            try {
                check(audio.state == AudioRecord.STATE_INITIALIZED)
                audio.startRecording()
                while (!stopping && !closed && bytes < pcm.size) {
                    ensureActive()
                    val n = audio.read(pcm, bytes, minOf(size, pcm.size - bytes))
                    check(n > 0)
                    amplitudes = amplitudes.drop(1) + voicePeak(pcm, bytes, n)
                    bytes += n
                    durationMs = voiceDurationMs(bytes)
                }
                audio.stop()
            } finally {
                audio.release()
            }
            ensureActive()
            save(context.cacheDir, bytes)
        }
    }

    @Synchronized
    private fun save(directory: File, bytes: Int) {
        if (closed) return
        val file = File.createTempFile("flare-voice-", ".wav", directory)
        try {
            file.outputStream().use { it.write(voiceWavHeader(bytes)); it.write(pcm, 0, bytes) }
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        path?.let { File(it).delete() }
        path = file.path
        recordedBytes = bytes
        // The paused waveform spans the entire clip, including any earlier recorded segments.
        val samples = bytes / Short.SIZE_BYTES
        amplitudes = List(WAVE_SAMPLES) { i ->
            val start = samples * i / WAVE_SAMPLES
            val end = samples * (i + 1) / WAVE_SAMPLES
            voicePeak(pcm, start * Short.SIZE_BYTES, (end - start) * Short.SIZE_BYTES)
        }
    }

    @Synchronized
    fun close(keepFile: Boolean) {
        closed = true
        if (!keepFile) path?.let { File(it).delete() }
    }
}

/** PCM mono, signed 16-bit little-endian, matching AudioRecord above. */
internal fun voiceWavHeader(byteCount: Int): ByteArray {
    val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
    header.put("RIFF".toByteArray()).putInt(byteCount + 36).put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(1)
    header.putInt(SAMPLE_RATE).putInt(PCM_BYTES_PER_SECOND).putShort(Short.SIZE_BYTES.toShort()).putShort(Short.SIZE_BITS.toShort())
    return header.put("data".toByteArray()).putInt(byteCount).array()
}
