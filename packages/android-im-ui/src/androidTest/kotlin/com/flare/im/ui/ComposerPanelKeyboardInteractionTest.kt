package com.flare.im.ui

import androidx.activity.ComponentActivity
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.pressKey
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.platform.LocalInputModeManager
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/** Keep the window and other tests in their original input mode. */
@OptIn(androidx.compose.ui.ExperimentalComposeUiApi::class)
internal object ComposerTestKeyboard : InputModeManager {
    override val inputMode = InputMode.Keyboard
    override fun requestInputMode(inputMode: InputMode) = inputMode == this.inputMode
}

@OptIn(ExperimentalTestApi::class)
class ComposerPanelKeyboardInteractionTest {
    @get:Rule val compose = createAndroidComposeRule<ComponentActivity>()

    @Test fun desktopArrowsScrollToTheActualButton() = checkGrid(FlareComposerPanelFormFactor.Desktop)

    @Test fun phoneArrowsChangePagesBeforeFocusingTheButton() = checkGrid(FlareComposerPanelFormFactor.Mobile)

    private fun checkGrid(formFactor: FlareComposerPanelFormFactor) {
        val actions = List(6) { FlareComposerAction("tool-$it", "Item $it", "file", enabled = it != 0) }
        val choices = mutableListOf<String>()
        var dismissed = 0
        compose.setContent {
            CompositionLocalProvider(LocalInputModeManager provides ComposerTestKeyboard) {
                MaterialTheme {
                    ComposerActionGrid(
                        resolvedActions = actions, columns = 2, rows = 1, formFactor = formFactor, loading = true,
                        onAction = { choices += it.id }, onDismiss = { dismissed++ },
                    )
                }
            }
        }
        fun press(index: Int, key: Key) {
            compose.onNodeWithText(requireNotNull(actions[index].label))
                .assertIsDisplayed().assertIsFocused().performKeyInput { pressKey(key) }
        }
        press(1, Key.DirectionDown)
        press(3, Key.DirectionLeft)
        press(2, Key.DirectionDown)
        press(4, Key.DirectionRight)
        press(5, Key.DirectionDown) // Loading skeletons have no focus target.
        press(5, Key.Enter)
        press(5, Key.DirectionUp)
        press(3, Key.Escape)
        compose.runOnIdle {
            assertEquals(listOf(actions[5].id), choices)
            assertEquals(1, dismissed)
        }
    }
}
