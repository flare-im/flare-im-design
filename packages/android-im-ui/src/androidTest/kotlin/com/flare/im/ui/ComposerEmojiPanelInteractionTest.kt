package com.flare.im.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performClick
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/**
 * FR-097: the emoji and sticker panel belonged to every app instead of the composer. The composer owns
 * it when the host does not, and a host that handles the key still gets its own.
 */
class ComposerEmojiPanelInteractionTest {
    @get:Rule val compose = createComposeRule()

    private val strings = FlareStrings()

    @Test fun aFailedStickerReplacementRemovesTheSendAction() {
        val catalog = FlareEmojiStickerCatalog
        val pack = "preview_test"
        fun register(bytes: ByteArray) {
            catalog.registerStickerPacks(listOf(FlareStickerPackRegistration(pack, "Preview", listOf(
                FlareStickerAssetRegistration("party", "file:///missing", bytes),
            ))))
        }
        val frame = android.graphics.Bitmap.createBitmap(1, 1, android.graphics.Bitmap.Config.ARGB_8888)
        val encoded = java.io.ByteArrayOutputStream()
        frame.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, encoded)
        frame.recycle()
        register(encoded.toByteArray())
        try {
            var sent = 0
            compose.setContent { MaterialTheme { FlareEmojiStickerPicker(onDismiss = {}, onSendSticker = { _, _ -> sent++ }) } }
            compose.onNodeWithContentDescription(strings.sticker).performClick()
            fun visible(label: String) = compose.onAllNodes(hasContentDescription(label)).fetchSemanticsNodes().isNotEmpty()
            compose.waitUntil(5000) { visible("Preview") }
            compose.onNodeWithContentDescription("Preview").performClick()
            compose.waitUntil(5000) { visible("Preview party") }
            compose.onNodeWithContentDescription("Preview party").assertHasClickAction().performClick()
            compose.runOnIdle { register(byteArrayOf(9)) }
            compose.waitUntil(5000) { !visible("Preview party") }
            assertEquals(1, sent)
        } finally {
            catalog.unregisterStickerPack(pack)
        }
    }

    @Test fun theComposerOpensItsOwnPanel() {
        compose.setContent { MaterialTheme { Composer(onSend = {}) } }

        // The key reports the composer's own panel state: closed, then open, then closed again.
        compose.onNodeWithContentDescription(strings.composerEmoji).assertIsOff().performClick()
        compose.waitForIdle()
        // The open panel's emoji tab reads the same name; the composer's key is the toggle.
        compose.onNode(hasContentDescription(strings.composerEmoji) and isToggleable()).assertIsOn()
        compose.onNodeWithContentDescription(strings.emojiPanelCollapse).performClick()
        compose.waitForIdle()
        compose.onNodeWithContentDescription(strings.composerEmoji).assertIsOff()
    }

    @Test fun aHostThatHandlesTheKeyKeepsItsOwnPanel() {
        var pressed = 0
        compose.setContent { MaterialTheme { Composer(onSend = {}, onEmoji = { pressed++ }) } }

        compose.onNodeWithContentDescription(strings.composerEmoji).assertHasClickAction().performClick()
        compose.waitForIdle()
        assertEquals(1, pressed)
        // The composer's own panel never opened — the key carries no open state at all, the host's panel does.
        compose.onNodeWithContentDescription(strings.composerEmoji)
            .assert(SemanticsMatcher.keyNotDefined(SemanticsProperties.ToggleableState))
    }
}
