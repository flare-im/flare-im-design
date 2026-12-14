package com.flare.im.ui

import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalTestApi::class)
class AuthFormInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val kit = FlareStrings()

    @Test fun imeAdvancesThroughFieldsAndSwitchingTasksResetsVisibility() {
        val register = mutableStateOf(false)
        val account = mutableStateOf("")
        val password = FocusRequester()
        var submissions = 0
        var blurs = 0
        compose.setContent {
            FlareThemeProvider {
                FlareAuthShell(
                    "Flare IM", "Welcome", "Continue", registering = register.value,
                    switchAction = { AuthFooter("Existing account?", "Switch") { register.value = !register.value } },
                ) {
                    FormField("Account", required = true) {
                        Input(account.value, { account.value = it }, onNext = { password.requestFocus() },
                            autofill = FlareInputAutofill.Username, onBlur = { blurs++ })
                    }
                    FormField("Password", required = true) {
                        Input("", {}, secure = true, revealable = true, focusRequester = password,
                            autofill = if (register.value) FlareInputAutofill.NewPassword else FlareInputAutofill.Password,
                            onSubmit = { submissions++ })
                    }
                }
            }
        }
        compose.onNodeWithText("*").assertDoesNotExist()
        val first = compose.onNodeWithContentDescription("Account " + kit.pluginFormRequired)
        val last = compose.onNodeWithContentDescription("Password " + kit.pluginFormRequired)
        first.performClick().performTextInput("sample")
        first.performImeAction()
        last.assertIsFocused().performKeyInput { pressKey(Key.Enter) }
        compose.runOnIdle { assertEquals(1, submissions); assertEquals(1, blurs) }
        compose.onNodeWithContentDescription(kit.inputReveal).assertHeightIsAtLeast(48.dp)
            .assertWidthIsAtLeast(48.dp).performClick()
        compose.onNodeWithContentDescription(kit.inputHide).assertIsOn()
        compose.onNodeWithText("Switch").performScrollTo().performClick()
        compose.onNodeWithContentDescription(kit.inputReveal).assertIsOff()
        compose.onNodeWithText("sample").assertExists()
    }

    @Test fun scanIsInsideTheOptionalInviteAndBusyActionsCannotSubmit() {
        val code = mutableStateOf("")
        var scanned = 0
        var submissions = 0
        compose.setContent {
            FlareThemeProvider {
                FlareAuthShell(
                    "Flare IM", "Create", "Continue", registering = true,
                    submit = { Button("Creating", loading = true, block = true, onClick = { submissions++ }) },
                ) {
                    InviteCodeField(code.value, { code.value = it }, mode = FlareInviteCodeMode.Optional,
                        onScan = { scanned++ })
                }
            }
        }
        compose.onAllNodes(hasSetTextAction()).assertCountEquals(1)
        compose.onNodeWithContentDescription(kit.inviteCodeLabel + " " + kit.inviteCodeOptional)
            .performTextInput("o-i Lu")
        val scan = compose.onNodeWithContentDescription(kit.inviteCodeScan)
        scan.assertHeightIsAtLeast(48.dp).assertWidthIsAtLeast(48.dp).performClick()
        compose.onNodeWithText("Creating").performScrollTo().assertIsNotEnabled().performClick()
        compose.runOnIdle {
            assertEquals(1, scanned)
            assertEquals("011V", code.value)
            assertEquals(0, submissions)
        }
    }
}
