package com.flare.im.ui

import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class EmojiStickerRuntimeCatalogTest {
    @AfterTest
    fun clearRuntimeCatalog() {
        FlareEmojiStickerCatalog.clearRegisteredEmojiAssets()
        FlareEmojiStickerCatalog.clearRegisteredStickerPacks()
    }

    @Test
    fun runtimeEmojiKeepsAnimationAndStaticPreviewSeparate() {
        val preview = byteArrayOf(1, 2, 3)
        FlareEmojiStickerCatalog.registerEmojiAssets(
            listOf(
                FlareEmojiAssetRegistration(
                    key = "user_wave",
                    animatedUri = "https://cdn.example/user-wave.webp",
                    staticPreviewBytes = preview,
                    labels = mapOf("en" to "User wave", "zh-Hans" to "用户挥手"),
                ),
            ),
        )

        assertTrue(FlareEmojiStickerCatalog.hasEmojiKey("user_wave"))
        assertEquals("https://cdn.example/user-wave.webp", FlareEmojiStickerCatalog.emojiAssetUri("user_wave"))
        assertContentEquals(preview, FlareEmojiStickerCatalog.emojiStaticPreviewBytes("user_wave"))
        assertEquals("用户挥手", FlareEmojiStickerCatalog.emojiLabel("user_wave", "zh-CN"))
        assertEquals("user_wave", flareLoneEmojiPackKey(" [user_wave] "))
        assertFalse(preview === FlareEmojiStickerCatalog.emojiStaticPreviewBytes("user_wave"))
    }

    @Test
    fun runtimeStickerPackIsMergedUsingProtocolIds() {
        FlareEmojiStickerCatalog.registerStickerPacks(
            listOf(
                FlareStickerPackRegistration(
                    id = "my_pack",
                    title = "My Pack",
                    stickers = listOf(
                        FlareStickerAssetRegistration(
                            stickerId = "party",
                            uri = "file:///tmp/party.webp",
                            staticPreviewBytes = byteArrayOf(9),
                        ),
                    ),
                ),
            ),
        )

        assertEquals(listOf("party"), FlareEmojiStickerCatalog.stickerPacks.single { it.id == "my_pack" }.stickerIds)
        assertEquals("file:///tmp/party.webp", FlareEmojiStickerCatalog.stickerAssetUri("party", "my_pack"))
        assertContentEquals(byteArrayOf(9), FlareEmojiStickerCatalog.stickerStaticPreviewBytes("party", "my_pack"))
    }

    @Test
    fun unknownStickerSizeReservesTheStandardPackEmojiBox() {
        val placeholder = DpSize(120.dp, 120.dp)
        assertEquals(placeholder, stickerMessageSize())
        assertEquals(placeholder, stickerMessageSize(80, null))
        assertEquals(placeholder, stickerMessageSize(0, 80))
        assertEquals(placeholder, stickerMessageSize(-1, -1))
    }

    @Test
    fun packEmojiAndStickersUseHalfTheirPixelsCappedAt160Dp() {
        assertEquals(DpSize(120.dp, 120.dp), stickerMessageSize(240, 240))
        assertEquals(DpSize(99.dp, 76.5.dp), stickerMessageSize(198, 153))
        assertEquals(DpSize(24.dp, 48.dp), stickerMessageSize(48, 96))
        assertEquals(DpSize(160.dp, 90.dp), stickerMessageSize(480, 270))
        assertEquals(DpSize(80.dp, 160.dp), stickerMessageSize(256, 512))
    }

    @Test
    fun aStickerMessageReadsItsAnimationFirstThenItsAddress() {
        assertEquals(
            listOf("file:///android_asset/emoji-sticker/stickers/default/wave.webp", "https://cdn.example/wave.gif"),
            flareStickerSources("wave", "gifs", " https://cdn.example/wave.gif "),
        )
        FlareEmojiStickerCatalog.registerStickerPacks(
            listOf(FlareStickerPackRegistration("my_pack", "My Pack", listOf(FlareStickerAssetRegistration("party", "https://cdn.example/party.webp")))),
        )
        assertEquals(listOf("https://cdn.example/party.webp"), flareStickerSources("party", "my_pack", "https://cdn.example/party.webp"))
        // Nothing from the message becomes a path out of the assets, and only a web address is fetched.
        assertEquals(emptyList(), flareStickerSources("../../secret", null, "file:///data/data/app/secret"))
        assertEquals(emptyList(), flareStickerSources("wave", "../x", null))
        assertEquals(listOf("https://cdn.example/a.gif"), flareStickerSources("", null, "https://cdn.example/a.gif"))
    }
}
