package com.flare.im.ui

import coil.memory.MemoryCache
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** How a message picture loads: `spec/image-frame-vectors.json`, `spec/blurhash-vectors.json`, retention, prefetch, 「原图」. */
class ImageLoadingTest {
    @Test fun framesFollowTheSharedTable() {
        for (case in SpecTables.table("image-frame-vectors.json").items("cases")) {
            val got = flareImageFrameHeight(
                (case["frameWidth"] as Number).toDouble(),
                (case["width"] as Number?)?.toDouble(),
                (case["height"] as Number?)?.toDouble(),
            )
            val want = (case["frameHeight"] as Number).toDouble()
            assertTrue(abs(got - want) < 0.01, "${case.str("id")}: $got != $want")
        }
    }

    @Test fun blurhashDecodesLikeTheOtherKits() {
        val table = SpecTables.table("blurhash-vectors.json")
        for (case in table.items("cases")) {
            val width = case.int("width")!!
            val height = case.int("height")!!
            val pixels = assertNotNull(flareDecodeBlurhash(case.str("hash")!!, width, height), case.str("id"))
            val want = (case["pixels"] as List<*>).map { (it as Number).toInt() }
            assertEquals(want.size, pixels.size * 3, case.str("id"))
            pixels.forEachIndexed { at, argb ->
                assertEquals(0xFF, argb ushr 24, case.str("id"))
                listOf(argb shr 16 and 255, argb shr 8 and 255, argb and 255).forEachIndexed { channel, value ->
                    assertTrue(abs(value - want[at * 3 + channel]) <= 1, "${case.str("id")} pixel $at channel $channel: $value")
                }
            }
        }
        for (case in table.items("invalid")) assertNull(flareDecodeBlurhash(case.str("hash")!!, 4, 3), case.str("id"))
    }

    @Test fun aPlaceholderIsDecodedOncePerHashAndAnInvalidOneIsRemembered() {
        val made = mutableListOf<String>()
        val memo = FlareBlurhashMemo(2) { hash -> made += hash; flareDecodeBlurhash(hash, 4, 3) }
        val hash = "LEHV6nWB2yk8pyo0adR*.7kCMdnj"
        val first = memo[hash]
        assertTrue(first === memo[hash])
        assertNull(memo["LEHV6"])
        assertNull(memo["LEHV6"])
        assertEquals(listOf(hash, "LEHV6"), made)
        memo["00Rl@V"]
        memo[hash]
        assertEquals(listOf(hash, "LEHV6", "00Rl@V", hash), made, "past the limit the least recent is decoded again")
    }

    @Test fun aNewSourceStartsFromTheLastFrameDrawn() {
        val retained = FlarePictureRetention()
        assertNull(retained.key, "nothing drawn yet: the blurhash shows")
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

    @Test fun theGalleryPrefetchesExactlyTheNeighbours() {
        assertEquals(listOf(1, 3), flareGalleryPrefetch(5, 2))
        assertEquals(listOf(1), flareGalleryPrefetch(5, 0))
        assertEquals(listOf(3), flareGalleryPrefetch(5, 4))
        assertEquals(emptyList(), flareGalleryPrefetch(1, 0))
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
