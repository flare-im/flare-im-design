package com.flare.im.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.setValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/** The rendered header carries the strings table's words for its default actions, member count. */
class ConversationHeaderLabelInteractionTest {
    @get:Rule val compose = createComposeRule()

    private val s = FlareStrings()

    @Test fun pinBarDrawsThePageLineAcrossTheFullBottomEdge() {
        compose.setContent {
            FlareThemeProvider(colors = FlareColors.Light) {
                PinnedMessageBar(listOf(FlarePinnedMessage(id = "1", summary = "置顶消息")))
            }
        }
        val pixels = compose.onNodeWithText("置顶消息").captureToImage().toPixelMap()
        for (x in listOf(0, pixels.width / 2, pixels.width - 1)) {
            assertEquals(FlareColors.Light.borderPrimary.toArgb(), pixels[x, pixels.height - 1].toArgb())
        }
    }

    private val english = listOf("Search messages", "Start audio call", "Start video call", "Add member", "Share conversation", "Conversation details")

    @Test fun theRenderedHeaderAndItsAddMenuCarryNoEnglishDefaultNames() {
        compose.setContent { MaterialTheme {
            ConversationHeader(identity = ConversationIdentity("g1", "设计评审组", ConversationHeaderKind.Group, memberCount = 8), onAction = {})
        } }
        compose.onNodeWithText(s.conversationHeaderMemberCount(8)).assertIsDisplayed()
        compose.onNodeWithContentDescription(s.conversationHeaderSearch).assertExists()
        english.forEach { compose.onAllNodesWithContentDescription(it).assertCountEquals(0) }
        // Add member and share sit in the add menu on every width.
        compose.onNodeWithContentDescription(s.conversationHeaderAddActions).performClick()
        compose.onNodeWithText(s.conversationHeaderAddMember).assertIsDisplayed()
        compose.onNodeWithText(s.conversationHeaderShare).assertIsDisplayed()
        english.forEach { compose.onAllNodesWithText(it).assertCountEquals(0) }
    }

    @Test fun theConnectionLabelTakesTheSubtitlesPlaceOnceAnOutageLastsTwoSeconds() {
        var status by mutableStateOf(FlareConnectionStatus(FlareConnectionPhase.Online))
        compose.setContent { MaterialTheme {
            ConversationHeader(identity = ConversationIdentity("g1", "设计评审组", ConversationHeaderKind.Group, memberCount = 8), connection = status)
        } }
        compose.onNodeWithText(s.conversationHeaderMemberCount(8)).assertIsDisplayed()
        status = FlareConnectionStatus(FlareConnectionPhase.Connecting)
        compose.waitUntil(4_000) { compose.onAllNodesWithText(s.connectionConnecting).fetchSemanticsNodes().isNotEmpty() }
        compose.onAllNodesWithText(s.conversationHeaderMemberCount(8)).assertCountEquals(0)
        compose.onNodeWithText("设计评审组").assertIsDisplayed()
    }

    @Test fun aDirectHeaderShowsTheTitleWithoutPresence() {
        compose.setContent { MaterialTheme {
            ConversationHeader(identity = ConversationIdentity("u1", "陈默"), onAction = {})
        } }
        compose.onNodeWithText("陈默").assertIsDisplayed()
        compose.onAllNodesWithText(s.presenceBusy).assertCountEquals(0)
        compose.onAllNodesWithText("Busy").assertCountEquals(0)
    }
}
