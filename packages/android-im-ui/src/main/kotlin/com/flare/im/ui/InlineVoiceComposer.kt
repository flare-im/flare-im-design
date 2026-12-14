package com.flare.im.ui

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Inline PCM recorder. Chat opts into [autoSendAtLimit]; a standalone capture request still needs explicit submission.
 * [sendBlocked] keeps a paused clip for retry. [messageListState] coordinates playback with the same conversation.
 */
@Composable
fun InlineVoiceComposer(
    conversationKey: String,
    disabled: Boolean = false,
    onKeyboard: () -> Unit,
    onSend: suspend (path: String, durationMs: Int) -> Boolean,
    autoSendAtLimit: Boolean = false,
    sendBlocked: Boolean = false,
    messageListState: FlareMessageListState? = null,
) {
    var attempt by remember(conversationKey) { mutableIntStateOf(0) }
    key(conversationKey, disabled, attempt) {
        val state = remember { VoiceRecording() }
        val capture = remember { VoiceCapture() }
        val preview = rememberFlareMediaHost().voice
        val context = LocalContext.current
        val strings = flareStrings()
        val lifecycle = LocalLifecycleOwner.current.lifecycle
        val scope = rememberCoroutineScope()
        val blocked by rememberUpdatedState(disabled || sendBlocked)
        val submit by rememberUpdatedState(onSend)
        fun send() {
            preview.stop()
            scope.launch {
                val sent = try {
                    !blocked && capture.path?.let { submit(it, state.elapsedMs) } == true
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    false
                }
                ensureActive()
                if (sent) onKeyboard() else state.sendFailed(strings.inlineVoiceComposerSendFailed)
            }
        }
        fun start() {
            if (disabled) return
            if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                state.error = strings.inlineVoiceComposerAllowMicrophone
                return
            }
            if (!state.begin()) return
            preview.stop()
            capture.begin()
            scope.launch {
                try {
                    capture.record(context)
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    state.captureFailed(strings.mediaUnavailableAudio, capture.path != null)
                    return@launch
                }
                val foreground = lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)
                if (state.completed(capture.durationMs, autoSendAtLimit, blocked || !foreground)) send()
            }
        }
        val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            if (state.pendingPermission) {
                state.pendingPermission = false
                if (granted) start() else state.error = strings.inlineVoiceComposerAllowMicrophone
            }
        }
        fun discard() {
            preview.stop()
            state.pause(discard = true)
            capture.pause()
        }
        fun back() {
            when (state.phase) {
                VoiceRecordingPhase.Ready -> { state.pendingPermission = false; onKeyboard() }
                VoiceRecordingPhase.Recording, VoiceRecordingPhase.Paused -> discard()
                VoiceRecordingPhase.ConfirmDiscard -> state.cancelDiscard()
                VoiceRecordingPhase.Pausing, VoiceRecordingPhase.Sending -> Unit
            }
        }
        FlareNativeBackEffect(enabled = true, onBack = ::back)
        VoiceCaptureEffects(state, capture, preview, messageListState?.voice)
        RecordingStrip(
            state, capture, preview, disabled, sendBlocked,
            onBack = ::back,
            onStart = {
                if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) start()
                else if (!state.pendingPermission) {
                    state.pendingPermission = true
                    permission.launch(Manifest.permission.RECORD_AUDIO)
                }
            },
            onPause = { state.pause(); capture.pause() },
            onDiscard = { attempt++ },
            onSend = { if (state.claimSend(blocked)) send() },
        )
    }
}

@Composable
private fun VoiceCaptureEffects(
    state: VoiceRecording,
    capture: VoiceCapture,
    preview: FlareVoicePlayback,
    playback: FlareVoicePlayback?,
) {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(lifecycle, capture) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_STOP && state.phase == VoiceRecordingPhase.Recording) {
                state.pause()
                capture.pause()
            }
        }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer); capture.pause() }
    }
    val active = state.phase == VoiceRecordingPhase.Recording || state.phase == VoiceRecordingPhase.Pausing ||
        preview.phase == FlareVoicePhase.Playing || preview.phase == FlareVoicePhase.Preparing
    DisposableEffect(playback, active) {
        playback?.setRecorderActive(active)
        onDispose { playback?.setRecorderActive(false) }
    }
    LaunchedEffect(capture) {
        try {
            awaitCancellation()
        } finally {
            withContext(NonCancellable + Dispatchers.IO) { capture.close(keepFile = state.sending) }
        }
    }
}

@Composable
private fun RecordingStrip(
    state: VoiceRecording,
    capture: VoiceCapture,
    preview: FlareVoicePlayback,
    disabled: Boolean,
    sendBlocked: Boolean,
    onBack: () -> Unit,
    onStart: () -> Unit,
    onPause: () -> Unit,
    onDiscard: () -> Unit,
    onSend: () -> Unit,
) = Column {
    val strings = flareStrings()
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusCard)
    val paused = state.phase == VoiceRecordingPhase.Paused
    val compact = flareCompactOverlays()
    Column(
        Modifier.fillMaxWidth().border(1.dp, colors.borderPrimary, shape).background(colors.bgPrimary, shape)
            .padding(horizontal = FlareSizes.spacingXs, vertical = FlareSizes.spacing2xs)
            .onPreviewKeyEvent {
                if (it.key != Key.Escape || it.type != KeyEventType.KeyDown) false else { onBack(); true }
            },
    ) {
        when (state.phase) {
            VoiceRecordingPhase.Ready -> Row(
                Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
            ) {
                IconButton("keyboard", strings.back, customSize = FlareSizes.touchTarget, onClick = onBack)
                Text(voiceLimitLabel(strings), Modifier.weight(1f), color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
                Button(
                    label = strings.inlineVoiceComposerStart, icon = "mic", size = FlareControlSize.Sm,
                    maintainTouchTarget = true, disabled = disabled || state.pendingPermission, onClick = onStart,
                )
            }
            VoiceRecordingPhase.ConfirmDiscard -> ConfirmDiscard(onCancel = state::cancelDiscard, onDiscard = onDiscard)
            VoiceRecordingPhase.Sending -> Button(label = strings.messageSending, loading = true, block = true)
            else -> {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    IconButton("delete", strings.inlineVoiceComposerDiscard, disabled = state.phase == VoiceRecordingPhase.Pausing,
                        customSize = FlareSizes.touchTarget, onClick = onBack)
                    RecordingWave(state, capture, preview, Modifier.weight(1f))
                    if (!paused) IconButton(
                        "pause", strings.inlineVoiceComposerPause, disabled = state.phase == VoiceRecordingPhase.Pausing,
                        customSize = FlareSizes.touchTarget, onClick = onPause,
                    ) else if (!compact) RecordingActions(state, disabled, sendBlocked, onStart, onSend)
                }
                if (paused && compact) RecordingActions(state, disabled, sendBlocked, onStart, onSend)
            }
        }
        val error = when {
            state.phase == VoiceRecordingPhase.ConfirmDiscard -> null
            state.error != null -> state.error
            state.tooShort -> strings.voiceTooShort
            preview.phase == FlareVoicePhase.Failed -> strings.voicePlaybackFailed
            else -> null
        }
        if (error != null) Text(
            error, color = colors.errorText, fontSize = FlareSizes.fontSizeSm,
            modifier = Modifier.padding(horizontal = FlareSizes.spacingSm).semantics { liveRegion = LiveRegionMode.Polite },
        )
    }
    // The local recording survives the outage in this panel. Keep this note
    // visible beside a too-short clip or a failed preview, too.
    if (sendBlocked && state.phase != VoiceRecordingPhase.ConfirmDiscard) Text(
        strings.inlineVoiceComposerOffline, color = colors.warningText, fontSize = FlareSizes.fontSizeSm,
        textAlign = TextAlign.Center,
        modifier = Modifier.fillMaxWidth().semantics { liveRegion = LiveRegionMode.Polite },
    )
}

private const val VOICE_DISPLAY_TICK_MS = 100L

@Composable
private fun RecordingWave(state: VoiceRecording, capture: VoiceCapture, preview: FlareVoicePlayback, modifier: Modifier) {
    val paused = state.phase == VoiceRecordingPhase.Paused
    val strings = flareStrings()
    val source = capture.path.takeIf { paused && state.elapsedMs > 0 }
    val playing = preview.phase == FlareVoicePhase.Playing || preview.phase == FlareVoicePhase.Preparing
    var elapsed by remember { mutableIntStateOf(state.elapsedMs) }
    LaunchedEffect(paused) {
        while (!paused) {
            elapsed = capture.durationMs
            delay(VOICE_DISPLAY_TICK_MS)
        }
    }
    if (paused) IconButton(
        if (playing) "pause" else "play", strings.inlineVoiceComposerPreview,
        disabled = source == null, customSize = FlareSizes.touchTarget,
        onClick = { source?.let { preview.toggle(it, it) } },
    )
    val position = preview.positionMs
    VoiceWaveform(
        modifier, if (paused) voiceProgress(position, state.elapsedMs) else 1.0, capture.amplitudes,
        onSeek = source?.let { path -> { preview.seek(path, path, it) } },
    )
    val time = when {
        paused && (playing || position > 0) -> voiceRemainingLabel(strings, state.elapsedMs, position)
        paused -> voiceClock(state.elapsedMs / 1000)
        else -> voiceClock(elapsed / 1000)
    }
    Text(time, Modifier.padding(horizontal = FlareSizes.spacingSm), fontSize = FlareSizes.fontSizeLg, color = flareColors().textSecondary)
}

@Composable
private fun RecordingActions(
    state: VoiceRecording,
    disabled: Boolean,
    sendBlocked: Boolean,
    onStart: () -> Unit,
    onSend: () -> Unit,
) {
    val strings = flareStrings()
    Row(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm), verticalAlignment = Alignment.CenterVertically) {
        if (!state.atLimit) Button(
            label = strings.inlineVoiceComposerResume, variant = FlareButtonVariant.Secondary, size = FlareControlSize.Sm,
            maintainTouchTarget = true, disabled = disabled || state.pendingPermission, onClick = onStart,
        )
        Button(label = strings.send, size = FlareControlSize.Sm, maintainTouchTarget = true,
            disabled = disabled || sendBlocked || state.tooShort || state.pendingPermission, onClick = onSend)
    }
}

@Composable
private fun ConfirmDiscard(onCancel: () -> Unit, onDiscard: () -> Unit) {
    val strings = flareStrings()
    Row(
        Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingSm), verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        Text(strings.voiceDiscardConfirm, Modifier.weight(1f), color = flareColors().textPrimary, fontSize = FlareSizes.fontSizeLg)
        Button(label = strings.cancel, appearance = FlareButtonAppearance.Text, onClick = onCancel)
        Button(label = strings.inlineVoiceComposerDiscard, variant = FlareButtonVariant.Danger,
            size = FlareControlSize.Sm, maintainTouchTarget = true, onClick = onDiscard)
    }
}
