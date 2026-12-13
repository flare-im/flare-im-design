package com.flare.im.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.input.InputModeManager
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.launch
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalComposeUiApi::class)
class P8ConfirmInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()
    private val keyboard = object : InputModeManager {
        override val inputMode = InputMode.Keyboard
        override fun requestInputMode(inputMode: InputMode) = inputMode == this.inputMode
    }
    private val answers = mutableListOf<Boolean>()

    private fun host(compact: Boolean, options: FlareConfirmOptions) {
        val platform = object : FlarePlatformAdapter {
            override val capabilities = FlarePlatformCapabilities(bottomSheet = compact, nativeBack = true)
        }
        compose.setContent {
            MaterialTheme {
                CompositionLocalProvider(LocalInputModeManager provides keyboard) {
                    FlarePlatformProvider(platform) {
                        FlareToastHost {
                            val dialogs = LocalFlareDialog.current
                            val scope = rememberCoroutineScope()
                            Button(label = strings.more, onClick = {
                                scope.launch { answers.add(dialogs.confirm(options)) }
                            })
                        }
                    }
                }
            }
        }
        compose.onNodeWithText(strings.more)
            .performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused().performClick()
        compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, options.title)).assertExists()
    }

    @Test fun phoneStacksCancelBeforeConfirmAndBackRestoresFocusWithoutConfirming() {
        host(compact = true, FlareConfirmOptions(strings.delete, strings.contactDetailRemove))
        val cancel = compose.onNodeWithText(strings.cancel).assertIsDisplayed().getUnclippedBoundsInRoot()
        val confirm = compose.onNodeWithText(strings.confirm).assertIsDisplayed().getUnclippedBoundsInRoot()
        assertTrue(confirm.top > cancel.bottom)
        compose.pressDialogBack()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.onNodeWithText(strings.more).assertIsFocused()
        compose.runOnIdle { assertEquals(listOf(false), answers) }
    }

    @Test fun wideUsesEqualWidthsAndBusyConfirmationSwallowsBackUntilTheWorkFinishes() {
        val pending = CompletableDeferred<Unit>()
        host(compact = false, FlareConfirmOptions(
            strings.groupDetailLeave, strings.groupDetailLeaveConfirmText,
            confirmText = strings.delete, cancelText = strings.back,
            action = { pending.await() },
        ))
        val cancel = compose.onNodeWithText(strings.back)
        val confirm = compose.onNodeWithText(strings.delete)
        val left = cancel.getUnclippedBoundsInRoot()
        val right = confirm.getUnclippedBoundsInRoot()
        assertTrue(right.left > left.right)
        assertEquals((left.right - left.left).value, (right.right - right.left).value, 1f)
        confirm.performClick()
        cancel.assertIsNotEnabled()
        confirm.assertIsNotEnabled()
        compose.pressDialogBack()
        compose.onNode(isDialog()).assertExists()
        compose.runOnIdle {
            assertTrue(answers.isEmpty())
            pending.complete(Unit)
        }
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.onNodeWithText(strings.more).assertIsFocused()
        compose.runOnIdle { assertEquals(listOf(true), answers) }
    }
}
