package com.flare.im.ui

import androidx.activity.ComponentActivity
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.click
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class MessagePointerInteractionTest {
    @get:Rule val compose = createAndroidComposeRule<ComponentActivity>()

    private val strings = FlareStrings()
    private val text = FlareTextContent("A message")
    private val row = FlareMessageData("one", "ann", "Ann", text)

    @OptIn(ExperimentalTestApi::class)
    @Test fun keyboardPickerReturnsToItsRowAndEscapeReturnsToTheMessageWithoutMovingText() {
        val menu = FlareMessageMenu(
            messageMenuActions(FlareMessageActionAvailability(canReply = true), strings),
            onAction = { error(it) }, onReact = { error(it) },
        )
        compose.setContent { MaterialTheme {
            MessageList(messages = listOf(row), currentUserId = "me", messageMenu = { menu })
        } }
        val mode = InstrumentationRegistry.getInstrumentation()
        mode.setInTouchMode(false)
        try {
            compose.waitUntil(timeoutMillis = 5_000) { compose.runOnUiThread { !compose.activity.window.decorView.isInTouchMode } }
            val message = compose.onNodeWithText(text.text)
            val body = compose.onNodeWithText(text.text, useUnmergedTree = true)
            val initial = body.getUnclippedBoundsInRoot()
            message.performSemanticsAction(SemanticsActions.RequestFocus)
            compose.onNodeWithContentDescription(strings.more).assertExists()
            assertEquals(initial, body.getUnclippedBoundsInRoot())
            message.performKeyInput { pressKey(Key.Enter) }
            compose.onNodeWithContentDescription(strings.more).assertDoesNotExist()
            compose.onNodeWithText(strings.messageActionReply).assertIsFocused().performKeyInput { pressKey(Key.DirectionDown) }
            val reactions = compose.onNodeWithText(strings.messageActionReactions)
            reactions.assertIsFocused().performKeyInput { pressKey(Key.Enter) }
            compose.onNodeWithContentDescription(strings.more).assertDoesNotExist()
            compose.onNodeWithContentDescription(flareQuickReactions.first()).assertIsFocused().performKeyInput { pressKey(Key.Escape) }
            reactions.assertIsFocused().performKeyInput { pressKey(Key.Escape) }
            message.assertIsFocused()
            compose.onNodeWithContentDescription(strings.more).assertExists()
            assertEquals(initial, body.getUnclippedBoundsInRoot())
        } finally {
            mode.setInTouchMode(true)
        }
    }

    @Test fun aLongPressOnAReactionOpensTheSheetAndConsumesTheReleaseOnlyForThatGesture() {
        val emoji = flareQuickReactions.first()
        val events = mutableListOf<String>()
        compose.setContent { MaterialTheme {
            MessageList(
                messages = listOf(row.copy(reactions = listOf(ReactionGroup(emoji, 1)))),
                currentUserId = "me",
                onMessageLongPress = { events += it.id },
                onReact = { _, reaction -> events += reaction },
            )
        } }
        val reaction = compose.onNodeWithText(emoji)
        reaction.performTouchInput { longClick() }
        compose.runOnIdle { assertEquals(listOf(row.id), events) }
        reaction.performTouchInput { click() }
        compose.runOnIdle { assertEquals(listOf(row.id, emoji), events) }
    }
}
