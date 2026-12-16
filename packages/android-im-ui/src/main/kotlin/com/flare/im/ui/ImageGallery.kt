package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.staticCompositionLocalOf

/** A single album outside a conversation, e.g. a draft or a post. Keep equal sources as distinct pages. */
internal fun imageAlbum(images: List<String>) = FlareTimelineGallery(
    items = images.mapIndexed { index, src -> FlareImageGalleryItem("", index, FlareImageContent(src)) },
    stateKey = { null },
    download = null,
)

/**
 * Open local paths, picker URIs or web images in a full-screen gallery starting at [initialIndex].
 * Supply a snapshot of the ordered images and clear the selection in [onClose].
 */
@Composable
fun ImageGallery(images: List<String>, initialIndex: Int, onClose: () -> Unit) {
    val gallery = remember(images) { imageAlbum(images) }
    val initial = gallery.items.getOrNull(initialIndex)
    if (initial == null) {
        LaunchedEffect(Unit) { onClose() }
        return
    }
    Dialog(
        onDismissRequest = onClose,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        FlareEdgeToEdgeDialogWindow()
        ImageGalleryPreview(gallery, initial.selection, onClose)
    }
}

/** Prefer the actual tile when pictures look alike. A detached ambiguous selection cannot be saved. */
fun FlareImageGroupContent.indexOfPicture(picked: FlareImageContent): Int? {
    val exact = images.indexOfFirst { it === picked }
    if (exact >= 0) return exact.takeIf { it == images.indexOfLast { image -> image === picked } }
    return images.indexOf(picked).takeIf { it >= 0 && it == images.lastIndexOf(picked) }
}

internal fun albumDownloadStateKey(messageId: String, index: Int) = "${messageId}#image:$index"

/** Download state for one item, including each picture in an album. */
fun flareMediaDownloadStateKey(message: FlareMessageData, picked: FlareMessageContent): String? {
    if (!message.canShowMedia) return null
    val album = message.content as? FlareImageGroupContent
    if (album != null) {
        val index = (picked as? FlareImageContent)?.let(album::indexOfPicture) ?: return null
        return albumDownloadStateKey(message.id, index)
    }
    if (picked != message.content) return null
    return when (picked) {
        is FlareImageContent, is FlareVideoContent, is FlareFileContent, is FlareAudioContent -> message.id
        else -> null
    }
}

/*
 * A conversation's image gallery: the pictures a full-screen preview opened from a timeline pages through. The rule
 * is shared with the other three kits (`spec/image-gallery-vectors.json`).
 */

/** A gallery page retains its original album index and the display labels of its own message. */
data class FlareImageGalleryItem(
    val messageId: String,
    val index: Int,
    val image: FlareImageContent,
    val senderName: String = "",
    val timeLabel: String = "",
) {
    /** The address the preview loads: the picture's local copy, else the full-size image, else its thumbnail ([flarePictureSource]). */
    val source: String get() = flarePictureSource(image, preferThumbnail = false).src

    /** The strip follows the same local-copy preference and URL policy as the image body. */
    internal val thumbnailSource: String? get() = flarePlayableMediaUrl(flarePictureSource(image).src)

    internal fun fileName(state: FlareMediaDownloadState?): String? =
        state?.takeIf { it.isSaved }?.fileName?.takeIf { it.isNotBlank() }
            ?: image.localPath?.takeIf { it.startsWith("/") }?.substringAfterLast('/')?.takeIf { it.isNotBlank() }

    internal val selection: FlareMediaPresentation.Gallery get() = FlareMediaPresentation.Gallery(messageId, index)

    /** Recover this tile from the latest row before handing anything to the host, including equal-looking photos. */
    internal fun currentPicture(owner: FlareMessageData): FlareImageContent? {
        if (owner.id != messageId || !owner.canShowMedia) return null
        val current = when (val content = owner.content) {
            is FlareImageContent -> content.takeIf { index == 0 }
            is FlareImageGroupContent -> content.images.getOrNull(index)
            else -> null
        }
        return current?.takeIf { it == image }
    }
}

internal val FlareMessageData.canShowMedia: Boolean
    get() = !isSystem && !isRecalled && !isDeleted && (lifecycle?.ephemeral ?: FlareMessageEphemeralState.None) == FlareMessageEphemeralState.None

/**
 * Every picture of every image and album message in [messages] (timeline order, oldest first), skipping removed
 * messages and pictures with nothing to load.
 */
fun flareImageGalleryItems(messages: List<FlareMessageData>): List<FlareImageGalleryItem> = buildList {
    for (message in messages) {
        if (!message.canShowMedia) continue
        val images = when (val content = message.content) {
            is FlareImageContent -> listOf(content)
            is FlareImageGroupContent -> content.images
            else -> emptyList()
        }
        images.forEachIndexed { index, image ->
            val item = FlareImageGalleryItem(message.id, index, image, message.senderName, message.timeLabel)
            if (item.source.isNotBlank()) add(item)
        }
    }
}

/** Where a gallery of [items] starts for a tap on the picture at [index] of message [messageId]; null when it is not in it. */
fun flareImageGalleryStart(items: List<FlareImageGalleryItem>, messageId: String, index: Int): Int? =
    items.indexOfFirst { it.messageId == messageId && it.index == index }.takeIf { it >= 0 }

/**
 * The gallery of a [MessageList]: its pictures, and [download] — the list's `onMediaDownload` for one picture, with
 * the message it belongs to — or null when the host offers no download; [reveal] is the list's `onMediaReveal` the
 * same way, for a picture that is saved.
 */
internal class FlareTimelineGallery(
    val items: List<FlareImageGalleryItem>,
    private val reveal: ((FlareImageGalleryItem) -> Unit)? = null,
    private val stateKey: (FlareImageGalleryItem) -> String? = { it.messageId },
    val retry: (suspend (FlareImageGalleryItem) -> FlareImageContent?)? = null,
    /** The list's `onGalleryShow`: the item the gallery opens on and each item it pages to. */
    val show: ((messageId: String, index: Int) -> Unit)? = null,
    private val download: ((FlareImageGalleryItem) -> Unit)?,
) {
    /** Resolve the original message and tile again after every timeline change. Never fall through to a neighbour. */
    fun page(selection: FlareMediaPresentation.Gallery): GalleryPage? {
        val index = flareImageGalleryStart(items, selection.messageId, selection.index) ?: return null
        val item = items[index]
        return GalleryPage(
            index, item, stateKey(item),
            onDownload = download?.let { save -> { save(item) } },
            onReveal = if (download == null) null else reveal?.let { show -> { show(item) } },
        )
    }
}

/** Reports each item the gallery comes to show, once until it shows another ([MessageList] `onGalleryShow`). */
internal class FlareGalleryShowReporter {
    private var last: Pair<String, Int>? = null

    fun show(item: FlareImageGalleryItem, report: ((messageId: String, index: Int) -> Unit)?) {
        val shown = item.messageId to item.index
        if (shown == last) return
        last = shown
        report?.invoke(item.messageId, item.index)
    }
}

internal data class GalleryPage(
    val index: Int,
    val item: FlareImageGalleryItem,
    val stateKey: String?,
    val onDownload: (() -> Unit)?,
    val onReveal: (() -> Unit)?,
)

/** The gallery of the enclosing [MessageList]; null outside one. */
internal val LocalFlareImageGallery = staticCompositionLocalOf<FlareTimelineGallery?> { null }

/** Look up the live row when a control is pressed, even if its old and new image objects compare equal. */
@Composable
internal fun rememberTimelineGallery(
    messages: List<FlareMessageData>,
    onDownload: ((FlareMessageData, FlareMessageContent) -> Unit)?,
    onReveal: ((FlareMessageData, FlareMessageContent) -> Unit)?,
    onRetry: (suspend (FlareImageGalleryItem) -> FlareImageContent?)?,
    onShow: ((messageId: String, index: Int) -> Unit)? = null,
): FlareTimelineGallery {
    val pictures = remember(messages) { flareImageGalleryItems(messages) }
    val current by rememberUpdatedState(messages)
    val download by rememberUpdatedState(onDownload)
    val reveal by rememberUpdatedState(onReveal)
    val retry by rememberUpdatedState(onRetry)
    val show by rememberUpdatedState(onShow)
    return remember(pictures, onDownload != null, onReveal != null, onRetry != null, onShow != null) {
        fun <T> withPicture(item: FlareImageGalleryItem, use: (FlareMessageData, FlareImageContent) -> T): T? {
            val owner = current.firstOrNull { it.id == item.messageId } ?: return null
            val picture = item.currentPicture(owner) ?: return null
            return use(owner, picture)
        }
        FlareTimelineGallery(
            pictures,
            retry = if (onRetry == null) null else ({ item -> retry?.invoke(item) }),
            reveal = if (onReveal == null) null else ({ item ->
                withPicture(item) { owner, picture -> reveal?.invoke(owner, picture) }
            }),
            download = if (onDownload == null) null else ({ item ->
                withPicture(item) { owner, picture -> download?.invoke(owner, picture) }
            }),
            stateKey = { item -> withPicture(item, ::flareMediaDownloadStateKey) },
            show = if (onShow == null) null else ({ messageId, index -> show?.invoke(messageId, index) }),
        )
    }
}

/**
 * What a tap on a picture opens: the timeline's gallery starting at it when the picture is in [gallery], each page
 * downloaded and shown in its folder through the gallery's own download and reveal, its key following the page's
 * message; else the picture alone ([fallback], its own address) of message [messageId], downloaded through
 * [onDownload] and shown through [onReveal] — the body's keys, which a gallery does not use.
 */
internal fun flareImagePresentation(
    gallery: FlareTimelineGallery?,
    messageId: String?,
    index: Int,
    fallback: String,
    onDownload: (() -> Unit)? = null,
    onReveal: (() -> Unit)? = null,
): FlareMediaPresentation {
    val alone = FlareMediaPresentation.Image(fallback, onDownload, messageId, onReveal)
    if (gallery == null || messageId == null) return alone
    val start = flareImageGalleryStart(gallery.items, messageId, index) ?: return alone
    return gallery.items[start].selection
}
