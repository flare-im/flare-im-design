package com.flare.im.ui

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.isPrimaryPressed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.roundToIntRect
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val HOLD_MS = 280L

internal fun Modifier.dismissVoiceHint(clip: VoiceClip?): Modifier = if (clip == null) this else pointerInput(clip) {
    awaitEachGesture {
        awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
        clip.tip = null
        if (clip.state.phase == VoiceRecordingPhase.Ready) clip.state.error = null
    }
}

/** Consume the physical press before IconButton. Its click action remains available to accessibility. */
@Composable
internal fun Modifier.voiceInput(voice: InlineVoice, compact: Boolean, enabled: Boolean): Modifier {
    if (!enabled) return this
    val current by rememberUpdatedState(voice)
    val focus = remember { FocusRequester() }
    val clip = voice.clip
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val strings = LocalFlareAppStrings.current
    return focusRequester(focus).focusProperties { canFocus = true }
        .onFocusChanged {
            if (!it.hasFocus && clip.state.hold == VoiceHold.Mouse) clip.interrupt()
        }
        .onGloballyPositioned { clip.anchor = it.boundsInWindow().roundToIntRect() }
        .onPreviewKeyEvent {
            when (it.key) {
                Key.Enter, Key.NumPadEnter, Key.Spacebar -> {
                    if (it.type == KeyEventType.KeyDown && it.nativeKeyEvent.repeatCount == 0) current.start(null)
                    true
                }
                Key.Escape -> if (clip.state.hold != null) {
                    current.release(true)
                    true
                } else false
                else -> false
            }
        }
        .pointerInput(clip, compact) {
            awaitEachGesture {
                val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                down.consume()
                val mouse = down.type == PointerType.Mouse
                if (mouse && !currentEvent.buttons.isPrimaryPressed) return@awaitEachGesture
                val input = if (compact || !mouse) VoiceHold.Touch else VoiceHold.Mouse
                val generation = clip.generation
                var started = false
                val timer = scope.launch(start = CoroutineStart.UNDISPATCHED) {
                    delay(HOLD_MS)
                    if (clip.generation == generation) {
                        started = true
                        current.start(input)
                        if (mouse && clip.state.hold != null) focus.requestFocus()
                    }
                }
                try {
                    while (true) {
                        val event = awaitPointerEvent(PointerEventPass.Initial)
                        val change = event.changes.firstOrNull { it.id == down.id } ?: break
                        if (change.isConsumed || generation != clip.generation) break
                        change.consume()
                        val delta = down.position - change.position
                        if (!started && delta.getDistance() > 15.dp.toPx()) break
                        val before = clip.state.cancelling
                        if (started) clip.state.move(delta.y / density)
                        if (flareHapticCrossed(before, clip.state.cancelling)) haptics.flareHapticTick()
                        if (!change.pressed) {
                            if (started) current.release()
                            else clip.tip = if (input == VoiceHold.Touch) strings.voiceHoldTip else strings.voiceHoldMouseTip
                            break
                        }
                    }
                } finally {
                    timer.cancel()
                    if (started && clip.state.hold != null && clip.state.phase == VoiceRecordingPhase.Recording) clip.interrupt()
                }
            }
        }
}
