package com.flare.im.ui

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.IntRect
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
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.awaitCancellation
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
    val voice = rememberInlineVoice(conversationKey, disabled, sendBlocked, autoSendAtLimit, messageListState, onSend, onKeyboard)
    VoiceStrip(voice, disabled, sendBlocked, onKeyboard)
}

/** A clip belongs to this Composer and conversation, even while another conversation is visible. */
internal class VoiceClip(private val create: () -> VoiceRecorder) {
    var state by mutableStateOf(VoiceRecording())
        private set
    var capture = create()
        private set
    var anchor by mutableStateOf(IntRect.Zero)

    fun reset() {
        generation++
        state = VoiceRecording()
        capture = create()
        interrupted = false
    }
    var tip by mutableStateOf<String?>(null)
    var generation = 0
    var interrupted by mutableStateOf(false)

    fun interrupt() {
        generation++
        tip = null
        if (state.phase == VoiceRecordingPhase.Recording || state.phase == VoiceRecordingPhase.Pausing) {
            interrupted = true
            pause()
        }
    }

    fun pause(discard: Boolean = false) {
        val active = state.phase == VoiceRecordingPhase.Recording
        state.pause(discard)
        if (active) capture.pause()
    }
}

internal class InlineVoice(
    val clip: VoiceClip,
    val preview: FlareVoicePlayback,
    val start: (VoiceHold?) -> Unit,
    val send: () -> Unit,
    val clear: () -> Unit,
    val blocked: Boolean,
    val autoSendAtLimit: Boolean,
) {
    val state get() = clip.state
    val showStrip get() = state.phase != VoiceRecordingPhase.Ready && state.hold == null

    fun release(cancel: Boolean = false) {
        if (state.hold == null || state.phase != VoiceRecordingPhase.Recording) return
        state.release(blocked, cancel)
        clip.capture.pause()
    }
}

@Composable
internal fun rememberInlineVoice(
    conversationKey: String,
    disabled: Boolean,
    sendBlocked: Boolean,
    autoSendAtLimit: Boolean,
    messageListState: FlareMessageListState?,
    onSend: suspend (String, Int) -> Boolean,
    onKeyboard: () -> Unit,
    conflict: Boolean = false,
    onBegin: () -> Unit = {},
): InlineVoice {
    val create = LocalVoiceRecorder.current
    val scope = rememberCoroutineScope()
    val drafts = remember { mutableMapOf<String, VoiceClip>() }
    val clip = remember(conversationKey) { drafts[conversationKey] ?: VoiceClip(create) }
    LaunchedEffect(drafts) {
        try {
            awaitCancellation()
        } finally {
            val pending = drafts.values.map { it.capture to it.state.sending }
            withContext(NonCancellable + Dispatchers.IO) {
                pending.forEach { (capture, sending) -> capture.close(keepFile = sending) }
            }
        }
    }
    val state = clip.state
    val capture = clip.capture
    val preview = rememberFlareMediaHost().voice
    val context = LocalContext.current
    val strings = flareStrings()
    val copy = LocalFlareAppStrings.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val blocked by rememberUpdatedState(disabled || sendBlocked || conflict)
    val submit by rememberUpdatedState(onSend)
    val active by rememberUpdatedState(conversationKey)
    fun clear(keepFile: Boolean) {
        drafts.remove(conversationKey)
        clip.reset()
        scope.launch(NonCancellable + Dispatchers.IO) { capture.close(keepFile) }
    }
    fun send() {
        preview.stop()
        scope.launch {
            val sent = try {
                active == conversationKey && !blocked && capture.path?.let { submit(it, state.elapsedMs) } == true
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                false
            }
            ensureActive()
            if (sent) {
                clear(true)
                if (active == conversationKey) onKeyboard()
            } else state.sendFailed(strings.inlineVoiceComposerSendFailed)
        }
    }
    val permission = key(clip) {
        rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            state.pendingPermission = false
            if (!granted) state.error = strings.inlineVoiceComposerAllowMicrophone
        }
    }
    fun start(input: VoiceHold?) {
        if (disabled || state.pendingPermission) return
        if (conflict) {
            clip.tip = copy.voiceFinishEdit
            return
        }
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            state.pendingPermission = true
            permission.launch(Manifest.permission.RECORD_AUDIO)
            return
        }
        if (!state.begin(input)) return
        drafts[conversationKey] = clip
        clip.interrupted = false
        clip.tip = null
        onBegin()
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
            else if (state.phase == VoiceRecordingPhase.Ready) {
                clear(false)
                clip.tip = if (state.cancelled) copy.voiceCancelled else copy.voiceShortNotSent
            }
        }
    }
    VoiceCaptureEffects(clip, preview, messageListState?.voice)
    LaunchedEffect(clip, disabled, conflict) {
        if (disabled || conflict) clip.interrupt()
    }
    return InlineVoice(clip, preview, ::start, { if (state.claimSend(blocked)) send() }, { clear(false) }, blocked, autoSendAtLimit)
}

@Composable
private fun VoiceCaptureEffects(clip: VoiceClip, preview: FlareVoicePlayback, playback: FlareVoicePlayback?) {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val view = LocalView.current
    DisposableEffect(lifecycle, view, clip) {
        fun interrupt() {
            preview.stop()
            clip.interrupt()
        }
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_PAUSE || event == Lifecycle.Event.ON_STOP) interrupt()
        }
        val window = view.viewTreeObserver
        val focus = android.view.ViewTreeObserver.OnWindowFocusChangeListener { if (!it) interrupt() }
        window.addOnWindowFocusChangeListener(focus)
        lifecycle.addObserver(observer)
        onDispose {
            if (window.isAlive) window.removeOnWindowFocusChangeListener(focus)
            lifecycle.removeObserver(observer)
            interrupt()
        }
    }
    val state = clip.state
    val active = state.phase == VoiceRecordingPhase.Recording || state.phase == VoiceRecordingPhase.Pausing ||
        preview.phase == FlareVoicePhase.Playing || preview.phase == FlareVoicePhase.Preparing
    DisposableEffect(playback, active) {
        playback?.setRecorderActive(active)
        onDispose { playback?.setRecorderActive(false) }
    }
}

@Composable
internal fun VoiceStrip(voice: InlineVoice, disabled: Boolean, sendBlocked: Boolean, onKeyboard: () -> Unit) {
    val clip = voice.clip
    val state = clip.state
    fun back() {
        when (state.phase) {
            VoiceRecordingPhase.Ready -> onKeyboard()
            VoiceRecordingPhase.Recording, VoiceRecordingPhase.Paused -> {
                voice.preview.stop()
                clip.pause(discard = true)
            }
            VoiceRecordingPhase.ConfirmDiscard -> state.cancelDiscard()
            VoiceRecordingPhase.Pausing, VoiceRecordingPhase.Sending -> Unit
        }
    }
    FlareNativeBackEffect(enabled = true, onBack = ::back)
    if (clip.interrupted && state.phase == VoiceRecordingPhase.Paused) {
        Text(LocalFlareAppStrings.current.voiceInterrupted, color = flareColors().textPrimary,
            fontSize = if (flareCompactOverlays()) FlareTextRoles.SubPageTitleMobile.fontSize else FlareSizes.fontSizeXl,
            modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite })
    }
    RecordingStrip(
        state, clip.capture, voice.preview, disabled, sendBlocked, voice.autoSendAtLimit,
        onBack = ::back, onStart = { voice.start(null) },
        onPause = { clip.pause() }, onDiscard = voice.clear, onSend = voice.send,
    )
}

@Composable
private fun RecordingStrip(
    state: VoiceRecording,
    capture: VoiceRecorder,
    preview: FlareVoicePlayback,
    disabled: Boolean,
    sendBlocked: Boolean,
    autoSendAtLimit: Boolean,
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
    val compact = flareCompactOverlays() || androidx.compose.ui.platform.LocalDensity.current.fontScale > 1.2f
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
                val ms = if (paused) state.elapsedMs else voiceElapsed(capture)
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    IconButton("delete", strings.inlineVoiceComposerDiscard, disabled = state.phase == VoiceRecordingPhase.Pausing,
                        customSize = FlareSizes.touchTarget, onClick = onBack)
                    RecordingWave(state, capture, preview, Modifier.weight(1f), ms)
                    if (!paused) IconButton(
                        "pause", strings.inlineVoiceComposerPause, disabled = state.phase == VoiceRecordingPhase.Pausing,
                        customSize = FlareSizes.touchTarget, onClick = onPause,
                    ) else if (!compact) RecordingActions(state, disabled, sendBlocked, onStart, onSend)
                }
                if (paused && compact) RecordingActions(state, disabled, sendBlocked, onStart, onSend)
                if (!paused && autoSendAtLimit && !sendBlocked) voiceCountdown(ms, LocalFlareAppStrings.current)?.let {
                    Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
                }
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

@Composable
private fun RecordingWave(state: VoiceRecording, capture: VoiceRecorder, preview: FlareVoicePlayback, modifier: Modifier, ms: Int) {
    val paused = state.phase == VoiceRecordingPhase.Paused
    val strings = flareStrings()
    val source = capture.path.takeIf { paused && state.elapsedMs > 0 }
    val playing = preview.phase == FlareVoicePhase.Playing || preview.phase == FlareVoicePhase.Preparing
    if (paused) IconButton(
        if (playing) "pause" else "play", strings.inlineVoiceComposerPreview,
        disabled = source == null, customSize = FlareSizes.touchTarget,
        onClick = { source?.let { preview.toggle(it, it) } },
    )
    val position = preview.positionMs
    VoiceWaveform(
        modifier, if (paused) voiceProgress(position, state.elapsedMs) else 1.0, capture.amplitudes,
        onSeek = source?.let { path -> { preview.seek(path, path, it) } },
        previewMs = state.elapsedMs.takeIf { paused },
    )
    if (!paused) Text(voiceClock(ms / 1000), Modifier.padding(horizontal = FlareSizes.spacingSm),
        fontSize = FlareSizes.fontSizeXl, color = flareColors().textSecondary, style = TextStyle(fontFeatureSettings = "tnum"))
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun RecordingActions(
    state: VoiceRecording,
    disabled: Boolean,
    sendBlocked: Boolean,
    onStart: () -> Unit,
    onSend: () -> Unit,
) {
    val strings = flareStrings()
    FlowRow(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        if (!state.atLimit) Button(
            label = strings.inlineVoiceComposerResume, variant = FlareButtonVariant.Secondary, size = FlareControlSize.Sm,
            maintainTouchTarget = true, disabled = disabled || state.pendingPermission, onClick = onStart,
        )
        Button(label = strings.send, size = FlareControlSize.Sm, maintainTouchTarget = true,
            disabled = disabled || sendBlocked || state.tooShort || state.pendingPermission, onClick = onSend)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ConfirmDiscard(onCancel: () -> Unit, onDiscard: () -> Unit) {
    val strings = flareStrings()
    FlowRow(
        Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingSm),
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        Text(strings.voiceDiscardConfirm, Modifier.fillMaxWidth(), color = flareColors().textPrimary, fontSize = FlareSizes.fontSizeXl)
        Button(label = strings.cancel, appearance = FlareButtonAppearance.Text, maintainTouchTarget = true, onClick = onCancel)
        Button(label = strings.inlineVoiceComposerDiscard, variant = FlareButtonVariant.Danger,
            size = FlareControlSize.Sm, maintainTouchTarget = true, onClick = onDiscard)
    }
}
