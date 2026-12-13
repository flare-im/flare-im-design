package com.flare.im.ui

import androidx.activity.ComponentActivity
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class VoicePlayerInteractionTest {
    @get:Rule val compose = createAndroidComposeRule<ComponentActivity>()
    private val strings = FlareStrings()

    private class Player : FlareVoiceEngine {
        val speeds = mutableListOf<Double>()
        val seeks = mutableListOf<Int>()
        override val positionMs get() = seeks.lastOrNull() ?: 0
        override fun open(url: String, onPrepared: (Int) -> Unit, onCompleted: () -> Unit, onError: () -> Unit) {
            onPrepared(8_000)
        }
        override fun start(speed: Double) { speeds += speed }
        override fun seekTo(positionMs: Int) { seeks += positionMs }
        override fun pause() {}
        override fun release() {}
    }

    private fun showVoice(): Player {
        val player = Player()
        val host = FlareMediaHost(FlareVoicePlayback { player })
        compose.setContent {
            FlareThemeProvider {
                CompositionLocalProvider(LocalFlareMediaHost provides host, LocalFlareMessageKey provides "voice") {
                    MessageContentView(FlareAudioContent("https://example.invalid/audio.wav", 8))
                }
            }
        }
        compose.onNodeWithContentDescription(strings.play).performClick()
        compose.onNodeWithContentDescription(strings.pause).assertIsDisplayed()
        return player
    }

    @Test fun theSpeedButtonCyclesTheCurrentMessagePlayer() {
        val player = showVoice()
        listOf("1×", "1.5×", "2×").forEach { compose.onNodeWithText(it).assertIsDisplayed().performClick() }
        compose.onNodeWithText("1×").assertIsDisplayed()
        compose.runOnIdle { assertEquals(listOf(1.0, 1.5, 2.0, 1.0), player.speeds) }
    }

    @Test fun aHorizontalDragSeeksOnceOnRelease() {
        val player = showVoice()
        compose.onNodeWithContentDescription(strings.voiceMessage).performTouchInput {
            down(Offset(width * 0.1f, center.y))
            moveTo(center)
            moveTo(Offset(width * 0.75f, center.y))
            up()
        }
        compose.runOnIdle {
            assertTrue(player.seeks.single() in 5_900..6_100)
            assertEquals(listOf(1.0), player.speeds)
        }
    }

    @Test fun readyShowsTheLimitAndReturnsToTypingWithoutStartingOrSending() {
        var backs = 0
        var sends = 0
        compose.setContent {
            FlareThemeProvider {
                InlineVoiceComposer("conversation", onKeyboard = { backs++ }, onSend = { _, _ -> sends++; true })
            }
        }
        compose.onNodeWithText("最长 65 秒").assertIsDisplayed()
        compose.onNodeWithText(strings.inlineVoiceComposerStart).assertIsDisplayed()
        compose.onNodeWithContentDescription(strings.back).performClick()
        compose.runOnIdle {
            assertEquals(1, backs)
            assertEquals(0, sends)
        }
    }
}
