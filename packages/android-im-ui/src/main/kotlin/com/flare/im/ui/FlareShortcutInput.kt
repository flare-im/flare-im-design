package com.flare.im.ui

import android.os.Build
import android.view.KeyEvent
import android.view.View
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.InputConnection
import android.view.inputmethod.InputConnectionWrapper
import android.view.inputmethod.TextAttribute
import android.widget.EditText
import androidx.annotation.RequiresApi
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.platform.InterceptPlatformTextInput
import androidx.compose.ui.platform.PlatformTextInputInterceptor

/**
 * One window's IME guard. Compose fields have an InputConnection, while a native editor (such as
 * the emoji composer) carries composing spans on its own editable. Neither path stores the text.
 */
class FlareShortcutInput internal constructor() {
    internal var connection: ShortcutConnection? = null

    fun resolve(event: KeyEvent, focus: View?): FlareDesktopShortcutAction? {
        if (event.action != KeyEvent.ACTION_DOWN || event.repeatCount != 0) return null
        val composing = (focus as? EditText)?.editableText?.let {
            BaseInputConnection.getComposingSpanStart(it) >= 0
        } ?: (connection?.composing == true)
        return resolveHardwareShortcut(
            event.keyCode, ctrl = event.isCtrlPressed, meta = event.isMetaPressed,
            alt = event.isAltPressed, shift = event.isShiftPressed, composing = composing,
            hardware = event.flags and KeyEvent.FLAG_SOFT_KEYBOARD == 0 && event.device?.isVirtual == false,
        )
    }
}

internal fun resolveHardwareShortcut(
    keyCode: Int, ctrl: Boolean = false, meta: Boolean = false, alt: Boolean = false,
    shift: Boolean = false, composing: Boolean, hardware: Boolean,
): FlareDesktopShortcutAction? {
    if (!hardware || composing) return null
    val code = when (keyCode) {
        KeyEvent.KEYCODE_K -> "k"
        KeyEvent.KEYCODE_N -> "n"
        KeyEvent.KEYCODE_F -> "f"
        KeyEvent.KEYCODE_COMMA -> "comma"
        KeyEvent.KEYCODE_ESCAPE -> "escape"
        else -> return null
    }
    return resolveDesktopShortcut(code, ctrl || meta, alt, shift)
}

internal class ShortcutConnection(target: InputConnection) : InputConnectionWrapper(target, false) {
    var composing = false
        private set

    override fun setComposingText(text: CharSequence?, newCursorPosition: Int): Boolean =
        super.setComposingText(text, newCursorPosition).also { composing = it && !text.isNullOrEmpty() }

    override fun setComposingRegion(start: Int, end: Int): Boolean =
        super.setComposingRegion(start, end).also { composing = it && start != end }

    override fun finishComposingText(): Boolean =
        super.finishComposingText().also { composing = false }

    override fun commitText(text: CharSequence?, newCursorPosition: Int): Boolean =
        super.commitText(text, newCursorPosition).also { composing = false }

    // Modern IMEs can bypass the two-argument methods. Forward attributes unchanged.
    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    override fun setComposingText(text: CharSequence, newCursorPosition: Int, textAttribute: TextAttribute?): Boolean =
        super.setComposingText(text, newCursorPosition, textAttribute).also { composing = it && text.isNotEmpty() }

    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    override fun setComposingRegion(start: Int, end: Int, textAttribute: TextAttribute?): Boolean =
        super.setComposingRegion(start, end, textAttribute).also { composing = it && start != end }

    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    override fun commitText(text: CharSequence, newCursorPosition: Int, textAttribute: TextAttribute?): Boolean =
        super.commitText(text, newCursorPosition, textAttribute).also { composing = false }

    @RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
    override fun replaceText(
        start: Int, end: Int, text: CharSequence, newCursorPosition: Int, textAttribute: TextAttribute?,
    ): Boolean = super.replaceText(start, end, text, newCursorPosition, textAttribute).also { composing = false }
}

/** Tracks IME composition for an activity's hardware shortcut handler. */
@OptIn(ExperimentalComposeUiApi::class)
@Composable
fun FlareShortcutInputScope(content: @Composable (FlareShortcutInput) -> Unit) {
    val guard = remember { FlareShortcutInput() }
    val interceptor = remember {
        PlatformTextInputInterceptor { request, next ->
            var current: ShortcutConnection? = null
            try {
                next.startInputMethod { editor ->
                    ShortcutConnection(request.createInputConnection(editor)).also {
                        current = it
                        guard.connection = it
                    }
                }
            } finally {
                if (guard.connection === current) guard.connection = null
            }
        }
    }
    InterceptPlatformTextInput(interceptor) { content(guard) }
}
