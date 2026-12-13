package com.flare.im.ui

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalTestApi::class)
class P8PickerInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()
    private val picks = mutableListOf<String>()
    private var pageBacks = 0

    private fun host(content: @Composable () -> Unit) {
        compose.setContent {
            FlareThemeProvider {
                BackHandler { pageBacks++ }
                content()
            }
        }
    }

    private fun open(trigger: String, title: String) {
        compose.onNodeWithText(trigger).performClick()
        compose.onNode(isDialog()).assertExists()
        compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, title)).assertIsDisplayed()
    }

    private fun closed(trigger: String, vararg expected: String) {
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.onNodeWithText(trigger).assertIsFocused()
        compose.runOnIdle {
            assertEquals(expected.toList(), picks)
            assertEquals(0, pageBacks)
        }
    }

    @Test fun selectBackAndScrollableSingleChoiceRestoreFocusWithoutPoppingThePage() {
        val choices = List(50) { FlareSelectOption(it.toString(), "Item $it", disabled = it == 1) }
        host { Select(choices, "0", title = strings.select, onChange = { picks.add(it) }) }
        open("Item 0", strings.select)
        compose.onNode(isSelected() and hasText("Item 0")).assertIsDisplayed()
        compose.onNodeWithText("Item 1").assertIsNotEnabled()
        compose.pressDialogBack()
        closed("Item 0")
        open("Item 0", strings.select)
        compose.onNode(hasScrollToIndexAction()).performScrollToIndex(choices.lastIndex)
        compose.onNodeWithText(choices.last().label).assertIsDisplayed().performClick()
        closed("Item 0", choices.last().value)
    }

    @Test fun dateBackResetsTheMonthAndOnlyAnEnabledDayCanBePicked() {
        val initial = "2024-02-28"
        val last = "2024-02-29"
        host {
            DatePicker(initial, title = strings.selectDate, min = initial, max = last, onChange = { picks.add(it) })
        }
        open(initial, strings.selectDate)
        compose.onNodeWithContentDescription(strings.nextMonth).performClick()
        compose.onNodeWithText(strings.yearMonth(2024, 3)).assertIsDisplayed()
        compose.pressDialogBack()
        closed(initial)
        open(initial, strings.selectDate)
        compose.onNodeWithContentDescription(initial).assertIsSelected()
        compose.onNodeWithContentDescription("2024-02-27").assertIsNotEnabled()
        compose.onNodeWithText(strings.today).assertIsNotEnabled()
        compose.onNodeWithContentDescription(last).performScrollTo().performClick()
        closed(initial, last)
    }

    @Test fun timeBackAndCancelDiscardDraftAndOnlyConfirmAppliesIt() {
        val initial = "07:30"
        host { TimePicker(initial, title = strings.selectTime, onChange = { picks.add(it) }) }
        open(initial, strings.selectTime)
        compose.onNodeWithText("35").performClick()
        compose.pressDialogBack()
        closed(initial)
        open(initial, strings.selectTime)
        compose.onNodeWithText("30").assertIsSelected()
        compose.onNodeWithText(strings.cancel).performClick()
        closed(initial)
        open(initial, strings.selectTime)
        compose.onNodeWithText("35").performClick()
        compose.onNodeWithText(strings.confirm).performClick()
        closed(initial, "07:35")
    }

    @Test fun escapeAndScrimCancelAndDisablingTheFieldWithdrawsItsSheet() {
        val disabled = mutableStateOf(false)
        val label = strings.selectDate
        host { DatePicker("", placeholder = label, disabled = disabled.value, onChange = { picks.add(it) }) }
        open(label, label)
        compose.onNode(isDialog()).performKeyInput { pressKey(Key.Escape) }
        closed(label)
        open(label, label)
        compose.onNodeWithContentDescription(strings.close).performSemanticsAction(
            androidx.compose.ui.semantics.SemanticsActions.OnClick,
        )
        closed(label)
        open(label, label)
        compose.runOnIdle { disabled.value = true }
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.onNodeWithText(label).assertIsNotEnabled()
        compose.runOnIdle { assertEquals(emptyList<String>(), picks) }
    }
}
