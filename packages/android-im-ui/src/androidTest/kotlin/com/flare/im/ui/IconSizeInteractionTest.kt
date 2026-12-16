package com.flare.im.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertHeightIsEqualTo
import androidx.compose.ui.test.assertWidthIsEqualTo
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class IconSizeInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()

    @Test fun phoneComposerFitsSixKeys() = checkComposer(FlareApplicationResponsiveMode.Mobile, 24.dp)
    @Test fun wideComposerKeepsDesktopGlyphs() = checkComposer(FlareApplicationResponsiveMode.Desktop, 20.dp)
    @Test fun phoneHeaderBack() = checkHeader(FlareApplicationResponsiveMode.Mobile, 24.dp)
    @Test fun wideHeaderBack() = checkHeader(FlareApplicationResponsiveMode.Desktop, 20.dp)

    @Test fun fullScreenDrawerOnlyEnlargesHeaderKeys() {
        compose.setContent {
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile) {
                FlareThemeProvider {
                    Drawer(onClose = {}, title = "Chat", showBack = true) {
                        IconButton("search", "Search", onClick = {})
                    }
                }
            }
        }
        assertGlyph(strings.back, 24.dp)
        assertGlyph(strings.close, 24.dp)
        assertGlyph("Search", 20.dp)
    }

    private fun checkComposer(mode: FlareApplicationResponsiveMode, glyph: Dp) {
        compose.setContent {
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides mode) {
                FlareThemeProvider {
                    Column(Modifier.width(320.dp).testTag("composer")) {
                        Composer(
                            onSend = {}, onAttach = {}, enableVoice = true, onVoiceSend = { _, _ -> true },
                            capabilities = FlareComposerCapabilities(
                                availableToolIds = setOf("emoji", "voice", "image", "richText", "attachments"),
                            ),
                        )
                    }
                }
            }
        }
        val labels = with(strings) { listOf(composerEmoji, composerVoice, actionImage, composerRichText, composerMore, send) }
        for (label in labels) assertGlyph(label, glyph)
        if (mode == FlareApplicationResponsiveMode.Mobile) {
            val keys = labels.map { label ->
                // The hold-to-talk mic takes the full touch target, as in the Flutter kit on Android.
                val side = if (label == strings.composerVoice) 48.dp else 44.dp
                compose.onNodeWithContentDescription(label)
                    .assertWidthIsEqualTo(side).assertHeightIsEqualTo(side).getUnclippedBoundsInRoot()
            }.sortedBy { it.left }
            val row = compose.onNodeWithTag("composer").assertWidthIsEqualTo(320.dp).getUnclippedBoundsInRoot()
            assertTrue(keys.zipWithNext().all { (a, b) -> a.right < b.left && a.top == b.top })
            assertTrue(keys.first().left >= row.left && keys.last().right <= row.right)
        }
    }

    private fun checkHeader(mode: FlareApplicationResponsiveMode, glyph: Dp) {
        compose.setContent {
            CompositionLocalProvider(LocalFlareShellResponsiveMode provides mode) {
                FlareThemeProvider {
                    FlarePageHeader("Chat", onBack = {}, subPage = true, actions = {
                        IconButton("search", "Search", onClick = {})
                    })
                }
            }
        }
        for (label in listOf(strings.back, "Search")) {
            assertGlyph(label, glyph)
            if (mode == FlareApplicationResponsiveMode.Mobile) {
                compose.onNodeWithContentDescription(label).assertWidthIsEqualTo(48.dp).assertHeightIsEqualTo(48.dp)
            }
        }
    }

    private fun assertGlyph(label: String, size: Dp) {
        compose.onNodeWithContentDescription(label, useUnmergedTree = true)
            .assertWidthIsEqualTo(size).assertHeightIsEqualTo(size)
    }
}
