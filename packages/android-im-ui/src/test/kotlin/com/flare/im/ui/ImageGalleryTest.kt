package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** The shared gallery table (`spec/image-gallery-vectors.json`) and what a tap on a picture presents. */
class ImageGalleryTest {
    @Test fun standaloneAlbumOpensAtTheExactTileAndDoesNotBorrowMessageActions() {
        val images = listOf("content://picker/1", "content://picker/1", "https://example.com/a.jpg")
        val gallery = imageAlbum(images)
        assertEquals(images, gallery.items.map { it.source })
        for ((index, item) in gallery.items.withIndex()) {
            val page = requireNotNull(gallery.page(item.selection))
            assertEquals(index, page.index)
            assertEquals(null, page.onDownload)
            assertEquals(null, page.stateKey)
        }
        assertEquals(emptyList(), imageAlbum(emptyList()).items)
    }

    private fun vectorsFile(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null) {
            val candidate = File(dir, "spec/image-gallery-vectors.json")
            if (candidate.isFile) return candidate
            dir = dir.parentFile
        }
        error("spec/image-gallery-vectors.json not found")
    }

    private fun message(raw: Map<*, *>): FlareMessageData {
        val refs = (raw["images"] as? List<*>).orEmpty().map { it as String }
        val content = when (raw["kind"]) {
            "image" -> FlareImageContent(refs.first())
            "imageGroup" -> FlareImageGroupContent(refs.map { FlareImageContent(it) })
            "sticker" -> FlareStickerContent("https://cdn.example/s.webp")
            "video" -> FlareVideoContent("https://cdn.example/v.mp4")
            else -> FlareTextContent("明天见")
        }
        val lifecycle = if (raw["recalled"] == true) FlareMessageLifecycle(mutation = FlareMessageMutationState.Recalled) else null
        return FlareMessageData(id = raw["id"] as String, senderId = "u", senderName = "U", content = content, lifecycle = lifecycle)
    }

    @Test fun everyCaseBuildsTheGalleryTheTableSays() {
        val cases = (FlareJson.parse(vectorsFile().readText()) as Map<*, *>)["cases"] as List<*>
        assertTrue(cases.size >= 4)
        for (raw in cases) {
            val case = raw as Map<*, *>
            val id = case["id"] as String
            val items = flareImageGalleryItems((case["messages"] as List<*>).map { message(it as Map<*, *>) })
            assertEquals(case["items"], items.map { "${it.messageId}#${it.index}" }, id)
            for (rawOpen in case["opens"] as List<*>) {
                val open = rawOpen as Map<*, *>
                val start = flareImageGalleryStart(items, open["message"] as String, (open["index"] as Double).toInt())
                assertEquals((open["start"] as Double?)?.toInt(), start, "$id ${open["message"]}#${open["index"]}")
            }
        }
    }

    private val timeline = listOf(
        FlareMessageData("m1", "u", "U", FlareImageContent("https://cdn/1.jpg")),
        FlareMessageData("m2", "u", "U", FlareImageGroupContent(listOf(FlareImageContent("https://cdn/2.jpg"), FlareImageContent("", thumbnailUrl = "https://cdn/3t.jpg")))),
    )

    @Test fun aGalleryPageShowsThePicturesLocalCopyWhenTheHostHasOne() {
        val cached = FlareImageContent("https://cdn/4.jpg", thumbnailUrl = "https://cdn/4t.jpg", localPath = "/data/user/0/app/cache/4.jpg")
        val items = flareImageGalleryItems(timeline + FlareMessageData("m3", "ivy", "Ivy", cached))
        assertEquals(listOf("https://cdn/1.jpg", "https://cdn/2.jpg", "https://cdn/3t.jpg", "/data/user/0/app/cache/4.jpg"), items.map { it.source })
        // A picture known only by its local copy still has a page.
        assertEquals(listOf("/c/5.jpg"), flareImageGalleryItems(listOf(FlareMessageData("m5", "ivy", "Ivy", FlareImageContent("", localPath = "/c/5.jpg")))).map { it.source })
    }

    @Test fun aTapInATimelineOpensTheGalleryElseThePictureAlone() {
        val gallery = FlareTimelineGallery(flareImageGalleryItems(timeline), download = null)
        // Each page names its message, so the key follows that message's download state.
        val opened = assertIs<FlareMediaPresentation.Gallery>(flareImagePresentation(gallery, "m2", 1, "https://cdn/3t.jpg"))
        assertEquals(FlareMediaPresentation.Gallery("m2", 1), opened)
        val page = assertNotNull(gallery.page(opened))
        assertEquals(2, page.index)
        assertNull(page.onDownload)
        assertNull(page.onReveal)
        assertEquals(listOf("m1", "m2", "m2"), gallery.items.map { gallery.page(it.selection)?.stateKey })
        assertEquals(listOf("https://cdn/1.jpg", "https://cdn/2.jpg", "https://cdn/3t.jpg"), gallery.items.map { it.source })
        assertEquals(FlareMediaPresentation.Image("https://cdn/x.jpg", messageId = "m2"), flareImagePresentation(null, "m2", 1, "https://cdn/x.jpg"))
        assertEquals(FlareMediaPresentation.Image("https://cdn/x.jpg", messageId = "m9"), flareImagePresentation(gallery, "m9", 0, "https://cdn/x.jpg"))
        assertEquals(FlareMediaPresentation.Image("https://cdn/x.jpg"), flareImagePresentation(gallery, null, 0, "https://cdn/x.jpg"))
    }

    @Test fun thePageKeepsItsOwnAuthorTimeThumbnailAndOriginalAlbumIndex() {
        val photo = FlareImageContent("https://cdn/a.jpg", thumbnailUrl = "https://cdn/a-small.jpg")
        val album = FlareImageGroupContent(listOf(FlareImageContent(""), photo, photo.copy(localPath = "/cache/a.jpg")))
        val gallery = FlareTimelineGallery(flareImageGalleryItems(listOf(
            timeline.first().copy(timeLabel = "08:03"),
            FlareMessageData("m2", "ivy", "Ivy", album, timeLabel = "11:42"),
        )), download = null)
        val opened = assertIs<FlareMediaPresentation.Gallery>(flareImagePresentation(gallery, "m2", 2, "/cache/a.jpg"))
        assertEquals(2, gallery.page(opened)?.index)
        assertEquals(listOf(0, 1, 2), gallery.items.map { it.index })
        assertEquals(listOf("U" to "08:03", "Ivy" to "11:42", "Ivy" to "11:42"), gallery.items.map { it.senderName to it.timeLabel })
        assertEquals(listOf("https://cdn/1.jpg", photo.thumbnailUrl, "/cache/a.jpg"), gallery.items.map { it.thumbnailSource })
        assertEquals(photo.url, gallery.items[1].source)
    }

    @Test fun aRefreshKeepsTheOriginalTileAndRechecksItsOwnerBeforeSaving() {
        val photo = FlareImageContent("https://cdn/repeated.jpg")
        fun album() = FlareImageGroupContent(listOf(photo.copy(), photo.copy()))
        val row = timeline.last().copy(content = album())
        val active = flareImageGalleryItems(listOf(row)).last()
        val refreshed = album()
        val owner = row.copy(content = refreshed)
        val latest = assertNotNull(active.currentPicture(owner))
        assertSame(refreshed.images.last(), latest)
        assertEquals(albumDownloadStateKey(row.id, 1), flareMediaDownloadStateKey(owner, latest))
        val shifted = FlareTimelineGallery(flareImageGalleryItems(listOf(timeline.first(), owner)), download = null)
        assertEquals(2, shifted.page(active.selection)?.index)
        val recalled = row.copy(lifecycle = FlareMessageLifecycle(mutation = FlareMessageMutationState.Recalled))
        val afterRecall = FlareTimelineGallery(flareImageGalleryItems(listOf(timeline.first(), recalled)), download = null)
        assertNull(afterRecall.page(active.selection))
        assertNull(active.currentPicture(recalled))
        assertNull(active.currentPicture(row.copy(id = "different")))
        assertNull(active.currentPicture(row.copy(content = photo)))
        assertNull(active.currentPicture(row.copy(content = FlareImageGroupContent(listOf(photo)))))
        assertNull(active.currentPicture(row.copy(content = FlareImageGroupContent(listOf(photo, photo.copy(url = "other"))))))
    }

    @Test fun theStripExcludesRemovedAndRestrictedPicturesAndRejectsUnsafeThumbnailAddresses() {
        val item = timeline.first()
        val removed = item.copy(lifecycle = FlareMessageLifecycle(mutation = FlareMessageMutationState.Deleted))
        val restricted = listOf(FlareMessageEphemeralState.ReadOnce, FlareMessageEphemeralState.BurnAfterRead, FlareMessageEphemeralState.Expired)
            .map { item.copy(lifecycle = FlareMessageLifecycle(ephemeral = it)) }
        val unsafe = item.copy(content = FlareImageContent("https://cdn/ok.jpg", thumbnailUrl = "javascript:alert(0)"))
        val visible = flareImageGalleryItems(restricted + removed + unsafe).single()
        assertEquals("https://cdn/ok.jpg", visible.source)
        assertNull(visible.thumbnailSource)
    }

    @Test fun arrowKeysChangePageOnceAndStayAtTheEnds() {
        var page = 0
        fun press(key: Key, type: KeyEventType = KeyEventType.KeyDown, rtl: Boolean = false) = imagePreviewKey(
            key, type, pages = true, rtl = rtl, onClose = null,
            onPrevious = if (page > 0) ({ page-- }) else null,
            onNext = if (page < 2) ({ page++ }) else null,
        )
        assertTrue(press(Key.DirectionLeft))
        assertEquals(0, page)
        assertTrue(press(Key.DirectionRight))
        assertTrue(press(Key.DirectionRight, KeyEventType.KeyUp))
        assertEquals(1, page)
        assertTrue(press(Key.DirectionLeft, rtl = true))
        assertTrue(press(Key.DirectionRight))
        assertEquals(2, page)
        assertTrue(press(Key.DirectionLeft))
        assertEquals(1, page)
        assertFalse(press(Key.Tab))
    }

    @Test fun escapeClosesBothSingleImagesAndGalleries() {
        var closed = 0
        fun press(key: Key, pages: Boolean) = imagePreviewKey(
            key, KeyEventType.KeyDown, pages, rtl = false,
            onClose = { closed++ }, onPrevious = { error("unexpected page") }, onNext = { error("unexpected page") },
        )
        assertFalse(press(Key.DirectionRight, pages = false))
        assertFalse(press(Key.DirectionLeft, pages = false))
        assertTrue(press(Key.Escape, pages = false))
        assertTrue(press(Key.Escape, pages = true))
        assertEquals(2, closed)
    }

    /**
     * The download key follows what is on screen: a gallery page downloads its own picture with the message it belongs
     * to — never the tapped body's picture — and a picture alone keeps the key its body was given.
     */
    @Test fun aGalleryPageDownloadsItsOwnPictureAndAPictureAloneItsBodysKey() {
        val saved = mutableListOf<String>()
        val gallery = FlareTimelineGallery(flareImageGalleryItems(timeline)) { saved += "${it.messageId}#${it.index}" }
        val opened = flareImagePresentation(gallery, "m2", 1, "https://cdn/3t.jpg", onDownload = { saved += "body" })
        val selected = assertIs<FlareMediaPresentation.Gallery>(opened)
        assertNotNull(gallery.page(selected)?.onDownload).invoke()
        assertNotNull(gallery.page(gallery.items[0].selection)?.onDownload).invoke()
        assertEquals(listOf("m2#1", "m1#0"), saved)

        val noDownload = FlareTimelineGallery(gallery.items, download = null)
        val silent = flareImagePresentation(noDownload, "m2", 1, "https://cdn/3t.jpg", onDownload = { saved += "body" })
        assertNull(assertNotNull(noDownload.page(assertIs<FlareMediaPresentation.Gallery>(silent))).onDownload)

        saved.clear()
        val alone = assertIs<FlareMediaPresentation.Image>(flareImagePresentation(gallery, "m9", 0, "https://cdn/x.jpg", onDownload = { saved += "body" }))
        assertNotNull(alone.onDownload).invoke()
        assertEquals(listOf("body"), saved)
        assertNull(assertIs<FlareMediaPresentation.Image>(flareImagePresentation(null, "m2", 1, "https://cdn/x.jpg")).onDownload)
    }
}
