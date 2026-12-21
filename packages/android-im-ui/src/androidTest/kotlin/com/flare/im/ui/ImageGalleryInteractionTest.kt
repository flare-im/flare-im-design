package com.flare.im.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performMouseInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.test.rightClick
import androidx.compose.ui.test.swipeLeft
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/**
 * A picture tapped in a timeline opens the timeline's gallery at that picture, which pages with its controls and a swipe
 * and downloads the picture on screen.
 */
class ImageGalleryInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()

    private fun message(id: String, content: FlareMessageContent) =
        FlareMessageData(id = id, senderId = "ann", senderName = "Ann", content = content)

    @Test fun aLongPressTargetsOnlyTheTouchedPictureAndConsumesTheRelease() {
        val presses = mutableListOf<Int?>()
        val album = FlareImageGroupContent(listOf(FlareImageContent("one"), FlareImageContent("two")))
        compose.setContent {
            FlareThemeProvider {
                MessageList(
                    messages = listOf(message("a", album)), currentUserId = "me",
                    onMessageLongPress = { presses += imageIndex },
                )
            }
        }
        for (index in listOf(1, 0)) {
            compose.onNodeWithContentDescription(strings.messageImageGroupItem(index + 1, 2), useUnmergedTree = true)
                .performTouchInput { longClick() }
            compose.onNodeWithContentDescription(strings.imagePreviewClose).assertDoesNotExist()
        }
        compose.runOnIdle { assertEquals(listOf(1, 0), presses) }
    }

    @OptIn(ExperimentalTestApi::class)
    @Test fun secondaryClickOnAnAlbumOpensTheMenuForThatTileOnly() {
        val album = FlareImageGroupContent(listOf(FlareImageContent("one"), FlareImageContent("two")))
        val actions = mutableListOf<Pair<String, Int?>>()
        compose.setContent {
            FlareThemeProvider {
                MessageList(
                    messages = listOf(message("album", album)), currentUserId = "me",
                    onMessageLongPress = { error("unexpected touch menu") },
                    messageMenu = { msg ->
                        val index = imageIndex
                        val entries = messageMenuActions(
                            FlareMessageActionAvailability(canSave = true), strings, content = msg.content, imageIndex = index,
                        )
                        FlareMessageMenu(entries, onAction = { actions += it to index })
                    },
                )
            }
        }
        compose.onNodeWithContentDescription(strings.messageImageGroupItem(2, 2), useUnmergedTree = true)
            .performMouseInput { rightClick() }
        compose.onNodeWithContentDescription(strings.imagePreviewClose).assertDoesNotExist()
        compose.onNodeWithText("${strings.messageActionSave} · 2/2").performClick()
        compose.runOnIdle { assertEquals(listOf("save" to 1), actions) }
    }

    @Test fun anAlbumTileOpensTheTimelineGalleryAtItsPicture() {
        compose.setContent {
            FlareThemeProvider {
                MessageList(
                    messages = listOf(
                        message("m1", FlareImageContent("https://example.invalid/1.jpg")),
                        message("m2", FlareImageGroupContent(listOf(FlareImageContent("https://example.invalid/2.jpg"), FlareImageContent("https://example.invalid/3.jpg")))),
                    ),
                    currentUserId = "me",
                )
            }
        }
        compose.onNodeWithContentDescription(strings.messageImageGroupItem(2, 2)).performClick()
        // The position is read as a sentence ("3 of 3"); the digits on screen carry no semantics of their own.
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(3, 3)).assertExists()
        compose.onNodeWithContentDescription(strings.imagePreviewNext).assertIsNotEnabled()
        compose.onNodeWithContentDescription(strings.imagePreviewPrevious).performClick()
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(2, 3)).assertExists()
    }

    /** The key downloads the picture on screen, with the message it belongs to — whichever picture was tapped. */
    @Test fun theGalleryDownloadsThePictureOnScreenWithTheMessageItBelongsTo() {
        val saved = mutableListOf<String>()
        compose.setContent {
            FlareThemeProvider {
                MessageList(
                    messages = listOf(
                        message("m1", FlareImageContent("https://example.invalid/1.jpg")),
                        message("m2", FlareImageGroupContent(listOf(FlareImageContent("https://example.invalid/2.jpg"), FlareImageContent("https://example.invalid/3.jpg")))),
                    ),
                    currentUserId = "me",
                    onMediaDownload = { message, content -> saved += "${message.id}:${(content as FlareImageContent).url}" },
                )
            }
        }
        compose.onNodeWithContentDescription(strings.messageImageGroupItem(2, 2)).performClick()
        compose.onNodeWithContentDescription(strings.download).performClick()
        compose.onNodeWithContentDescription(strings.imagePreviewPrevious).performClick()
        compose.onNodeWithContentDescription(strings.imagePreviewPrevious).performClick()
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(1, 3)).assertExists()
        compose.onNodeWithContentDescription(strings.download).performClick()
        compose.runOnIdle { assertEquals(listOf("m2:https://example.invalid/3.jpg", "m1:https://example.invalid/1.jpg"), saved) }
    }

    /** A small picture on this device, so the body draws it rather than its failure. */
    private fun localPicture(name: String): java.io.File {
        val file = java.io.File(androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().targetContext.cacheDir, name)
        val bitmap = android.graphics.Bitmap.createBitmap(64, 64, android.graphics.Bitmap.Config.ARGB_8888).apply { eraseColor(android.graphics.Color.BLUE) }
        file.outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
        return file
    }

    /** Outside a timeline a picture opens alone, with the key its body was given — and without one, no key. */
    @Test fun aPictureAloneOffersTheDownloadItsBodyWasGivenAndNoneWithoutOne() {
        val saved = mutableListOf<String>()
        var offered by mutableStateOf(true)
        // A picture that draws: a failed one retries on a tap instead of opening the preview.
        val picture = FlareImageContent("https://example.invalid/solo.jpg", alt = "海边", localPath = localPicture("flare-solo.png").absolutePath)
        compose.setContent {
            FlareThemeProvider {
                MessageContentView(
                    content = picture,
                    onMediaDownload = if (offered) ({ saved += (it as FlareImageContent).url }) else null,
                )
            }
        }
        compose.onNodeWithContentDescription("海边").performClick()
        compose.onNodeWithContentDescription(strings.download).performClick()
        compose.runOnIdle { assertEquals(listOf("https://example.invalid/solo.jpg"), saved) }

        compose.onNodeWithContentDescription(strings.imagePreviewClose).performClick()
        compose.runOnIdle { offered = false }
        compose.onNodeWithContentDescription("海边").performClick()
        compose.onNodeWithContentDescription(strings.imagePreviewClose).assertExists()
        compose.onNodeWithContentDescription(strings.download).assertDoesNotExist()
    }

    @Test fun aSidewaysSwipePages() {
        compose.setContent {
            FlareThemeProvider {
                ImageGalleryPreview(FlareTimelineGallery(pages, download = null), pages.first().selection, onClose = {})
            }
        }
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(1, 2)).assertExists()
        // Across the whole preview, not across the few digits of the position.
        compose.onRoot().performTouchInput { swipeLeft() }
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(2, 2)).assertExists()
    }

    private val pages = flareImageGalleryItems(listOf(
        message("a", FlareImageContent("https://example.invalid/a.jpg")).copy(timeLabel = "08:13"),
        message("b", FlareImageContent("https://example.invalid/b.jpg")).copy(senderName = "Ivy", timeLabel = "09:32"),
    ))

    @OptIn(ExperimentalTestApi::class)
    @Test fun keysAndSwipeChangeThePictureAuthorAndSaveTargetWithoutTimeOrStrip() {
        var show by mutableStateOf(true)
        val saves = mutableListOf<Int>()
        val gallery = FlareTimelineGallery(pages) { saves += pages.indexOf(it) }
        compose.setContent {
            FlareThemeProvider {
                if (show) ImageGalleryPreview(gallery, pages.last().selection, onClose = { show = false })
            }
        }
        fun tile(position: Int) = compose.onNodeWithContentDescription(
            "${strings.imagePreviewOpen} ${strings.imagePreviewPosition(position, pages.size)}",
        )
        tile(2).assertDoesNotExist()
        compose.onNodeWithText("Ivy").assertExists()
        compose.onNodeWithText("09:32").assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.imagePreviewPrevious).performClick()
        compose.onNodeWithText("Ann").assertExists()
        compose.onNodeWithText("08:13").assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.download).performClick()
        compose.onRoot().performKeyInput { pressKey(Key.DirectionRight) }
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(2, pages.size)).assertExists()
        compose.onNodeWithContentDescription(strings.download).performClick()
        compose.runOnIdle { assertEquals(listOf(0, 1), saves) }
        compose.onRoot().performKeyInput { pressKey(Key.DirectionLeft) }
        compose.onNodeWithContentDescription(strings.imagePreviewPosition(1, pages.size)).assertExists()
        compose.onRoot().performKeyInput { pressKey(Key.Escape) }
        compose.onNodeWithContentDescription(strings.imagePreviewClose).assertDoesNotExist()
    }
}
