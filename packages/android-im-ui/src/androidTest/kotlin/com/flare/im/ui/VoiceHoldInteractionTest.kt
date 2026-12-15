package com.flare.im.ui

import android.Manifest
import android.content.Context
import android.content.ContextWrapper
import android.content.pm.PackageManager
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performMouseInput
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.Density
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.CompletableDeferred
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalTestApi::class)
class VoiceHoldInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()
    private val mic get() = compose.onNodeWithContentDescription(strings.composerVoice)
    private val tip get() = compose.onNodeWithText("按住说话，松开发送")
    private val recorder = Recorder()
    private var permissionChecks = 0
    private val sends = mutableListOf<Pair<String, Int>>()
    private val offline = mutableStateOf(false)
    private val draft = mutableStateOf("draft")
    private val chat = mutableStateOf("chat")
    private var accepted = true
    private val owner = object : LifecycleOwner {
        override val lifecycle = LifecycleRegistry.createUnsafe(this).apply { currentState = Lifecycle.State.RESUMED }
    }

    private class Recorder : VoiceRecorder {
        override var durationMs = 800
        override val amplitudes = listOf(0.3, 0.6, 0.4)
        override val path = "clip.wav"
        var starts = 0
        var pauses = 0
        private lateinit var stopped: CompletableDeferred<Unit>

        override fun begin() { stopped = CompletableDeferred() }
        override suspend fun record(context: Context) {
            starts++
            stopped.await()
        }
        override fun pause() {
            if (::stopped.isInitialized && stopped.complete(Unit)) pauses++
        }
        override fun close(keepFile: Boolean) = pause()
        fun reachLimit() {
            durationMs = VOICE_LIMIT_MS
            stopped.complete(Unit)
        }
    }

    private fun show(editing: Boolean = false, reply: FlareReplyTarget? = null, desktop: Boolean = false, scale: Float = 1f) {
        compose.setContent {
            val base = LocalContext.current
            val context = remember(base) {
                object : ContextWrapper(base) {
                    override fun checkSelfPermission(permission: String): Int {
                        if (permission != Manifest.permission.RECORD_AUDIO) return super.checkSelfPermission(permission)
                        permissionChecks++
                        return PackageManager.PERMISSION_GRANTED
                    }
                }
            }
            CompositionLocalProvider(
                LocalContext provides context,
                LocalLifecycleOwner provides owner,
                LocalDensity provides Density(LocalDensity.current.density, scale),
                LocalFlareStrings provides strings,
                LocalFlareShellResponsiveMode provides if (desktop) FlareApplicationResponsiveMode.Desktop else FlareApplicationResponsiveMode.Mobile,
                LocalVoiceRecorder provides { recorder },
            ) {
                FlareThemeProvider {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.BottomCenter) {
                        Composer(
                            value = draft.value, onValueChange = { draft.value = it },
                            enableVoice = true, conversationKey = chat.value, sendBlocked = offline.value,
                            onVoiceSend = { path, duration -> sends += path to duration; accepted },
                            editing = editing, replyTo = reply,
                            actions = listOf(FlareComposerAction("voice", label = "Voice tile", icon = "mic")),
                            onAction = { error("Voice belongs to the composer") },
                            capabilities = FlareComposerCapabilities(availableToolIds = setOf("voice", "attachments")),
                        )
                    }
                }
            }
        }
    }

    private fun hold() {
        mic.performTouchInput { down(center) }
        compose.mainClock.advanceTimeBy(300)
    }

    private fun assertNoCapture() = compose.runOnIdle {
        assertEquals(0, permissionChecks)
        assertEquals(0, recorder.starts)
        assertTrue(sends.isEmpty())
    }

    @Test fun tapKeepsFocusAndDraftAndTheTipExpires() {
        show()
        val editor = compose.onNode(hasSetTextAction(), useUnmergedTree = true)
        editor.performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused()
        mic.performTouchInput { click() }
        tip.assertIsDisplayed()
        editor.assertIsFocused()
        compose.mainClock.advanceTimeBy(1_700)
        tip.assertIsDisplayed()
        compose.mainClock.advanceTimeBy(150)
        tip.assertDoesNotExist()
        assertNoCapture()
        assertEquals("draft", draft.value)
    }

    @Test fun theNextPressOrTypingDismissesTheTip() {
        show()
        mic.performTouchInput { click() }
        tip.assertIsDisplayed()
        mic.performTouchInput { down(center) }
        tip.assertDoesNotExist()
        mic.performTouchInput { up() }
        tip.assertIsDisplayed()
        compose.runOnIdle { draft.value += "!" }
        tip.assertDoesNotExist()
        assertNoCapture()
    }

    @Test fun steadyHoldStartsAt280AndMovingBackSendsExactlyOnce() {
        show()
        compose.mainClock.autoAdvance = false
        mic.performTouchInput { down(center) }
        compose.mainClock.advanceTimeBy(279, ignoreFrameDuration = true)
        assertNoCapture()
        compose.mainClock.advanceTimeBy(1, ignoreFrameDuration = true)
        compose.mainClock.autoAdvance = true
        compose.onNodeWithText("松开发送").assertIsDisplayed()
        compose.runOnIdle {
            assertTrue(permissionChecks > 0)
            assertEquals(1, recorder.starts)
        }
        mic.performTouchInput { moveTo(center - Offset(0f, 80.dp.toPx())) }
        compose.onNodeWithText("松开发送").assertIsDisplayed()
        mic.performTouchInput { moveTo(center - Offset(0f, 81.dp.toPx())) }
        compose.onNodeWithText("松开取消").assertIsDisplayed()
        compose.onNodeWithText("滑回继续录音", substring = true).assertIsDisplayed()
        mic.performTouchInput { moveTo(center) }
        compose.onNodeWithText("松开发送").assertIsDisplayed()
        mic.performTouchInput { up() }
        compose.runOnIdle {
            assertEquals(listOf("clip.wav" to 800), sends)
            assertEquals(1, recorder.pauses)
            assertEquals("draft", draft.value)
        }
    }

    @Test fun releaseInCancelZoneDropsTheClip() {
        show()
        hold()
        mic.performTouchInput { moveTo(center - Offset(0f, 90.dp.toPx())) }
        compose.onNodeWithText("松开取消").assertIsDisplayed()
        mic.performTouchInput { up() }
        mic.assertIsDisplayed()
        compose.onNodeWithText(strings.inlineVoiceComposerResume).assertDoesNotExist()
        compose.runOnIdle { assertTrue(sends.isEmpty()) }
    }

    @Test fun largeTextScalesTheBubbleAndThePausedStatusHasItsOwnLine() {
        show(scale = 2f)
        hold()
        compose.onNodeWithText("松开发送").assertHeightIsAtLeast(32.dp)
        mic.performTouchInput { cancel() }
        val status = compose.onNodeWithText("录音已暂停").assertIsDisplayed().getUnclippedBoundsInRoot()
        val preview = compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).getUnclippedBoundsInRoot()
        assertTrue(status.bottom <= preview.top)
    }

    @Test fun releaseUnder250MsDoesNotSend() {
        recorder.durationMs = 249
        show()
        hold()
        mic.performTouchInput { up() }
        compose.onNodeWithText("说话时间太短，未发送").assertIsDisplayed()
        compose.runOnIdle { assertTrue(sends.isEmpty()) }
    }

    @Test fun offlineReleaseRetainsTheClipUntilExplicitSend() {
        offline.value = true
        show()
        hold()
        compose.onNodeWithText("松开保留").assertIsDisplayed()
        mic.performTouchInput { up() }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertIsDisplayed()
        val send = compose.onNodeWithText(strings.send)
        send.assertIsNotEnabled()
        compose.runOnIdle { offline.value = false }
        compose.runOnIdle { assertTrue(sends.isEmpty()) }
        send.performClick()
        compose.runOnIdle { assertEquals(listOf("clip.wav" to 800), sends) }
    }

    @Test fun systemCancelPausesAndDiscardNeedsConfirmation() {
        show()
        hold()
        mic.performTouchInput { cancel() }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertIsDisplayed()
        compose.runOnIdle {
            assertEquals(1, recorder.pauses)
            assertTrue(sends.isEmpty())
        }
        compose.onNodeWithText(strings.inlineVoiceComposerResume).performClick()
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPause).performClick()
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerDiscard).performClick()
        compose.onNodeWithText(strings.voiceDiscardConfirm).assertIsDisplayed()
        compose.onNodeWithText(strings.inlineVoiceComposerDiscard).performClick()
        mic.assertIsDisplayed()
        compose.runOnIdle {
            assertEquals(2, recorder.starts)
            assertTrue(sends.isEmpty())
        }
    }

    @Test fun enterStartsHandsFree() = handsFree(Key.Enter)

    @Test fun conversationSwitchOnlyRestoresTheInterruptedClipInItsOriginalChat() {
        show()
        hold()
        compose.runOnIdle { chat.value = "other" }
        mic.assertIsDisplayed()
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertDoesNotExist()
        mic.performTouchInput { up() }
        compose.runOnIdle { chat.value = "chat" }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertIsDisplayed()
        assertEquals(1, recorder.starts)
        assertEquals(1, recorder.pauses)
        assertTrue(sends.isEmpty())
    }

    @Test fun limitCountsFromTheRecorderAndUpDoesNotSendTwice() {
        recorder.durationMs = 55_000
        show()
        hold()
        compose.onNodeWithText("10 秒后自动发送", substring = true).assertIsDisplayed()
        compose.runOnIdle { recorder.reachLimit() }
        mic.performTouchInput { up() }
        compose.runOnIdle { assertEquals(listOf("clip.wav" to 65_000), sends) }
    }

    @Test fun cancelZoneWinsAtTheLimit() {
        show()
        hold()
        mic.performTouchInput { moveTo(center - Offset(0f, 81.dp.toPx())) }
        compose.runOnIdle { recorder.reachLimit() }
        mic.performTouchInput { up() }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertDoesNotExist()
        assertTrue(sends.isEmpty())
    }

    @Test fun backgroundPausesEvenWhenUpArrivesAfterReturning() {
        show()
        hold()
        compose.runOnIdle {
            owner.lifecycle.currentState = Lifecycle.State.STARTED
            owner.lifecycle.currentState = Lifecycle.State.RESUMED
        }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertIsDisplayed()
        compose.onRoot().performTouchInput { up() }
        assertEquals(1, recorder.pauses)
        assertTrue(sends.isEmpty())
    }

    @Test fun aRefusedClipIsOnlyRetriedOnExplicitSend() {
        accepted = false
        show()
        hold()
        mic.performTouchInput { up() }
        compose.onNodeWithText(strings.inlineVoiceComposerSendFailed).assertIsDisplayed()
        assertEquals(1, sends.size)
        accepted = true
        compose.onNodeWithText(strings.send).performClick()
        mic.assertIsDisplayed()
        assertEquals(2, sends.size)
        assertEquals(sends.first(), sends.last())
    }

    @Test fun mouseHasAShorterCancelDistanceAndEscapeDiscardsAfterMovingBack() {
        show(desktop = true)
        mic.performMouseInput { moveTo(center); press(); release() }
        compose.onNodeWithText("按住鼠标左键说话").assertIsDisplayed()
        assertNoCapture()
        mic.performMouseInput { press() }
        compose.mainClock.advanceTimeBy(300)
        mic.performMouseInput { moveTo(center - Offset(0f, 48.dp.toPx())) }
        compose.onNodeWithText("上移取消", substring = true).assertIsDisplayed()
        mic.performMouseInput { moveTo(center - Offset(0f, 49.dp.toPx())) }
        compose.onNodeWithText("移回继续录音", substring = true).assertIsDisplayed()
        mic.performMouseInput { moveTo(center) }
        compose.onNodeWithText("松开发送").assertIsDisplayed()
        mic.performKeyInput { pressKey(Key.Escape) }
        mic.performMouseInput { release() }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertDoesNotExist()
        assertTrue(sends.isEmpty())
    }

    @Test fun spaceStartsHandsFree() = handsFree(Key.Spacebar)
    @Test fun accessibilityStartsHandsFree() = handsFree(null)

    private fun handsFree(key: Key?) {
        show()
        if (key == null) mic.performSemanticsAction(SemanticsActions.OnClick)
        else mic.performSemanticsAction(SemanticsActions.RequestFocus).assertIsFocused().performKeyInput { pressKey(key) }
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPause).assertIsDisplayed().performClick()
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPreview).assertIsDisplayed()
        compose.runOnIdle {
            assertEquals(1, recorder.starts)
            assertTrue(sends.isEmpty())
        }
    }

    @Test fun editingPreventsRecording() {
        show(editing = true)
        assertBlocked()
    }

    @Test fun replyingPreventsRecording() {
        show(reply = FlareReplyTarget("Ivy", "Hello", "message"))
        assertBlocked()
    }

    private fun assertBlocked() {
        hold()
        mic.performTouchInput { up() }
        compose.onNodeWithText("请先完成当前编辑或回复").assertIsDisplayed()
        assertNoCapture()
    }

    @Test fun voiceTileClosesTheMenuAndShowsTheMicTip() {
        show()
        compose.onNodeWithContentDescription(strings.composerMore).performClick()
        compose.onNodeWithText("Voice tile").assertIsDisplayed().performClick()
        compose.onNodeWithText("Voice tile").assertDoesNotExist()
        tip.assertIsDisplayed()
        assertNoCapture()
    }
}
