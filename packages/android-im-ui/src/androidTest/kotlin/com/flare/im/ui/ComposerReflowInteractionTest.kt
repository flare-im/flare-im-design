package com.flare.im.ui

import android.view.View
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.focusable
import androidx.compose.material3.Text
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.click
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class ComposerReflowInteractionTest {
    @get:Rule val compose = createComposeRule()

    @OptIn(ExperimentalTestApi::class)
    @Test fun tabThenTapChangesTheTopEdgeWithoutResizingTheField() {
        val metrics = ComposerEditorMetrics()
        val before = "Before editor"
        compose.setContent {
            CompositionLocalProvider(LocalInputModeManager provides ComposerTestKeyboard) {
                Column {
                    Text(before, Modifier.focusable())
                    FlareComposerEmojiEditText(
                        value = "Draft", onValueChange = {}, enabled = true, placeholder = "", expanded = false,
                        textColor = flareColors().textPrimary, hintColor = flareColors().textTertiary,
                        fontWeight = FontWeight.Normal, fontStyle = FontStyle.Normal, textDecoration = TextDecoration.None,
                        metrics = metrics,
                    )
                }
            }
        }
        val input = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        val original = input.fetchSemanticsNode().boundsInWindow
        compose.onNodeWithText(before).performSemanticsAction(SemanticsActions.RequestFocus)
            .assertIsFocused().performKeyInput { pressKey(Key.Tab) }
        input.assertIsFocused()
        compose.runOnIdle { assertEquals(ComposerFocus.Keyboard, metrics.focus) }
        assertEquals(original, input.fetchSemanticsNode().boundsInWindow)
        input.performTouchInput { click() }
        compose.runOnIdle { assertEquals(ComposerFocus.Pointer, metrics.focus) }
        assertEquals(original, input.fetchSemanticsNode().boundsInWindow)
    }

    @Test fun reflowKeepsTheFocusedNativeEditorItsSelectionAndComposingRegion() {
        val width = mutableStateOf(900.dp)
        val draft = mutableStateOf("")
        lateinit var root: View
        compose.setContent {
            root = LocalView.current
            val density = LocalDensity.current
            CompositionLocalProvider(
                LocalDensity provides Density(density.density / 2, density.fontScale),
                LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Tablet,
            ) {
                MaterialTheme {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.BottomCenter) {
                        Composer(
                            modifier = Modifier.width(width.value),
                            value = draft.value, onValueChange = { draft.value = it },
                            onSend = {}, onImage = {}, onAttach = {},
                        )
                    }
                }
            }
        }
        val input = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        val more = compose.onNodeWithContentDescription(FlareStrings().composerMore)
        input.performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused()
        val field = compose.runOnIdle { root.findFocus() as EditText }
        val initialWidth = compose.runOnIdle { field.width }
        // Choose a real string that fits the initial field, but cannot fit after narrowing.
        val text = compose.runOnIdle {
            val count = (field.width / field.paint.measureText("M")).toInt()
            assertTrue(count >= 3)
            "M".repeat(count)
        }
        compose.runOnIdle {
            field.text.insert(0, text)
            checkNotNull(field.onCreateInputConnection(EditorInfo())).setComposingRegion(0, 2)
            field.setSelection(1, 2)
        }
        fun verify(stacked: Boolean) {
            input.assertIsFocused()
            val editor = input.fetchSemanticsNode().boundsInRoot
            val tools = more.fetchSemanticsNode().boundsInRoot
            assertEquals(stacked, editor.bottom <= tools.top)
            compose.runOnIdle {
                assertSame(field, root.findFocus())
                assertEquals(text, draft.value)
                assertEquals(text, field.text.toString())
                assertEquals(1, field.selectionStart)
                assertEquals(2, field.selectionEnd)
                assertEquals(0, BaseInputConnection.getComposingSpanStart(field.text))
                assertEquals(2, BaseInputConnection.getComposingSpanEnd(field.text))
            }
        }
        verify(false)
        compose.runOnIdle { width.value = 304.dp }
        verify(true)
        compose.runOnIdle { width.value = 900.dp }
        verify(false)
        compose.runOnIdle {
            assertEquals(initialWidth, field.width)
            field.text.append('\n')
        }
        input.assertIsFocused()
        assertTrue(input.fetchSemanticsNode().boundsInRoot.bottom <= more.fetchSemanticsNode().boundsInRoot.top)
        compose.runOnIdle { field.text.delete(text.length, text.length + 1) }
        verify(false)
    }
}
