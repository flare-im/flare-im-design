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
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/**
 * What the host does for a message list's pictures, videos and files. The kit never touches the SDK: these are the
 * three calls it needs, each keyed by the save key of the media ([flareMediaSaveKey], or the host's own `keyOf`).
 */
interface FlareMessageMediaSaveHost {
    /**
     * Save [content] of [message]; report how far it is (0–100) through [progress] when the host knows. Return false
     * when the platform took the file without a receipt on this device: its key stays a download. Throw on failure.
     */
    suspend fun save(message: FlareMessageData, content: FlareMessageContent, progress: (Int) -> Unit): Boolean

    /** Whether [key] is saved on this device and still there. Asked once per key when its message shows up. */
    suspend fun isSaved(key: String): Boolean

    /** Show the saved file of [key] in its folder. False when the file is gone: its key becomes a download again. */
    suspend fun reveal(key: String, message: FlareMessageData, content: FlareMessageContent): Boolean
}

/**
 * The key a saved picture, video, voice clip or file is recorded under: its address, else its local copy. Null for
 * anything else, and for a picture of an album — one key cannot stand for its pictures, so an album keeps its own save flow.
 */
fun flareMediaSaveKey(message: FlareMessageData, content: FlareMessageContent): String? {
    if (message.isRecalled || message.content is FlareImageGroupContent) return null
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

    /** The list's `mediaDownloadStates` for [messages]: each message's state by its id, idle ones left out. */
    fun states(messages: List<FlareMessageData>): Map<String, FlareMediaDownloadState> {
        val states = byKey
        if (states.isEmpty()) return emptyMap()
        return buildMap {
            for (message in messages) {
                val key = keyOf(message, message.content) ?: continue
                states[key]?.let { put(message.id, it) }
            }
        }
    }

    /** Whether [message]'s media is saved here: its menu offers "show in folder" in place of "save" (`mediaSaved`). */
    fun isSaved(message: FlareMessageData): Boolean =
        keyOf(message, message.content)?.let { byKey[it]?.isSaved } == true

    /** Asks the host once per new key in [messages] whether it is saved, one at a time: a long history fans out nothing. */
    fun track(messages: List<FlareMessageData>) {
        for (message in messages) {
            val key = keyOf(message, message.content) ?: continue
            if (!asked.add(key)) continue
            val previous = queue
            queue = scope.launch {
                previous?.join()
                if (byKey[key] != null) return@launch
                val saved = try {
                    host.isSaved(key)
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    false
                }
                if (saved && byKey[key] == null) set(key, FlareMediaDownloadState(FlareMediaDownloadStatus.Done))
            }
        }
    }

    /** The list's `onMediaDownload`: saves [content]; a second press while it runs does nothing. */
    fun download(message: FlareMessageData, content: FlareMessageContent) {
        val key = keyOf(message, content) ?: return
        if (byKey[key]?.isDownloading == true) return
        set(key, FlareMediaDownloadState(FlareMediaDownloadStatus.Downloading))
        scope.launch {
            val next = try {
                val kept = host.save(message, content) { pct ->
                    if (byKey[key]?.isDownloading == true) {
                        set(key, FlareMediaDownloadState(FlareMediaDownloadStatus.Downloading, pct.coerceIn(0, 100)))
                    }
                }
                if (kept) FlareMediaDownloadState(FlareMediaDownloadStatus.Done) else null
            } catch (cancelled: CancellationException) {
                set(key, null)
                throw cancelled
            } catch (_: Exception) {
                // The host said why; the key offers the download again.
                FlareMediaDownloadState(FlareMediaDownloadStatus.Failed)
            }
            set(key, next)
        }
    }

    /** The list's `onMediaReveal`: shows the saved file; one that is gone turns back into a download, one not saved is saved. */
    fun reveal(message: FlareMessageData, content: FlareMessageContent) {
        val key = keyOf(message, content) ?: return
        if (byKey[key]?.isSaved != true) return download(message, content)
        scope.launch {
            val there = try {
                host.reveal(key, message, content)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                true
            }
            if (!there && byKey[key]?.isSaved == true) set(key, null)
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
            override suspend fun isSaved(key: String) = latest.isSaved(key)
            override suspend fun reveal(key: String, message: FlareMessageData, content: FlareMessageContent) =
                latest.reveal(key, message, content)
        }, keyOf)
    }
    LaunchedEffect(saves, messages) { saves.track(messages) }
    return saves
}
