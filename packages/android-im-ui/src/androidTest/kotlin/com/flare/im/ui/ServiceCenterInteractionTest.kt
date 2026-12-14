package com.flare.im.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.requiredWidth
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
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
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.click
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class ServiceCenterInteractionTest {
    @get:Rule val compose = createComposeRule()

    private val copy = FlareAppStrings.zhCN
    private val catalog = listOf("A long service name", "B", "C", "D", "E").map { SettingsItem(it, it) }
    private val services = FlareMeServices(catalog.take(4), catalog)

    @Test fun singleAndHiddenProfilesKeepManagementReachableAndEmptyPinsLinkToAll() {
        val first = catalog.first()
        val current = mutableStateOf(FlareMeServices(listOf(first), listOf(first)))
        val opened = mutableListOf<String>()
        compose.setContent {
            MaterialTheme {
                Column { MeServicesPanel(current.value, current = null) { opened.add(it.key) } }
            }
        }
        compose.onNodeWithText(first.label).performClick()
        compose.onNodeWithContentDescription(copy.meManageServices).performClick()
        compose.runOnIdle { current.value = services.copy(items = emptyList()) }
        compose.onNodeWithText(copy.meAllServices).performClick()
        compose.runOnIdle { current.value = FlareMeServices(emptyList(), emptyList(), hidden = catalog) }
        compose.onNodeWithText(first.label).assertDoesNotExist()
        compose.onNodeWithText(copy.meManageHiddenServices).performClick()
        assertEquals(listOf(first.key, FlareMePage.MANAGE_SERVICES, FlareMePage.ALL_SERVICES, FlareMePage.MANAGE_SERVICES), opened)
    }

    @Test fun tilesKeepQuarterWidthsAndFullLabelsOnPhoneAndWideLayouts() {
        val width = mutableStateOf(320.dp)
        val first = catalog.first()
        var opened: SettingsItem? = null
        compose.setContent {
            MaterialTheme {
                Column(Modifier.requiredWidth(width.value)) {
                    ServiceTiles(listOf(first), current = null) { opened = it }
                }
            }
        }
        val tile = compose.onNodeWithText(first.label)
        tile.assertHeightIsAtLeast(44.dp).performClick()
        assertEquals(first, opened)
        fun tileWidth() = tile.getUnclippedBoundsInRoot().run { (right - left).value }
        assertEquals(80f, tileWidth(), 1f)
        compose.runOnIdle { width.value = 800.dp }
        assertEquals(140f, tileWidth(), 1f)
    }

    @Test fun fullPinsShowInlineFeedbackAndHiddenRowsOfferOnlyRestore() {
        val hidden = SettingsItem("H", "Hidden")
        var edit: Pair<FlareServiceAction, String>? = null
        compose.setContent {
            MaterialTheme {
                ServiceManagement(services.copy(hidden = listOf(hidden)), onAction = { action, id -> edit = action to id })
            }
        }
        compose.onNodeWithContentDescription(copy.meServicePinnedCountLabel(4))
            .assert(SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading))
        compose.onNodeWithContentDescription(copy.meServiceUnpin("B"))
            .assertIsSelected().assertWidthIsAtLeast(44.dp).assertHeightIsAtLeast(44.dp)
        compose.onNodeWithContentDescription(copy.meServicePin("E")).performScrollTo().performClick()
        compose.onNodeWithText(copy.meServicePinLimit).assertIsDisplayed()
        assertEquals(null, edit)
        compose.onNodeWithContentDescription(copy.meServiceHideLabel("B")).performScrollTo().performClick()
        assertEquals(FlareServiceAction.Hide to "B", edit)
        compose.onNodeWithContentDescription(copy.meServicePin(hidden.label)).assertDoesNotExist()
        compose.onNodeWithContentDescription(copy.meServiceRestoreLabel(hidden.label)).performScrollTo().performClick()
        assertEquals(FlareServiceAction.Restore to "H", edit)
    }

    @Test fun overflowSelectionNarrowsTheCatalogButSearchAndPermissionsStayAvailable() {
        val groups = catalog.map { it.key }.zip(FlareServiceGroup.entries).toMap()
        val current = mutableStateOf(services.copy(groups = groups))
        val query = mutableStateOf("")
        val category = mutableStateOf<FlareServiceGroup?>(null)
        var opened: SettingsItem? = null
        var permissions = false
        compose.setContent {
            MaterialTheme {
                ServiceCenter(
                    current.value, query.value, { query.value = it }, category.value, { category.value = it },
                    onOpen = { opened = it }, onPermissions = { permissions = true },
                )
            }
        }
        compose.onNodeWithText(copy.meFrequentServices).assertIsDisplayed()
        compose.onNodeWithContentDescription(copy.meServiceAllCategories).performClick()
        val radio = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.RadioButton)
        compose.onNode(hasText(copy.meServiceIdentity) and radio).performScrollTo().assertIsDisplayed()
            .performSemanticsAction(SemanticsActions.OnClick)
        compose.runOnIdle { assertEquals(FlareServiceGroup.Identity, category.value) }
        compose.onNodeWithText(copy.meFrequentServices).assertDoesNotExist()
        compose.onNodeWithText("D").assertIsDisplayed()
        compose.onNodeWithText("B").assertDoesNotExist()
        compose.onNode(hasSetTextAction()).performTextInput("b")
        compose.onNodeWithText("D").assertDoesNotExist()
        compose.onNodeWithText("B").performClick()
        compose.runOnIdle {
            assertEquals(catalog[1].key, opened?.key)
            current.value = FlareMeServices(emptyList(), emptyList(), hidden = catalog)
            query.value = ""
        }
        compose.onNodeWithText(copy.meServicesEmpty).assertExists()
        compose.onNodeWithText(copy.meServicesNoMatchHint).assertExists()
        compose.onNodeWithText(copy.settingsServicePermissions).performScrollTo().performClick()
        compose.runOnIdle { assertEquals(true, permissions) }
    }

    @Test fun touchOnAnOverflowCategoryLabelSelectsItAndClosesTheSheet() {
        val groups = catalog.map { it.key }.zip(FlareServiceGroup.entries).toMap()
        val selected = mutableListOf<FlareServiceGroup?>()
        compose.setContent {
            MaterialTheme {
                ServiceCenter(services.copy(groups = groups), "", {}, null, { selected.add(it) }, onOpen = {})
            }
        }
        compose.onNodeWithContentDescription(copy.meServiceAllCategories).performClick()
        val radio = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.RadioButton)
        compose.onNode(hasText(copy.meServiceIdentity) and hasAnyAncestor(radio), useUnmergedTree = true)
            .performScrollTo().assertIsDisplayed().performTouchInput { click() }
        compose.runOnIdle { assertEquals(listOf(FlareServiceGroup.Identity), selected) }
        compose.onNodeWithText(copy.meServiceCategories).assertDoesNotExist()
    }

    @OptIn(ExperimentalTestApi::class, ExperimentalComposeUiApi::class)
    @Test fun keyboardOrderAndAccessibleMovesKeepFocusThroughBusyAndBoundaryChanges() {
        val current = mutableStateOf(services)
        val busy = mutableStateOf(false)
        lateinit var inputMode: InputModeManager
        var edit: Pair<FlareServiceAction, String>? = null
        compose.setContent {
            inputMode = LocalInputModeManager.current
            MaterialTheme {
                ServiceManagement(current.value, onAction = { action, id ->
                    edit = action to id
                    busy.value = true
                }, busy = busy.value)
            }
        }
        val star = compose.onNodeWithContentDescription(copy.meServiceUnpin("B"))
        val up = compose.onNodeWithContentDescription(copy.meServiceMoveUpLabel("B"))
        val down = compose.onNodeWithContentDescription(copy.meServiceMoveDownLabel("B"))
        val hide = compose.onNodeWithContentDescription(copy.meServiceHideLabel("B"))
        val previousMode = compose.runOnIdle { inputMode.inputMode }
        compose.runOnIdle { inputMode.requestInputMode(InputMode.Keyboard) }
        try {
            star.performSemanticsAction(SemanticsActions.RequestFocus)
            star.assertIsFocused().performKeyInput { pressKey(Key.Tab) }
            up.assertIsFocused().performKeyInput { pressKey(Key.Tab) }
            down.assertIsFocused().performKeyInput { pressKey(Key.Tab) }
            hide.assertIsFocused()
            val actions = compose.onNodeWithText("B").fetchSemanticsNode().config[SemanticsActions.CustomActions]
            assertEquals(listOf(copy.meServiceMoveUp, copy.meServiceMoveDown), actions.map { it.label })
            compose.runOnIdle { actions.first().action() }
            up.assertIsNotEnabled()
            assertEquals(FlareServiceAction.MoveUp to "B", edit)
            compose.runOnIdle {
                current.value = services.copy(items = listOf(catalog[1], catalog[0], catalog[2], catalog[3]))
                busy.value = false
            }
            up.assertDoesNotExist()
            down.assertIsFocused()
        } finally {
            compose.runOnIdle { inputMode.requestInputMode(previousMode) }
        }
    }
}
