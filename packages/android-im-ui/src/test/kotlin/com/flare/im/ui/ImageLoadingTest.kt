package com.flare.im.ui

import coil.memory.MemoryCache
import java.util.Base64
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** How a message picture loads: `spec/image-frame-vectors.json`, the core placeholder, retention, gallery reporting, 「原图」. */
class ImageLoadingTest {
    @Test fun framesFollowTheSharedTable() {
        for (case in SpecTables.table("image-frame-vectors.json").items("cases")) {
            val got = flareImageFrameSize(
                (case["maxWidth"] as Number).toDouble(),
                (case["width"] as Number?)?.toDouble(),
                (case["height"] as Number?)?.toDouble(),
            )
            val wantWidth = (case["frameWidth"] as Number).toDouble()
            val wantHeight = (case["frameHeight"] as Number).toDouble()
            val wantTallCropped = case["tallCropped"] as Boolean
            assertTrue(abs(got.width - wantWidth) < 0.01, "${case.str("id")} width: ${got.width} != $wantWidth")
            assertTrue(abs(got.height - wantHeight) < 0.01, "${case.str("id")} height: ${got.height} != $wantHeight")
            assertEquals(wantTallCropped, got.tallCropped, "${case.str("id")} tallCropped")
        }
    }

    @Test fun theCorePlaceholderIsReadOnlyFromAnImageDataUrl() {
        val bytes = byteArrayOf(0x42, 0x4d, 1, 2, 3)
        val url = "data:image/bmp;base64," + Base64.getEncoder().encodeToString(bytes)
        assertContentEquals(bytes, flarePlaceholderBytes(url))
        assertNull(flarePlaceholderBytes("data:text/plain;base64,QUJD"), "not an image")
        assertNull(flarePlaceholderBytes("data:image/bmp,QUJD"), "not base64")
        assertNull(flarePlaceholderBytes("data:image/bmp;base64,***"), "malformed")
        assertNull(flarePlaceholderBytes("data:image/bmp;base64,"), "empty")
        assertNull(flarePlaceholderBytes("https://cdn/p.bmp"))
    }

    @Test fun aPlaceholderIsDecodedOncePerDataUrlAndAFailedOneIsRemembered() {
        val made = mutableListOf<String>()
        val memo = FlareBoundedMemo(2) { url -> made += url; flarePlaceholderBytes(url) }
        val a = "data:image/bmp;base64,Qk0B"
        val first = memo[a]
        assertTrue(first != null && first === memo[a])
        assertNull(memo["data:image/bmp;base64,***"])
        assertNull(memo["data:image/bmp;base64,***"])
        assertEquals(listOf(a, "data:image/bmp;base64,***"), made)
        memo["data:image/bmp;base64,Qk0C"]
        memo[a]
        assertEquals(listOf(a, "data:image/bmp;base64,***", "data:image/bmp;base64,Qk0C", a), made, "past the limit the least recent is decoded again")
    }

    @Test fun aNewSourceStartsFromTheLastFrameDrawn() {
        val retained = FlarePictureRetention()
        assertNull(retained.key, "nothing drawn yet: the placeholder shows")
        val first = MemoryCache.Key("https://cdn/thumb.jpg")
        retained.shown(first)
        retained.shown(null)
        assertEquals(first, retained.key, "a result kept out of the memory cache leaves the old frame")
        val local = MemoryCache.Key("/cache/thumb.jpg")
        retained.shown(local)
        assertEquals(local, retained.key)
    }

    @Test fun theBubblePrefersTheThumbnailAndTheGalleryTheFullSizeLocalCopiesFirst() {
        val image = FlareImageContent(
            url = "https://cdn/full.jpg", thumbnailUrl = "https://cdn/thumb.jpg",
            localPath = "/cache/full.jpg", thumbnailLocalPath = "/cache/thumb.jpg",
        )
        assertEquals(FlarePictureSource("/cache/thumb.jpg", local = true), flarePictureSource(image))
        assertEquals(FlarePictureSource("/cache/full.jpg", local = true), flarePictureSource(image, preferThumbnail = false))
        val remote = image.copy(localPath = null, thumbnailLocalPath = " ")
        assertEquals(FlarePictureSource("https://cdn/thumb.jpg", local = false), flarePictureSource(remote))
        assertEquals(FlarePictureSource("https://cdn/full.jpg", local = false), flarePictureSource(remote, preferThumbnail = false))
        val thumbOnDevice = FlareImageContent(url = "", thumbnailUrl = "https://cdn/thumb.jpg", thumbnailLocalPath = "/cache/thumb.jpg")
        assertEquals(FlarePictureSource("/cache/thumb.jpg", local = true), flarePictureSource(thumbOnDevice, preferThumbnail = false))
        val item = FlareImageGalleryItem("m1", 0, image)
        assertEquals("/cache/full.jpg", item.source)
        assertEquals("/cache/thumb.jpg", item.thumbnailSource)
    }

    @Test fun theGalleryReportsTheItemItShowsOnOpenAndOnEachPageChange() {
        val items = listOf(
            FlareImageGalleryItem("m1", 0, FlareImageContent("https://cdn/1.jpg")),
            FlareImageGalleryItem("m2", 0, FlareImageContent("https://cdn/2.jpg")),
            FlareImageGalleryItem("m2", 1, FlareImageContent("https://cdn/3.jpg")),
        )
        val shown = mutableListOf<Pair<String, Int>>()
        val gallery = FlareTimelineGallery(items, download = null, show = { id, index -> shown += id to index })
        val reporter = FlareGalleryShowReporter()
        for (at in listOf(1, 1, 2, 2, 1)) reporter.show(items[at], gallery.show)
        assertEquals(listOf("m2" to 0, "m2" to 1, "m2" to 0), shown, "opened, paged, paged back; a recomposition on the same item says nothing")
        FlareGalleryShowReporter().show(items[0], imageAlbum(listOf("content://a")).show)
    }

    @Test fun originalIsOfferedForImagesOnlyWhenTheHostTakesIt() {
        val strings = FlareStrings()
        val row = assertNotNull(composerOriginalItem(FlareMediaKind.Image, original = false, locked = false, available = true, strings))
        assertEquals(SpecTables.copy("composerOriginalImage", "zh"), row.label)
        assertEquals(FlareSettingKind.Toggle, row.kind)
        assertEquals(false, row.value, "off by default")
        assertEquals(true, composerOriginalItem(FlareMediaKind.Image, true, false, true, strings)?.value)
        assertEquals(true, composerOriginalItem(FlareMediaKind.Image, false, locked = true, available = true, strings)?.disabled)
        assertNull(composerOriginalItem(FlareMediaKind.Image, false, false, available = false, strings))
        assertNull(composerOriginalItem(FlareMediaKind.Video, false, false, true, strings))
        assertNull(composerOriginalItem(FlareMediaKind.File, false, false, true, strings))
    }
}
