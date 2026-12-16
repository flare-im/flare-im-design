package com.flare.im.ui

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import java.io.File

/*
 * Received media the kit consumes on its own. When the host passes no media handler, a tap on an image
 * opens the image preview, a tap on a video opens the video player, and a tap on a voice message plays it
 * in its bubble, one voice at a time. These stay inside the app. Leaving the app is the host's (a file, a
 * map) with one exception: a link without a host link handler opens in the platform's browser, and only
 * when it is a safe web address ([safeExternalUrl]).
 */

/** What a tap on a message body does; null when the body is not tappable. */
internal sealed interface FlareContentTap {
    /** The host's media handler takes the tap. */
    data object Host : FlareContentTap
    data class PreviewImage(val src: String) : FlareContentTap
    /** An album: the body previews the image of the tile that was tapped. */
    data object PreviewAlbumImage : FlareContentTap
    data class PlayVideo(val src: String) : FlareContentTap
    data class PlayVoice(val src: String) : FlareContentTap
    /** The host's file handler opens the file. */
    data object OpenFile : FlareContentTap
    /** A link card: the link intent ([flareLinkTarget]). */
    data class OpenLink(val url: String) : FlareContentTap
    data class WarnLink(val mismatch: FlareLinkMismatch) : FlareContentTap
}

/**
 * The host's media handler, when passed, takes every tap on a media body (full control). Without one,
 * the kit previews an image (its local copy, else the full-size URL, else the thumbnail: [flarePictureSource]),
 * plays a video and plays a voice message, and a file goes to the host's file handler when there is one. A link
 * card is a link, whatever the media handler: it follows the link intent ([flareLinkTarget]) and is not tappable
 * when the link can go nowhere. Location and cards stay the host's: without its media handler they are not tappable.
 */
internal fun flareContentTap(
    content: FlareMessageContent,
    hasMediaHandler: Boolean,
    hasFileHandler: Boolean,
): FlareContentTap? {
    if (content is FlareLinkCardContent) {
        val url = safeExternalUrl(content.url) ?: return null
        val mismatch = FlareLinkMismatch.check(url, content.siteName)
        if (mismatch != null) return FlareContentTap.WarnLink(mismatch)
        return FlareContentTap.OpenLink(url)
    }
    if (!acceptsMediaAction(content)) return null
    if (hasMediaHandler) return FlareContentTap.Host
    return when (content) {
        is FlareImageContent -> FlareContentTap.PreviewImage(flarePictureSource(content, preferThumbnail = false).src)
        is FlareImageGroupContent -> FlareContentTap.PreviewAlbumImage
        is FlareVideoContent -> FlareContentTap.PlayVideo(flareLocalVideoFile(content.localPath)?.path ?: content.url)
        is FlareAudioContent -> FlareContentTap.PlayVoice(content.url)
        is FlareFileContent -> FlareContentTap.OpenFile.takeIf { hasFileHandler }
        else -> null
    }
}

/** The built-in bodies a media handler receives taps from (a link card is a link, see [flareContentTap]). */
private fun acceptsMediaAction(content: FlareMessageContent): Boolean = when (content) {
    is FlareEmojiContent, is FlareStickerContent, is FlareImageContent, is FlareImageGroupContent, is FlareVideoContent, is FlareAudioContent,
    is FlareFileContent, is FlareLocationContent, is FlareCalendarContent,
    is FlareMiniAppContent, is FlareAnnouncementContent -> true
    is FlareCardContent -> content.acceptsTap
    else -> false
}

/** Where a tapped link goes. */
internal sealed interface FlareLinkTarget {
    /** The host's link handler, with the address as the message wrote it (the host gates it). */
    data class Host(val url: String) : FlareLinkTarget
    /** The platform opener, with the normalised safe web address. */
    data class Platform(val url: String) : FlareLinkTarget
}

/**
 * The link intent: the host's link handler takes every link; without one the kit opens a safe web address
 * (http or https, [safeExternalUrl]) with the platform opener, and anything else (`javascript:`, `intent:`,
 * `file:`, a blank string) goes nowhere (null).
 */
internal fun flareLinkTarget(url: String, hasLinkHandler: Boolean): FlareLinkTarget? = when {
    hasLinkHandler -> FlareLinkTarget.Host(url)
    else -> safeExternalUrl(url)?.let { FlareLinkTarget.Platform(it) }
}

/**
 * The link opener of a message body: [onOpenLink] when the host handles links, else the platform's
 * [LocalUriHandler] for a safe web address ([flareLinkTarget]); an address that goes nowhere, or a platform
 * with no app to open it, does nothing. Stable across recompositions, so text keeps its laid-out links.
 */
@Composable
internal fun rememberFlareLinkOpener(onOpenLink: ((String) -> Unit)?): (String) -> Unit {
    val uriHandler = LocalUriHandler.current
    val handler by rememberUpdatedState(onOpenLink)
    return remember(uriHandler) {
        { url ->
            when (val target = flareLinkTarget(url, hasLinkHandler = handler != null)) {
                is FlareLinkTarget.Host -> handler?.invoke(target.url)
                is FlareLinkTarget.Platform -> runCatching { uriHandler.openUri(target.url) }
                null -> Unit
            }
        }
    }
}

/** The schemes the kit's own preview and players load: web media and local media. */
internal val flarePlayableMediaSchemes: Set<String> = setOf("http", "https", "file", "content", "android.resource")

/**
 * The address the kit's preview and players may load, or null: web (http, https) or local (file,
 * content, android.resource, an absolute path) media. Anything else — javascript:, data:, intent: or a
 * blank string — loads nothing and shows the failed state. Presenting media never leaves the app, so this
 * is not the navigation gate ([safeExternalUrl] is).
 */
internal fun flarePlayableMediaUrl(raw: String?): String? {
    val value = raw?.trim().orEmpty()
    if (value.isEmpty()) return null
    if (value.startsWith("/")) return value
    val scheme = Regex("^([a-zA-Z][a-zA-Z0-9+.\\-]*):").find(value)?.groupValues?.get(1)?.lowercase() ?: return null
    return value.takeIf { scheme in flarePlayableMediaSchemes }
}

internal fun flareLocalVideoFile(path: String?): File? = path
    ?.takeIf { it.startsWith("/") }
    ?.let(::File)
    ?.takeIf { it.isFile && it.canRead() }

/** Where a message picture is drawn from: [src], and whether it is the host's local copy ([local]). */
internal data class FlarePictureSource(val src: String, val local: Boolean)

/**
 * Where to draw [image] from, local copies (resolved by the host through the SDK cache) before addresses. Preferring
 * the thumbnail: [FlareImageContent.thumbnailLocalPath], [FlareImageContent.localPath], the thumbnail address, the
 * full-size address; else the full size first: the local copy, the address, then the thumbnail's copy and address.
 * Every message picture is chosen here: the image body and an album's tiles prefer the thumbnail, the preview and
 * the gallery the full size.
 */
internal fun flarePictureSource(image: FlareImageContent, preferThumbnail: Boolean = true): FlarePictureSource {
    val thumbLocal = FlarePictureSource(image.thumbnailLocalPath?.trim().orEmpty(), local = true)
    val local = FlarePictureSource(image.localPath?.trim().orEmpty(), local = true)
    val thumb = FlarePictureSource(image.thumbnailUrl?.trim().orEmpty(), local = false)
    val full = FlarePictureSource(image.url.trim(), local = false)
    val order = if (preferThumbnail) listOf(thumbLocal, local, thumb, full) else listOf(local, full, thumbLocal, thumb)
    return order.firstOrNull { it.src.isNotEmpty() } ?: FlarePictureSource("", local = false)
}

/**
 * What the image loader draws for [picture]: the local copy's file when it is a path, any other source as the
 * address it is; null when there is nothing to draw (the caller's placeholder shows). The preview loads the copy's
 * path through [flarePlayableMediaUrl], which takes local media.
 */
internal fun flarePictureModel(picture: FlarePictureSource): Any? = when {
    picture.src.isEmpty() -> null
    picture.local && picture.src.startsWith("/") -> File(picture.src)
    else -> picture.src
}

/**
 * A full-screen presentation the kit owns. Each names the message its media belongs to ([Image.messageId],
 * [Gallery.messageId] by page, [Video.messageId]; null outside a list), so its download key follows that message's
 * download state while it is open ([FlareMediaOverlay]).
 */
internal sealed interface FlareMediaPresentation {
    /** One picture; [onDownload] is its download key, and there is none without it. [onReveal] is the key once the picture is saved. */
    data class Image(
        val src: String,
        val onDownload: (() -> Unit)? = null,
        val messageId: String? = null,
        val onReveal: (() -> Unit)? = null,
    ) : FlareMediaPresentation
    /** Only the tapped message and its original album index are retained. The timeline supplies the current pages. */
    data class Gallery(val messageId: String, val index: Int) : FlareMediaPresentation
    /** A video; [onDownload] is the player's download key, and there is none without it. [onReveal] is the key once the video is saved. */
    data class Video(
        val src: String,
        val onDownload: (() -> Unit)? = null,
        val messageId: String? = null,
        val onReveal: (() -> Unit)? = null,
    ) : FlareMediaPresentation
}

/**
 * What a tap on a video body opens: the kit player at [src], whose download key hands the body's [content] to
 * [onDownload] (the body's `onMediaDownload`) and, once the video of message [messageId] is saved, to [onReveal]
 * (the body's `onMediaReveal`); there is no key without [onDownload].
 */
internal fun flareVideoPresentation(
    src: String,
    content: FlareMessageContent,
    messageId: String? = null,
    onReveal: ((FlareMessageContent) -> Unit)? = null,
    onDownload: ((FlareMessageContent) -> Unit)?,
): FlareMediaPresentation.Video = FlareMediaPresentation.Video(
    src,
    onDownload?.let { download -> { download(content) } },
    messageId,
    onReveal?.let { reveal -> { reveal(content) } },
)

/** The media a list presents: the full-screen preview or player, and its voice playback. */
@Stable
internal class FlareMediaHost(val voice: FlareVoicePlayback) {
    var presentation: FlareMediaPresentation? by mutableStateOf(null)
        private set

    /** Opens the preview or player; a voice playing stops first. */
    fun present(next: FlareMediaPresentation) {
        voice.stop()
        presentation = next
    }

    fun dismiss() {
        presentation = null
    }

    fun release() {
        voice.stop()
        presentation = null
    }
}

/** The media host of the enclosing [MessageList]; null outside one. */
internal val LocalFlareMediaHost = staticCompositionLocalOf<FlareMediaHost?> { null }

/** The id of the message whose body is composing, so its voice keeps its own playback state. */
internal val LocalFlareMessageKey = staticCompositionLocalOf<String?> { null }

/** The conversation a [MessageList] shows, for the context of its custom content renderers. */
internal val LocalFlareConversationId = staticCompositionLocalOf<String?> { null }

private const val VOICE_TICK_MS = 250L

/**
 * A media host scoped to the caller: playback stops when the caller leaves composition (the list is
 * disposed) or the screen stops (the app goes to the background or another screen covers it).
 */
@Composable
internal fun rememberFlareMediaHost(): FlareMediaHost {
    val context = LocalContext.current.applicationContext
    val host = remember { FlareMediaHost(FlareVoicePlayback { MediaPlayerVoiceEngine(context) }) }
    DisposableEffect(host) { onDispose { host.release() } }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(lifecycle, host) {
        val observer = LifecycleEventObserver { _, event -> if (event == Lifecycle.Event.ON_STOP) host.voice.stop() }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer) }
    }
    LaunchedEffect(host) {
        snapshotFlow { host.voice.phase }.collectLatest { phase ->
            while (phase == FlareVoicePhase.Playing) {
                host.voice.tick()
                delay(VOICE_TICK_MS)
            }
        }
    }
    return host
}

/**
 * The host's full-screen presentation, in its own dialog window over everything: system back and the
 * close control dismiss it, and the preview also closes on a swipe down.
 *
 * The download key follows [stateOf] the message on screen (its id, null outside a list) while the presentation
 * stays open: read here, in the caller's composition, so a download pressed in the viewer turns the key into its
 * progress and then into the folder without closing it.
 */
@Composable
internal fun FlareMediaOverlay(
    host: FlareMediaHost,
    gallery: FlareTimelineGallery? = null,
    stateOf: (String?) -> FlareMediaDownloadState? = { null },
) {
    val presentation = host.presentation ?: return
    Dialog(
        onDismissRequest = host::dismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        FlareEdgeToEdgeDialogWindow()
        when (presentation) {
            is FlareMediaPresentation.Image -> {
                val state = stateOf(presentation.messageId)
                ImagePreview(
                    onCancelSave = state?.onCancel,
                    show = true, imageSrc = presentation.src, onClose = host::dismiss, onDownload = presentation.onDownload,
                    downloading = state?.isDownloading == true, progressPct = state?.progressPct ?: 0,
                    saved = state?.isSaved == true, onReveal = presentation.onReveal,
                    footer = { MediaDownloadFeedback(state, presentation.onDownload) },
                )
            }
            is FlareMediaPresentation.Gallery ->
                ImageGalleryPreview(gallery, presentation, onClose = host::dismiss, stateOf = stateOf)
            is FlareMediaPresentation.Video -> {
                val state = stateOf(presentation.messageId)
                VideoPlayer(
                    onCancelSave = state?.onCancel,
                    show = true, videoSrc = presentation.src, onClose = host::dismiss, onDownload = presentation.onDownload,
                    downloadFeedback = if (mediaDownloadNotice(state, flareStrings()) == null) null else {
                        { MediaDownloadFeedback(state, presentation.onDownload) }
                    },
                    downloading = state?.isDownloading == true, progressPct = state?.progressPct ?: 0,
                    saved = state?.isSaved == true, onReveal = presentation.onReveal,
                )
            }
        }
    }
}
