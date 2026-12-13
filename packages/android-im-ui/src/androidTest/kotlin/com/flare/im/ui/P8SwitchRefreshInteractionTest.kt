package com.flare.im.ui

import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeDown
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class P8SwitchRefreshInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val isSwitch = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Switch)
    private val strings = FlareStrings()

    @Test fun conversationRowsToggleIndependentlyAndResetWhenSwitchingConversations() {
        val labels = FlareConversationDetailsLabels()
        var conversation by mutableStateOf(FlareConversationSummary("a", "A", pinned = true))
        val events = mutableListOf<Pair<String, Boolean>>()
        compose.setContent {
            FlareThemeProvider {
                ConversationDetails(
                    conversation = conversation,
                    onMute = { events += "mute" to it }, onPin = { events += "pin" to it },
                )
            }
        }
        compose.onAllNodes(isSwitch).assertCountEquals(2)
        val mute = compose.onNodeWithText(labels.mute).assert(isSwitch).assertHeightIsAtLeast(FlareSizes.touchTarget)
        val pin = compose.onNodeWithText(labels.pin).assert(isSwitch)
        mute.assertIsOff().performClick().assertIsOn()
        pin.assertIsOn().performClick().assertIsOff()
        compose.runOnIdle {
            assertEquals(listOf("mute" to true, "pin" to false), events)
            conversation = conversation.copy(id = "b")
        }
        mute.assertIsOff()
        pin.assertIsOn()
    }

    @Test fun aBusyPreferenceIsDisabledAndAnAvailableOneEmitsItsKeyOnce() {
        val preference = FlareNotificationPreference("notice", "notice", "detail", value = false, enabled = true)
        var busy by mutableStateOf(true)
        val changes = mutableListOf<Pair<String, Boolean>>()
        compose.setContent {
            FlareThemeProvider {
                NotificationPreferences(
                    items = listOf(preference.copy(busy = busy)), permission = FlareCapabilityState.Available,
                    permissionText = "allowed", onChange = { key, value -> changes += key to value },
                )
            }
        }
        val toggle = compose.onNodeWithText(preference.title).assert(isSwitch)
        toggle.assertIsOff().assertIsNotEnabled()
        compose.runOnIdle { busy = false }
        toggle.performClick()
        compose.runOnIdle { assertEquals(listOf(preference.id to true), changes) }
    }

    @Test fun pullingReadyRowsShowsTheKitStatusUntilCompletionWithoutReplacingTheFocusedRow() {
        var refreshing by mutableStateOf(false)
        var pulls = 0
        compose.setContent {
            FlareThemeProvider {
                ConversationListContainer(refreshing = refreshing, onRefresh = { pulls++; refreshing = true }) {
                    LazyColumn(Modifier.fillMaxSize()) {
                        item { Text("first", Modifier.focusable()) }
                    }
                }
            }
        }
        val list = compose.onNode(hasScrollToIndexAction())
        val spinner = compose.onNodeWithContentDescription(strings.listRefreshRefreshing)
        spinner.assertDoesNotExist()
        list.performTouchInput { swipeDown() }
        spinner.assertIsDisplayed()
        list.performTouchInput { swipeDown() }
        val first = compose.onNodeWithText("first").performSemanticsAction(SemanticsActions.RequestFocus)
        first.assertIsFocused()
        compose.runOnIdle { assertEquals(1, pulls); refreshing = false }
        spinner.assertDoesNotExist()
        first.assertIsFocused()
    }

    @Test fun aPluginPullEmitsPullAndDoesNotStackTheHeaderBarWithItsSpinner() {
        var refreshing by mutableStateOf(false)
        val reasons = mutableListOf<PluginRefreshReason>()
        val page = PluginPageRef("x.tasks", "x.tasks.mine")
        val view = PluginPageViewModel.fromJson(
            """{"available":true,"title":"Tasks","fields":[{"label":"Total","value":"1"}],"actions":[],"blocks":[]}""",
        )
        compose.setContent {
            FlareThemeProvider {
                FlarePluginPage(
                    page = page, view = view, refreshing = refreshing,
                    onRefresh = { reasons += it; refreshing = true },
                )
            }
        }
        compose.onNode(hasScrollToIndexAction()).performTouchInput { swipeDown() }
        compose.onNodeWithContentDescription(strings.listRefreshRefreshing).assertIsDisplayed()
        compose.onNodeWithContentDescription(strings.loading).assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(listOf(PluginRefreshReason.Pull), reasons)
            refreshing = false
        }
        compose.onNodeWithContentDescription(strings.listRefreshRefreshing).assertDoesNotExist()
        compose.runOnIdle { refreshing = true }
        compose.onNodeWithContentDescription(strings.loading).assertExists()
        compose.onNodeWithContentDescription(strings.listRefreshRefreshing).assertDoesNotExist()
    }
}
