package com.flare.im.ui

import android.content.res.Configuration
import android.provider.Settings
import android.view.View
import android.widget.EditText
import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotFocused
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isPopup
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.material3.Text
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalTestApi::class)
class ComposerPanelPlacementTest {
    @get:Rule val compose = createComposeRule()

    private val strings = FlareStrings()
    private val member = MentionCandidate("member-1", "Aster")
    private val otherMember = MentionCandidate("member-2", "Blossom")
    private val action = FlareComposerAction("test-attachment", label = "Test attachment", icon = "file")

    @Test fun onlyWideScreensReserveARowForTheToolsHeadingEvenWhenPaging() {
        val mode = mutableStateOf(FlareApplicationResponsiveMode.Mobile)
        compose.setContent {
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides mode.value) {
                MaterialTheme { FlareComposerActionPanel(actions = listOf(action), formFactor = FlareComposerPanelFormFactor.Mobile) }
            }
        }
        val heading = SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading)
        val title = compose.onNodeWithText(strings.composerToolsTitle)
        val tile = compose.onNodeWithText(action.label!!)
        title.assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.composerToolsTitle).assert(heading)
        val phoneTop = tile.fetchSemanticsNode().boundsInRoot.top
        compose.runOnIdle { mode.value = FlareApplicationResponsiveMode.Tablet }
        title.assert(heading)
        assertBelow(title, tile)
        assertTrue(tile.fetchSemanticsNode().boundsInRoot.top > phoneTop)
    }

    @Test fun emojiTabShowsRecentsAndCatalogWithoutSearch() {
        compose.setContent {
            MaterialTheme { FlareEmojiStickerPicker(onDismiss = {}, recentEmojiKeys = listOf("smiling_face")) }
        }
        compose.waitUntil(5_000) { compose.onAllNodes(hasText(strings.emojiAll)).fetchSemanticsNodes().isNotEmpty() }
        compose.onNode(hasSetTextAction()).assertDoesNotExist()
        assertBelow(compose.onNodeWithText(strings.emojiRecent), compose.onNodeWithText(strings.emojiAll))
    }

    @Test fun shortEmojiPanelOpensWithWholeImages() {
        compose.setContent {
            MaterialTheme { FlareEmojiStickerPicker(onDismiss = {}, onInsertEmoji = {}, modifier = Modifier.height(350.dp)) }
        }
        val cells = compose.onAllNodes(hasAnyAncestor(hasScrollAction()) and hasClickAction())
        val images = compose.onAllNodes(
            hasAnyAncestor(hasScrollAction()) and SemanticsMatcher.keyIsDefined(SemanticsProperties.ContentDescription),
            useUnmergedTree = true,
        )
        compose.waitUntil(10_000) {
            val drawn = cells.fetchSemanticsNodes().filterNot { it.boundsInRoot.isEmpty }
            drawn.isNotEmpty() && drawn.all { it.config.contains(SemanticsProperties.ContentDescription) }
        }
        val visible = images.fetchSemanticsNodes().filterNot { it.boundsInRoot.isEmpty }
        assertTrue(visible.isNotEmpty())
        visible.forEach {
            assertEquals(it.size.height.toFloat(), it.boundsInRoot.height, 1f)
            assertEquals(it.size.width.toFloat(), it.boundsInRoot.width, 1f)
        }
    }

    @Test fun phonePanelsStayBelowTheEditorAndToolsAndAreMutuallyExclusive() {
        compose.setContent {
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile) {
                MaterialTheme { subject() }
            }
        }
        val editor = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        // The open panel's emoji tab reads the same name; the composer's key is the toggle.
        val emoji = compose.onNode(hasContentDescription(strings.composerEmoji) and isToggleable())
        val mention = compose.onNodeWithContentDescription(strings.composerMention)
        val more = compose.onNodeWithContentDescription(strings.composerMore)
        val picker = compose.onNode(hasContentDescription(strings.emojiStickerPickerEmoji) and isSelectable())
        val candidate = compose.onNodeWithText(member.name)
        val tile = compose.onNodeWithText(action.label!!)

        editor.performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused()
        emoji.performClick()
        editor.assertIsNotFocused()
        emoji.assertIsOn()
        assertBelow(editor, emoji)
        assertBelow(emoji, picker)
        compose.onNodeWithContentDescription(strings.searchEmoji).assertDoesNotExist()

        mention.performClick()
        emoji.assertIsOff()
        picker.assertDoesNotExist()
        mention.assertIsOn().assert(SemanticsMatcher.keyIsDefined(SemanticsActions.Collapse))
        compose.onNode(isPopup()).assertDoesNotExist()
        compose.onNodeWithText(strings.composerMention).assert(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading))
        assertBelow(mention, candidate)
        val search = compose.onNodeWithContentDescription(strings.searchMembers).assertIsNotFocused()
        assertBelow(mention, search)
        assertBelow(search, candidate)
        search.performClick().performTextInput("no match")
        compose.onNodeWithText(strings.noMatchingMembers).assertExists()

        more.performClick()
        mention.assertIsOff()
        candidate.assertDoesNotExist()
        more.assertIsOn()
        assertBelow(editor, more)
        compose.onNodeWithText(strings.composerToolsTitle).assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.composerToolsTitle)
            .assert(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading))
        assertBelow(more, tile)

        editor.performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused()
        more.assertIsOff()
        tile.assertDoesNotExist()
    }

    @Test fun wideTypedAtFiltersFromTheEditorAndReplacesTheCompleteTokenWhenPicked() {
        val roster = mutableStateOf(listOf(member, otherMember))
        lateinit var host: View
        compose.setContent {
            host = LocalView.current
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Tablet) {
                MaterialTheme { subject(roster.value) }
            }
        }
        val editor = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        editor.performSemanticsAction(SemanticsActions.RequestFocus)
        typeInNativeEditor(host, "@")
        compose.onNode(isPopup()).assertExists()
        compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, strings.composerMention)).assertExists()
        compose.onNode(hasSetTextAction() and hasText("@"), useUnmergedTree = true).assertIsFocused()
        compose.onNodeWithContentDescription(strings.searchMembers).assertDoesNotExist()
        compose.onNodeWithText(otherMember.name).assertExists()
        typeInNativeEditor(host, "As")
        compose.onNode(hasSetTextAction() and hasText("@As"), useUnmergedTree = true).assertIsFocused()
        compose.onNodeWithText(otherMember.name).assertDoesNotExist()
        val candidate = compose.onNodeWithText(member.name)
        val stalePick = requireNotNull(candidate.fetchSemanticsNode().config[SemanticsActions.OnClick].action)
        compose.runOnIdle { roster.value = listOf(otherMember) }
        candidate.assertDoesNotExist()
        compose.runOnIdle { stalePick() }
        compose.onNode(hasSetTextAction() and hasText("@As"), useUnmergedTree = true).assertIsFocused()
        compose.runOnIdle { roster.value = listOf(member, otherMember) }
        candidate.performClick()
        compose.onNode(hasSetTextAction() and hasText("@Aster "), useUnmergedTree = true)
            .assertIsFocused()
        typeInNativeEditor(host, "hello")
        compose.onNode(hasSetTextAction() and hasText("@Aster hello"), useUnmergedTree = true).assertIsFocused()
        compose.onNodeWithText(member.name).assertDoesNotExist()
    }

    @Test fun widePanelsOpenAboveTheirTriggersAndReturnFocusWithoutMovingTheEditor() {
        lateinit var timeline: LazyListState
        lateinit var windowDensity: Density
        compose.setContent {
            val density = LocalDensity.current
            // The dialog uses its own window density. Only the simulated chat pane is scaled.
            windowDensity = density
            CompositionLocalProvider(
                LocalDensity provides Density(density.density / 2, density.fontScale),
                LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Tablet,
            ) {
                MaterialTheme {
                    Column(Modifier.fillMaxSize()) {
                        timeline = rememberLazyListState(initialFirstVisibleItemIndex = 25, initialFirstVisibleItemScrollOffset = 3)
                        LazyColumn(Modifier.weight(1f), state = timeline) {
                            items(500) { Text("Message $it") }
                        }
                        subject()
                    }
                }
            }
        }
        val more = compose.onNodeWithContentDescription(strings.composerMore)
        val emoji = compose.onNode(hasContentDescription(strings.composerEmoji) and isToggleable())
        val editor = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        val original = editor.fetchSemanticsNode().boundsInWindow
        fun scrollAnchor() = compose.runOnIdle { timeline.firstVisibleItemIndex to timeline.firstVisibleItemScrollOffset }
        val anchor = scrollAnchor()
        assertEquals(25 to 3, anchor)
        more.performClick()
        compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, strings.composerToolsTitle)).assertExists()
        compose.onNodeWithText(strings.composerToolsTitle).assertExists()
        val tile = compose.onNodeWithText(action.label!!)
        assertTrue(tile.fetchSemanticsNode().boundsInWindow.bottom <= more.fetchSemanticsNode().boundsInWindow.top)
        assertEquals(original, editor.fetchSemanticsNode().boundsInWindow)
        assertEquals(anchor, scrollAnchor())
        tile.performKeyInput { pressKey(Key.Escape) }
        tile.assertDoesNotExist()
        more.assertIsFocused()
        val mention = compose.onNodeWithContentDescription(strings.composerMention)
        mention.performClick()
        compose.onNode(isPopup()).assertExists()
        compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, strings.composerMention)).assertExists()
        compose.onNodeWithText(strings.composerMention).assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.searchMembers).performClick().performKeyInput { pressKey(Key.Escape) }
        compose.onNodeWithText(member.name).assertDoesNotExist()
        mention.assertIsFocused()
        assertEquals(original, editor.fetchSemanticsNode().boundsInWindow)
        assertEquals(anchor, scrollAnchor())
        emoji.performClick()
        compose.onNodeWithContentDescription(strings.searchEmoji).assertDoesNotExist()
        val panel = compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, strings.composerEmoji))
        val size = panel.fetchSemanticsNode().size
        val outside = compose.onNodeWithContentDescription(strings.close)
        val window = outside.fetchSemanticsNode().size
        with(windowDensity) {
            val inset = minOf(76.dp.roundToPx(), window.width / 20)
            assertEquals(minOf(window.width - 2 * inset, FlareSizes.componentEmojiPanelWidth.roundToPx()), size.width)
            assertEquals(FlareSizes.componentEmojiPanelHeight.roundToPx(), size.height)
        }
        assertTrue(panel.fetchSemanticsNode().boundsInWindow.bottom <= emoji.fetchSemanticsNode().boundsInWindow.top)
        // On a short window the scrim's centre lies under the emoji card. Tap its exposed gutter.
        val gutter = panel.fetchSemanticsNode().boundsInRoot.left
        outside.performTouchInput { click(center.copy(x = gutter / 2)) }
        panel.assertDoesNotExist()
        emoji.assertIsFocused()
        assertEquals(original, editor.fetchSemanticsNode().boundsInWindow)
        assertEquals(anchor, scrollAnchor())
    }

    @Test fun phoneBackAndCloseLeaveTheTypedAtAndTappingTheEditorDismissesThePicker() {
        lateinit var host: View
        lateinit var back: OnBackPressedDispatcher
        compose.setContent {
            host = LocalView.current
            back = checkNotNull(LocalOnBackPressedDispatcherOwner.current).onBackPressedDispatcher
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile) {
                MaterialTheme { subject() }
            }
        }
        val mention = compose.onNodeWithContentDescription(strings.composerMention)
        val editor = compose.onNode(hasSetTextAction() and !hasContentDescription(strings.searchMembers), useUnmergedTree = true)
        editor.performSemanticsAction(SemanticsActions.RequestFocus)
        typeInNativeEditor(host, "@")
        editor.assertIsNotFocused()
        mention.assertIsOn()
        compose.runOnIdle { back.onBackPressed() }
        mention.assertIsOff().assert(SemanticsMatcher.keyIsDefined(SemanticsActions.Expand))
        compose.onNodeWithText("@", useUnmergedTree = true).assertExists()
        editor.performSemanticsAction(SemanticsActions.RequestFocus)
        typeInNativeEditor(host, " @")
        // A pasted fragment does not trigger the panel.
        mention.assertIsOff()
        typeInNativeEditor(host, " ")
        typeInNativeEditor(host, "@")
        compose.onNodeWithContentDescription(strings.collapse).performClick()
        compose.onNodeWithText("@ @ @", useUnmergedTree = true).assertExists()
        mention.assertIsOff().performClick().assertIsOn()
        editor.performTouchInput { click() }
        mention.assertIsOff()
        compose.onNodeWithContentDescription(strings.searchMembers).assertDoesNotExist()
    }

    @Test fun phoneTypedMentionReplacesTheImeAndPickingReturnsItToTheEditor() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        assumeTrue(
            context.resources.configuration.keyboard == Configuration.KEYBOARD_NOKEYS ||
                Settings.Secure.getInt(context.contentResolver, "show_ime_with_hard_keyboard", 0) == 1,
        )
        lateinit var host: View
        compose.setContent {
            host = LocalView.current
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile) {
                MaterialTheme { subject() }
            }
        }
        fun imeVisible() = ViewCompat.getRootWindowInsets(host)?.isVisible(WindowInsetsCompat.Type.ime()) == true
        val editor = compose.onNode(hasSetTextAction(), useUnmergedTree = true)

        editor.performTouchInput { click() }
        // A cold system keyboard may start slowly on a shared emulator.
        compose.waitUntil(timeoutMillis = 30_000) { imeVisible() }
        typeInNativeEditor(host, "@")
        compose.waitUntil(timeoutMillis = 10_000) { !imeVisible() }
        compose.onNodeWithContentDescription(strings.searchMembers).assertIsNotFocused()
        compose.onNodeWithText(member.name).performClick()
        compose.onNode(hasSetTextAction() and hasText("@Aster "), useUnmergedTree = true).assertIsFocused()
        compose.waitUntil(timeoutMillis = 10_000) { imeVisible() }

        compose.onNode(hasContentDescription(strings.composerEmoji) and isToggleable()).performClick().assertIsOn()
        compose.waitUntil(timeoutMillis = 10_000) { !imeVisible() }
    }

    @Composable
    private fun subject(roster: List<MentionCandidate> = listOf(member, otherMember)) = Composer(
        onSend = {},
        mentionCandidates = roster,
        actions = listOf(action),
        onAction = {},
    )

    /** Apply an editor commit so Android's TextWatcher and real selection drive the composer. */
    private fun typeInNativeEditor(host: View, text: String) {
        compose.runOnIdle {
            val editor = host.findFocus() as EditText
            val caret = editor.selectionStart
            editor.text.insert(caret, text)
            editor.setSelection(caret + text.length)
        }
    }

    private fun assertBelow(above: SemanticsNodeInteraction, below: SemanticsNodeInteraction) {
        assertTrue(below.fetchSemanticsNode().boundsInRoot.top >= above.fetchSemanticsNode().boundsInRoot.bottom)
    }
}
