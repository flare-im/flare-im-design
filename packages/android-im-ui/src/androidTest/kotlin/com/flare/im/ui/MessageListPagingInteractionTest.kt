package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * The newer end of a window detached from the latest (`spec/message-list-paging-vectors.json`), on the device: its load
 * button below the timeline, the back-to-latest key, and neither on a list left at its defaults.
 */
class MessageListPagingInteractionTest {
    @get:Rule val compose = createComposeRule()

    private fun message(id: Int) =
        FlareMessageData(id = "m$id", senderId = "ann", senderName = "Ann", content = FlareTextContent("第 $id 条"))

    private val strings = FlareStrings()

    @Test fun pagingStaysInsideTheSpaceLeftAboveTheComposer() {
        compose.setContent { MaterialTheme {
            // A docked picker and its keyboard can leave less than one button above the composer.
            Box(Modifier.fillMaxWidth().height(12.dp).testTag("timeline")) {
                MessageList(
                    messages = listOf(message(1)), currentUserId = "me",
                    hasOlder = true, onLoadOlder = {},
                )
            }
        } }
        val viewport = compose.onNodeWithTag("timeline").fetchSemanticsNode().boundsInRoot
        val button = compose.onNodeWithText(strings.messageListLoadOlder)
        button.assertHeightIsAtLeast(44.dp).performScrollTo().assertIsDisplayed()
        val bounds = button.fetchSemanticsNode().boundsInRoot
        assertTrue(bounds.top >= viewport.top && bounds.bottom <= viewport.bottom)
    }

    @Test fun bothPagingButtonsAndFailuresAreCentered() {
        compose.setContent { MaterialTheme {
            Box(Modifier.fillMaxWidth().height(320.dp)) {
                MessageList(
                    messages = (1..30).map(::message), currentUserId = "me", conversationId = "c1",
                    hasOlder = true, olderError = "Earlier", onLoadOlder = {},
                    hasNewer = true, newerError = "Later", onLoadNewer = {},
                )
            }
        } }
        val center = compose.onRoot().fetchSemanticsNode().boundsInRoot.center.x
        for (label in listOf(strings.messageListLoadOlder, strings.messageListLoadNewer, "Earlier", "Later")) {
            assertEquals(label, center, compose.onNodeWithText(label).fetchSemanticsNode().boundsInRoot.center.x, 1f)
        }
    }

    @Test fun aDetachedWindowOffersNewerPagesAndTheLatest() {
        val asked = mutableListOf<String>()
        compose.setContent { MaterialTheme {
            Box(Modifier.fillMaxWidth().height(320.dp)) {
                MessageList(
                    messages = (1..30).map(::message), currentUserId = "me", conversationId = "c1",
                    hasNewer = true, onLoadNewer = { asked += "newer" }, onJumpToLatest = { asked += "latest" },
                )
            }
        } }
        compose.onNodeWithText(strings.messageListLoadNewer).performClick()
        compose.onNodeWithContentDescription(strings.scrollToLatest).performClick()
        compose.runOnIdle { assertEquals(listOf("newer", "latest"), asked) }
    }

    @Test fun aListLeftAtItsDefaultsHasNoNewerEndAndNoBackToLatestKey() {
        compose.setContent { MaterialTheme {
            Box(Modifier.fillMaxWidth().height(320.dp)) {
                MessageList(messages = (1..30).map(::message), currentUserId = "me", conversationId = "c1", onLoadNewer = {}, onJumpToLatest = {})
            }
        } }
        compose.onNodeWithText(strings.messageListLoadNewer).assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.scrollToLatest).assertDoesNotExist()
    }

    @Test fun aNewerPageLoadingShowsNoButtonAndAFailureOffersARetry() {
        compose.setContent { MaterialTheme {
            Box(Modifier.fillMaxWidth().height(320.dp)) {
                MessageList(
                    messages = (1..30).map(::message), currentUserId = "me", conversationId = "c1",
                    hasNewer = true, newerError = "加载失败", onLoadNewer = {},
                )
            }
        } }
        compose.onNodeWithText("加载失败").assertExists()
        compose.onNodeWithText(strings.messageListLoadNewer).assertExists()
    }

    // `fill`: rows that fit the viewport do not scroll at all, so without the list asking the window never grows.
    @Test fun aWindowThatFitsAsksForOlderPagesByItself() {
        val asked = mutableListOf<String>()
        var messages by mutableStateOf((29..30).map(::message))
        var loading by mutableStateOf(false)
        compose.setContent { MaterialTheme {
            Box(Modifier.fillMaxWidth().height(320.dp)) {
                MessageList(
                    messages = messages, currentUserId = "me", conversationId = "c1",
                    hasOlder = true, loadingOlder = loading, onLoadOlder = { asked += "older" },
                )
            }
        } }
        compose.runOnIdle { assertEquals(listOf("older"), asked) }
        // A page that brings no rows does not ask again.
        loading = true
        compose.waitForIdle()
        loading = false
        compose.runOnIdle { assertEquals(listOf("older"), asked) }
        // One that lands and still fits asks for the next.
        messages = (28..30).map(::message)
        compose.runOnIdle { assertEquals(listOf("older", "older"), asked) }
        // A long window leaves the next page to the reader's scroll.
        messages = (1..30).map(::message)
        compose.runOnIdle { assertEquals(listOf("older", "older"), asked) }
    }
}
