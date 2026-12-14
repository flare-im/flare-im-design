package com.flare.im.ui

import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.platform.ViewRootForTest
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/** Drive the same header trigger and popup across separate Compose roots. */
@OptIn(ExperimentalTestApi::class, ExperimentalComposeUiApi::class)
class QuickMenuInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareAppStrings.zhCN
    private val items = listOf(
        FlareActionItem("new:start", strings.shellStartChat, "comment", "new"),
        FlareActionItem("new:addFriend", strings.shellAddFriend, "person-add", "new"),
        FlareActionItem("new:createGroup", strings.shellCreateGroup, "people", "new"),
        FlareActionItem("new:scan", strings.shellScan, "scan", "scan"),
    )
    private val actions = mutableStateOf(items)
    private val selected = mutableListOf<String>()
    private lateinit var back: OnBackPressedDispatcher
    private var pageBacks = 0
    private val trigger get() = compose.onNode(hasContentDescription(strings.shellQuickActions) and hasClickAction())
    private val pane get() = compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, strings.shellQuickActions))

    private object Keyboard : InputModeManager {
        override val inputMode = InputMode.Keyboard
        override fun requestInputMode(inputMode: InputMode) = inputMode == this.inputMode
    }

    private fun host(keyboard: Boolean = false) {
        compose.setContent {
            back = checkNotNull(LocalOnBackPressedDispatcherOwner.current).onBackPressedDispatcher
            BackHandler { pageBacks++ }
            val mode = if (keyboard) Keyboard else LocalInputModeManager.current
            CompositionLocalProvider(LocalInputModeManager provides mode) {
                FlareThemeProvider { TestHeader() }
            }
        }
    }

    @Composable
    private fun TestHeader() {
        Box(Modifier.fillMaxSize()) {
            ScreenHeader(strings.navChats) {
                QuickMenu(actions.value, strings.shellQuickActions) { selected += it }
            }
        }
    }

    @Test fun tapAndSlideOpenTheSameActionExactlyOnceEach() {
        host()
        trigger.assertHeightIsAtLeast(48.dp).assertWidthIsAtLeast(48.dp).performTouchInput { click() }
        compose.onNodeWithText(strings.shellAddFriend).assertHeightIsAtLeast(48.dp).performClick()
        pane.assertDoesNotExist()
        dragToSecondRow()
        trigger.performTouchInput { up() }
        pane.assertDoesNotExist()
        compose.runOnIdle { assertEquals(listOf("new:addFriend", "new:addFriend"), selected) }
    }

    private fun dragToSecondRow() {
        trigger.performTouchInput {
            down(center)
            moveBy(Offset(0f, 11.dp.toPx()))
        }
        pane.assertIsDisplayed()
        val target = compose.onNodeWithText(strings.shellAddFriend).fetchSemanticsNode()
        val source = trigger.fetchSemanticsNode()
        val point = compose.runOnIdle { target.centerFrom(source) }
        trigger.performTouchInput { moveTo(point) }
    }

    @Test fun pointerCancellationAndReleaseOutsideNeverSelect() {
        host()
        dragToSecondRow()
        trigger.performTouchInput { cancel() }
        pane.assertDoesNotExist()
        dragToSecondRow()
        trigger.performTouchInput { moveTo(center); up() }
        pane.assertDoesNotExist()
        compose.runOnIdle { assertEquals(emptyList<String>(), selected) }
    }

    @Test fun aFastSwipeFinishingBeforePopupLayoutStillChoosesTheMeasuredRow() {
        host()
        trigger.performClick()
        val target = compose.onNodeWithText(strings.shellCreateGroup).fetchSemanticsNode()
        val source = trigger.fetchSemanticsNode()
        val point = compose.runOnIdle { target.centerFrom(source) }
        pane.performSemanticsAction(SemanticsActions.Dismiss)
        pane.assertDoesNotExist()
        // One injection batch, without yielding to a layout pass between moving and lifting.
        trigger.performTouchInput { down(center); moveTo(point); up() }
        pane.assertDoesNotExist()
        compose.runOnIdle { assertEquals(listOf("new:createGroup"), selected) }
    }

    @Test fun backDismissAndCapabilityChangesLeaveThePageAlone() {
        host()
        trigger.performClick()
        compose.onNodeWithText(strings.shellScan).assertIsDisplayed()
        compose.runOnIdle { actions.value = items.dropLast(1) }
        compose.onNodeWithText(strings.shellScan).assertDoesNotExist()
        pane.performSemanticsAction(SemanticsActions.Dismiss)
        pane.assertDoesNotExist()
        trigger.performClick()
        pane.assertIsDisplayed()
        compose.runOnIdle { back.onBackPressed() }
        pane.assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(0, pageBacks)
            assertEquals(emptyList<String>(), selected)
            back.onBackPressed()
        }
        compose.runOnIdle { assertEquals(1, pageBacks) }
    }

    @Test fun anotherTapOutsideAndLossOfAllActionsOnlyDismiss() {
        host()
        trigger.performTouchInput { click() }
        pane.assertIsDisplayed()
        trigger.performTouchInput { click() }
        pane.assertDoesNotExist()
        trigger.performTouchInput { click() }
        // Tap just past the card, within the popup's transparent shadow room.
        pane.performTouchInput { click(Offset(centerX, height + 2.dp.toPx())) }
        pane.assertDoesNotExist()
        trigger.performClick()
        pane.assertIsDisplayed()
        compose.runOnIdle { actions.value = emptyList() }
        pane.assertDoesNotExist()
        compose.runOnIdle { assertEquals(emptyList<String>(), selected) }
    }

    @Test fun keyboardEscapesToTriggerAndEnterUsesTheFocusedRow() {
        host(keyboard = true)
        trigger.performSemanticsAction(SemanticsActions.RequestFocus)
        trigger.assertIsFocused().performKeyInput { pressKey(Key.Enter) }
        compose.onNodeWithText(strings.shellStartChat).assertIsFocused().performKeyInput { pressKey(Key.MoveEnd) }
        compose.onNodeWithText(strings.shellScan).assertIsFocused().performKeyInput { pressKey(Key.DirectionUp) }
        compose.onNodeWithText(strings.shellCreateGroup).assertIsFocused().performKeyInput { pressKey(Key.Escape) }
        pane.assertDoesNotExist()
        trigger.assertIsFocused().performKeyInput { pressKey(Key.Enter) }
        compose.onNodeWithText(strings.shellStartChat).assertIsFocused().performKeyInput { pressKey(Key.DirectionDown) }
        compose.onNodeWithText(strings.shellAddFriend).assertIsFocused().performKeyInput { pressKey(Key.MoveHome) }
        compose.onNodeWithText(strings.shellStartChat).assertIsFocused().performKeyInput { pressKey(Key.Enter) }
        pane.assertDoesNotExist()
        compose.runOnIdle { assertEquals(listOf("new:start"), selected) }
    }
}

/** A popup owns a second window. Query both actual view offsets before injecting on the host. */
@OptIn(ExperimentalComposeUiApi::class)
internal fun SemanticsNode.centerFrom(source: SemanticsNode): Offset {
    fun SemanticsNode.origin(): Offset {
        val location = IntArray(2)
        (root as ViewRootForTest).view.getLocationOnScreen(location)
        return Offset(location[0].toFloat(), location[1].toFloat())
    }
    return origin() + boundsInRoot.center - source.origin() - source.boundsInRoot.topLeft
}
