package com.flare.im.ui

import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.pressKey
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalTestApi::class, ExperimentalComposeUiApi::class)
class P8MenuInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()
    private lateinit var back: OnBackPressedDispatcher
    private var pageBacks = 0
    private val selections = mutableListOf<String>()

    private object Keyboard : InputModeManager {
        override val inputMode = InputMode.Keyboard
        override fun requestInputMode(inputMode: InputMode) = inputMode == this.inputMode
    }

    private fun host(content: @androidx.compose.runtime.Composable () -> Unit) {
        compose.setContent {
            back = checkNotNull(LocalOnBackPressedDispatcherOwner.current).onBackPressedDispatcher
            BackHandler { pageBacks++ }
            CompositionLocalProvider(LocalInputModeManager provides Keyboard, content = content)
        }
    }

    private fun openSpeakerMenu() {
        host {
            CallControls(
                mode = FlareCallMode.Audio,
                speakerPicker = true,
                devices = { kind, close ->
                    CallDevicePicker(
                        groups = listOf(FlareCallDeviceGroup(
                            kind, strings.speaker, devices = listOf(
                                FlareCallDevice("default", "System"),
                                FlareCallDevice("unavailable", "Unavailable", disabled = true),
                                FlareCallDevice("usb", "USB"),
                            ),
                        )),
                        permission = FlareCapabilityState.Available,
                        permissionText = strings.selectDevice,
                        onSelect = { _, id -> close(); selections += id },
                    )
                },
            )
        }
        val trigger = compose.onNodeWithContentDescription(strings.speaker)
        trigger.performSemanticsAction(SemanticsActions.RequestFocus)
        trigger.assertIsFocused().performKeyInput { pressKey(Key.Enter) }
        compose.onNodeWithText("System").assertIsDisplayed().assertIsSelected()
            .assert(SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.RadioButton))
        compose.onNodeWithText("Unavailable").assertIsNotEnabled()
    }

    private fun checkClosed(expected: List<String> = emptyList()) {
        compose.onNodeWithText("System").assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.speaker).assertIsFocused()
        compose.runOnIdle {
            assertEquals(expected, selections)
            assertEquals(0, pageBacks)
        }
    }

    @Test fun deviceBackClosesOneMenuAndRestoresTheSpeakerKey() {
        openSpeakerMenu()
        compose.runOnIdle { back.onBackPressed() }
        checkClosed()
        compose.runOnIdle { back.onBackPressed() }
        compose.runOnIdle { assertEquals(1, pageBacks) }
    }

    @Test fun deviceEscapeDoesNotApplyASelection() {
        openSpeakerMenu()
        compose.onNodeWithText("System").performKeyInput { pressKey(Key.Escape) }
        checkClosed()
    }

    @Test fun deviceArrowsSkipDisabledRowsAndEnterSelectsWithoutASecondMenu() {
        openSpeakerMenu()
        compose.onNodeWithText("System").assertIsFocused().performKeyInput { pressKey(Key.DirectionDown) }
        compose.onNodeWithText("USB").assertIsFocused().performKeyInput { pressKey(Key.Enter) }
        checkClosed(listOf("usb"))
    }

    @Test fun actionMenuTakesDispatcherBackBeforeThePage() {
        val shown = mutableStateOf(false)
        host {
            Box {
                Button(label = strings.more, onClick = { shown.value = true })
                ActionMenu(
                    expanded = shown.value, items = listOf(FlareActionItem("reply", strings.messageActionReply)),
                    onDismiss = { shown.value = false }, onSelect = { selections += it },
                )
            }
        }
        val trigger = compose.onNodeWithText(strings.more)
        trigger.performSemanticsAction(SemanticsActions.RequestFocus)
        trigger.performClick()
        compose.onNodeWithText(strings.messageActionReply).assertIsDisplayed()
        compose.runOnIdle { back.onBackPressed() }
        compose.onNodeWithText(strings.messageActionReply).assertDoesNotExist()
        trigger.assertIsFocused()
        compose.runOnIdle {
            assertTrue(selections.isEmpty())
            assertEquals(0, pageBacks)
        }
    }

    @Test fun reactionSubmenuReturnsToTheParentThenTheMessage() {
        val state = MessagePointerState()
        val menu = FlareMessageMenu(emptyList(), onAction = { selections += it }, onReact = { selections += it })
        host { Box { MessagePointerPopup(menu, state) } }
        compose.runOnIdle { state.open(MessagePointerPanel.Menu) }
        compose.onNodeWithText(strings.messageActionReactions).performClick()
        compose.runOnIdle {
            assertEquals(MessagePointerPanel.MenuReactions, state.panel)
            back.onBackPressed()
        }
        compose.onNodeWithText(strings.messageActionReactions).assertIsDisplayed()
        compose.runOnIdle {
            assertEquals(MessagePointerPanel.ReturnToMenu, state.panel)
            back.onBackPressed()
        }
        compose.onNodeWithText(strings.messageActionReactions).assertDoesNotExist()
        compose.runOnIdle {
            assertTrue(state.restoreFocus)
            assertTrue(selections.isEmpty())
            assertEquals(0, pageBacks)
        }
    }
}
