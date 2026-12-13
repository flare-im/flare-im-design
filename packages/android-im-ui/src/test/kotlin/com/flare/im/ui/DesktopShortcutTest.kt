package com.flare.im.ui

import android.view.KeyEvent
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DesktopShortcutTest {
    @Test fun hardwareKeysAcceptEitherModifierAndLeaveCompositionAlone() {
        fun resolve(ctrl: Boolean = false, meta: Boolean = false, hardware: Boolean = true, composing: Boolean = false) =
            resolveHardwareShortcut(KeyEvent.KEYCODE_COMMA, ctrl, meta, hardware = hardware, composing = composing)
        assertEquals(FlareDesktopShortcutAction.OpenSettings, resolve(ctrl = true))
        assertEquals(FlareDesktopShortcutAction.OpenSettings, resolve(meta = true))
        assertNull(resolve(ctrl = true, hardware = false))
        assertNull(resolve(meta = true, composing = true))
        assertNull(resolve())
    }

    @Test fun shellActionsUseThePrimaryModifier() {
        mapOf(
            "K" to FlareDesktopShortcutAction.CommandPalette,
            "n" to FlareDesktopShortcutAction.NewConversation,
            "F" to FlareDesktopShortcutAction.Search,
            "Comma" to FlareDesktopShortcutAction.OpenSettings,
            "," to FlareDesktopShortcutAction.OpenSettings,
        ).forEach { (key, action) ->
            assertEquals(action, resolveDesktopShortcut(key, primary = true))
            assertNull(resolveDesktopShortcut(key))
            assertNull(resolveDesktopShortcut(key, primary = true, alt = true))
            assertNull(resolveDesktopShortcut(key, primary = true, shift = true))
        }
    }
}
