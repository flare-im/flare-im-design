package com.flare.im.ui

import android.view.View
import android.widget.EditText
import androidx.compose.foundation.layout.heightIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class ComposerEmojiInsertionInteractionTest {
    @get:Rule val compose = createComposeRule()

    @Test fun replacingTheSameTokenCollapsesSelectionAndOnlyReopeningPublishesRecents() {
        val strings = FlareStrings {
            emojiAll = "Full catalog"
            emojiSearchResults = "Matching emoji"
        }
        val key = "smiling_face"
        val token = "[$key]"
        val draft = mutableStateOf(token)
        val recent = mutableStateOf(emptyList<String>())
        val insertions = mutableListOf<String>()
        lateinit var host: View
        lateinit var locale: String
        compose.setContent {
            host = LocalView.current
            locale = LocalConfiguration.current.locales[0].toLanguageTag()
            CompositionLocalProvider(
                LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile,
                LocalFlareStrings provides strings,
            ) {
                MaterialTheme {
                    Composer(
                        value = draft.value, onValueChange = { draft.value = it },
                        emojiRecents = FlareEmojiRecents(recent.value) {
                            insertions += it
                            recent.value = flareRecordEmojiUse(recent.value, it)
                        },
                    )
                }
            }
        }
        val input = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        input.performSemanticsAction(SemanticsActions.RequestFocus)
        val editor = compose.runOnIdle { (host.findFocus() as EditText).apply { selectAll() } }
        val emoji = compose.onNode(hasContentDescription(strings.composerEmoji) and isToggleable())
        emoji.performClick()
        compose.waitUntil(5_000) {
            val label = FlareEmojiStickerCatalog.emojiLabel(key, locale)
            compose.onAllNodes(hasContentDescription(label)).fetchSemanticsNodes().isNotEmpty()
        }
        compose.onNodeWithText(strings.emojiAll).assertExists()
        val cell = compose.onNodeWithContentDescription(FlareEmojiStickerCatalog.emojiLabel(key, locale))
        cell.performClick()
        compose.runOnIdle {
            assertEquals(token, draft.value)
            assertEquals(token.length, editor.selectionStart)
            assertEquals(token.length, editor.selectionEnd)
        }
        cell.performClick()
        compose.onNodeWithText(strings.emojiRecent).assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(token + token, draft.value)
            assertEquals(listOf(key, key), insertions)
        }
        emoji.performClick()
        emoji.performClick()
        assertSearchHeadings(strings, key)
        compose.onNodeWithContentDescription(strings.sticker).performClick()
        compose.onNodeWithText(strings.stickerTapToSend).assertExists()
        compose.runOnIdle { assertEquals(token + token, draft.value) }
    }

    private fun assertSearchHeadings(strings: FlareStrings, key: String) {
        compose.onNodeWithText(strings.emojiRecent).assertExists()
        val search = compose.onNodeWithContentDescription(strings.searchEmoji)
        search.performTextInput(key)
        compose.onNodeWithText(strings.emojiSearchResults).assertExists()
        compose.onNodeWithText(strings.emojiAll).assertDoesNotExist()
        compose.onNodeWithText(strings.emojiRecent).assertDoesNotExist()
        search.performTextInput("_no_such_emoji")
        compose.onNodeWithText(strings.noMatchingEmoji).assertExists()
        compose.onNodeWithContentDescription(strings.clear).performClick()
        compose.onNodeWithText(strings.emojiRecent).assertExists()
        compose.onNodeWithText(strings.emojiAll).assertExists()
    }

    @Test fun phonePanelUsesTheSharedHeightAndShrinksToTheSpaceLeftBelowTheTools() {
        val limit = mutableStateOf(Dp.Infinity)
        lateinit var density: Density
        compose.setContent {
            density = Density(LocalDensity.current.density / 2)
            CompositionLocalProvider(
                LocalDensity provides density,
                LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile,
            ) {
                MaterialTheme {
                    Composer(modifier = Modifier.heightIn(max = limit.value).testTag("composer"))
                }
            }
        }
        fun height() = compose.onNodeWithTag("composer").fetchSemanticsNode().size.height
        val closed = height()
        val panel = with(density) { FlareSizes.componentEmojiPanelHeight.roundToPx() }
        compose.onNode(hasContentDescription(FlareStrings().composerEmoji) and isToggleable()).performClick()
        assertEquals(closed + panel, height())
        compose.runOnIdle { limit.value = with(density) { (closed + panel / 2).toDp() } }
        assertEquals(closed + panel / 2, height())
    }
}
