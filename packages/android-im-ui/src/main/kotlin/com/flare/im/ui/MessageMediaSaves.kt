package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/**
 * What the host does for a message list's pictures, videos and files. The kit never touches the SDK: these are the
 * operations are keyed by the save key of the media ([flareMediaSaveKey], or the host's own `keyOf`).
 */
interface FlareMessageMediaSaveHost {
    /**
     * Save [content] of [message] and return the saved name. Report progress when known. Return null
     * when the platform took the file without a receipt on this device: its key stays a download. Throw on failure.
     */
    suspend fun save(message: FlareMessageData, content: FlareMessageContent, progress: (Int) -> Unit): String?

    /** Name of the verified local file, or null if no longer saved. */
    suspend fun savedName(key: String, message: FlareMessageData, content: FlareMessageContent): String?

    /** Recheck [active] after looking up a transfer and before sending the cancellation. */
    suspend fun cancel(message: FlareMessageData, content: FlareMessageContent, active: () -> Boolean): Boolean

    /** Show the saved file of [key] in its folder. False when the file is gone: its key becomes a download again. */
    suspend fun reveal(key: String, message: FlareMessageData, content: FlareMessageContent): Boolean
}

/**
 * The key a picture, video, voice clip or file is recorded under. An album itself never has a key.
 */
fun flareMediaSaveKey(message: FlareMessageData, content: FlareMessageContent): String? {
    if (flareMediaDownloadStateKey(message, content) == null) return null
    val key = when (content) {
        is FlareImageContent -> content.url.ifBlank { content.localPath.orEmpty() }
        is FlareVideoContent -> content.url.ifBlank { content.localPath.orEmpty() }
        is FlareAudioContent -> content.url
        is FlareFileContent -> content.url
        else -> ""
    }
    return key.ifBlank { null }
}

/**
 * A message list's save keys, for [MessageList]'s `mediaDownloadStates`, `onMediaDownload` and `onMediaReveal`: a
 * download until the file is saved (its progress while the save runs), then its folder; a folder whose file is gone
 * is a download again, and the next save makes it a folder once more. A failed save is [FlareMediaDownloadStatus.Failed],
 * which the key offers again. Messages that carry the same file share the state.
 */
@Stable
class FlareMessageMediaSaves(
    private val scope: CoroutineScope,
    private val host: FlareMessageMediaSaveHost,
    private val keyOf: (FlareMessageData, FlareMessageContent) -> String? = ::flareMediaSaveKey,
) {
    /** Where each save key stands; a key that is not here is idle. */
    var byKey: Map<String, FlareMediaDownloadState> by mutableStateOf(emptyMap())
        private set

    private val asked = HashSet<String>()
    private var queue: Job? = null
    // Only a deliberate failed attempt has UI state when the host cannot resolve a receipt key.
    private var unresolved by mutableStateOf(emptySet<String>())

    /** The list's keys are per row / tile. The host's keys identify actual saved copies across rows. */
    private inline fun eachKey(messages: List<FlareMessageData>, visit: (String, String?, FlareMessageData, FlareMessageContent) -> Unit) {
        for (message in messages) {
            if (!message.canShowMedia) continue
            val content = message.content
            if (content is FlareImageGroupContent) {
                content.images.forEachIndexed { index, image ->
                    visit(albumDownloadStateKey(message.id, index), keyOf(message, image), message, image)
                }
            } else if (flareMediaDownloadStateKey(message, content) != null) {
                visit(message.id, keyOf(message, content), message, content)
            }
        }
    }

    fun states(messages: List<FlareMessageData>): Map<String, FlareMediaDownloadState> {
        val states = byKey
        if (states.isEmpty() && unresolved.isEmpty()) return emptyMap()
        return buildMap {
            eachKey(messages) { row, key, _, _ ->
                if (key != null) states[key]?.let { put(row, it) }
                else if (row in unresolved) put(row, FlareMediaDownloadState(FlareMediaDownloadStatus.Failed))
            }
        }
    }

    /** Whether [message]'s media is saved here: its menu offers "show in folder" in place of "save" (`mediaSaved`). */
    fun isSaved(message: FlareMessageData, content: FlareMessageContent = message.content): Boolean =
        keyOf(message, content)?.let { byKey[it]?.isSaved } == true

    /** Asks the host once per new key in [messages] whether it is saved, one at a time: a long history fans out nothing. */
    fun track(messages: List<FlareMessageData>) {
        val pending = mutableListOf<Triple<String, FlareMessageData, FlareMessageContent>>()
        eachKey(messages) { _, key, message, content ->
            if (key != null && asked.add(key)) pending.add(Triple(key, message, content))
        }
        if (pending.isEmpty()) return
        val previous = queue
        queue = scope.launch {
            previous?.join()
            for ((key, message, content) in pending) {
                if (byKey[key] != null) continue
                val saved = try {
                    host.savedName(key, message, content)
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    asked.remove(key)
                    null
                }
                if (saved != null && byKey[key] == null) set(key, FlareMediaDownloadState(FlareMediaDownloadStatus.Done, fileName = saved))
            }
        }
    }

    /** The list's `onMediaDownload`: saves [content]; a second press while it runs does nothing. */
    fun download(message: FlareMessageData, content: FlareMessageContent) {
        val row = flareMediaDownloadStateKey(message, content) ?: return
        val key = keyOf(message, content)
        if (key == null) {
            unresolved = unresolved + row
            return
        }
        if (row in unresolved) unresolved = unresolved - row
        if (byKey[key]?.isDownloading == true || byKey[key]?.isSaved == true) return
        var finished = false
        var cancelling: CompletableDeferred<Boolean>? = null
        fun cancel() {
            if (finished || cancelling != null) return
            val answer = CompletableDeferred<Boolean>()
            cancelling = answer
            set(key, byKey.getValue(key).copy(onCancel = null))
            scope.launch {
                val confirmed = try {
                    host.cancel(message, content) { !finished }
                } catch (cancelled: CancellationException) {
                    answer.cancel(cancelled)
                    throw cancelled
                } catch (_: Exception) { false }
                answer.complete(confirmed)
                if (!confirmed && !finished) {
                    cancelling = null
                    set(key, byKey.getValue(key).copy(onCancel = ::cancel))
                }
            }
        }
        set(key, FlareMediaDownloadState(FlareMediaDownloadStatus.Downloading, onCancel = ::cancel))
        scope.launch {
            val next = try {
                val kept = host.save(message, content) { pct ->
                    if (!finished && byKey[key]?.isDownloading == true) {
                        set(key, byKey.getValue(key).copy(progressPct = pct.coerceIn(0, 100)))
                    }
                }
                finished = true
                if (kept == null) {
                    cancelling?.await()
                    null
                } else FlareMediaDownloadState(FlareMediaDownloadStatus.Done, fileName = kept)
            } catch (cancelled: CancellationException) {
                set(key, null)
                throw cancelled
            } catch (_: Exception) {
                finished = true
                if (cancelling?.await() == true) null else FlareMediaDownloadState(FlareMediaDownloadStatus.Failed)
            } finally { finished = true }
            set(key, next)
        }
    }

    /** A stale Locate never authorizes a new save. Only the explicit retry or Save command does. */
    fun reveal(message: FlareMessageData, content: FlareMessageContent) {
        if (flareMediaDownloadStateKey(message, content) == null) return
        val key = keyOf(message, content) ?: return
        val receipt = byKey[key]?.takeIf { it.isSaved } ?: return
        scope.launch {
            val there = try {
                host.reveal(key, message, content)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                true
            }
            if (!there && byKey[key] === receipt) set(key, FlareMediaDownloadState(FlareMediaDownloadStatus.Moved))
        }
    }

    private fun set(key: String, state: FlareMediaDownloadState?) {
        byKey = if (state == null) byKey - key else byKey + (key to state)
    }
}

/**
 * A [FlareMessageMediaSaves] for [messages], asking [host] about each new file as its message shows up; [keyOf] is
 * the key a file is saved under (the host's stored-file id, say). Hand `states(messages)`, `download` and `reveal` to
 * [MessageList], and `isSaved(message)` to [MessageActionSheet]'s `mediaSaved`.
 */
@Composable
fun rememberFlareMessageMediaSaves(
    messages: List<FlareMessageData>,
    host: FlareMessageMediaSaveHost,
    keyOf: (FlareMessageData, FlareMessageContent) -> String? = ::flareMediaSaveKey,
): FlareMessageMediaSaves {
    val scope = rememberCoroutineScope()
    val latest by rememberUpdatedState(host)
    val saves = remember(scope) {
        FlareMessageMediaSaves(scope, object : FlareMessageMediaSaveHost {
            override suspend fun save(message: FlareMessageData, content: FlareMessageContent, progress: (Int) -> Unit) =
                latest.save(message, content, progress)
            override suspend fun savedName(key: String, message: FlareMessageData, content: FlareMessageContent) =
                latest.savedName(key, message, content)
            override suspend fun cancel(message: FlareMessageData, content: FlareMessageContent, active: () -> Boolean) =
                latest.cancel(message, content, active)
            override suspend fun reveal(key: String, message: FlareMessageData, content: FlareMessageContent) =
                latest.reveal(key, message, content)
        }, keyOf)
    }
    LaunchedEffect(saves, messages) { saves.track(messages) }
    return saves
}
