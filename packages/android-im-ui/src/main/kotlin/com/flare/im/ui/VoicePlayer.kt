package com.flare.im.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlin.math.abs
import kotlin.math.sin
import kotlin.math.roundToInt

/** Five dp of the 44 dp play target on each side remains outside the visible disc. */
internal val voicePlayDiscSize = FlareSizes.touchTargetMin - FlareSizes.spacing2sm

/** The small play disc uses a solid triangle. Pause and retry use the registry glyphs. */
internal fun voiceControlGlyph(control: FlareIconControlSpec) =
    if (control.icon == "play") Icons.Filled.PlayArrow else flareIconVector(control.icon)

internal fun FlareColors.voiceAccent(outbound: Boolean): Color =
    if (outbound) messageOutgoingForeground else primaryText

/**
 * Rich voice playback bubble. Spec: Message/VoicePlayer.
 * [onSeek] receives a fraction for taps, horizontal drags, arrow keys and accessibility adjustments.
 * [failed] replaces the play control with a retry action and the time with a localized failure.
 */
@Composable
fun VoicePlayer(
    durationLabel: String,
    elapsedLabel: String? = null,
    progress: Double = 0.0,
    playing: Boolean = false,
    amplitudes: List<Double> = emptyList(),
    speed: Double = 1.0,
    transcript: String? = null,
    transcriptOpen: Boolean = false,
    unplayed: Boolean = false,
    outbound: Boolean = false,
    onToggle: (() -> Unit)? = null,
    onSeek: ((Double) -> Unit)? = null,
    onCycleSpeed: (() -> Unit)? = null,
    onToggleTranscript: (() -> Unit)? = null,
    failed: Boolean = false,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val control = voiceMessageControl(strings, playing, failed)
    val surface = if (LocalFlareMessageSurface.current == FlareMessageSurface.Bubble) Modifier else {
        val shape = requireNotNull(messageBubbleShape(FlareMessageSurface.Bubble, outbound))
        Modifier.clip(shape).background(if (outbound) colors.messageOutgoingBackground else colors.messageIncomingBackground)
            .padding(horizontal = 7.dp, vertical = FlareSizes.spacingXs)
    }
    val foreground = if (outbound) colors.messageOutgoingForeground else colors.textPrimary
    val accent = colors.voiceAccent(outbound)
    Column(surface, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs / 2)) {
            FlareIconControl(label = control.label, onClick = onToggle, minSize = FlareSizes.touchTargetMin) {
                Box(
                    Modifier.size(voicePlayDiscSize).clip(CircleShape).background(accent),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        voiceControlGlyph(control), null,
                        tint = if (outbound) colors.messageOutgoingBackground else colors.bgPrimary,
                        modifier = Modifier.size(FlareSizes.iconSizeMd),
                    )
                    if (unplayed && !playing) Box(
                        Modifier.align(Alignment.TopEnd).size(FlareSizes.iconSizeXs).padding(FlareSizes.spacing3xs)
                            .clip(CircleShape).background(colors.error),
                    )
                }
            }
            if (!failed) VoiceWaveform(Modifier.weight(1f), progress, amplitudes, onSeek, accent)
            Text(
                when {
                    failed -> strings.voicePlaybackFailed
                    playing && elapsedLabel != null -> elapsedLabel
                    else -> durationLabel
                },
                color = foreground, fontSize = FlareSizes.fontSizeMd,
            )
            if (!failed && onCycleSpeed != null) VoiceSpeed(speed, accent, onCycleSpeed)
        }
        if (transcript != null) VoiceTranscript(transcript, transcriptOpen, onToggleTranscript)
    }
}

@Composable
private fun VoiceSpeed(speed: Double, accent: Color, cycle: () -> Unit) {
    Box(
        Modifier.defaultMinSize(FlareSizes.touchTargetMin, FlareSizes.touchTargetMin)
            .clip(RoundedCornerShape(FlareSizes.radiusLg)).clickable(role = Role.Button, onClick = cycle),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            speed.toString().removeSuffix(".0") + "×", color = accent, fontWeight = FontWeight.Medium,
            fontSize = FlareSizes.fontSizeMd, maxLines = 1,
        )
    }
}

@Composable
private fun VoiceTranscript(transcript: String, open: Boolean, toggle: (() -> Unit)?) {
    val colors = flareColors()
    Row(
        if (toggle != null) Modifier.clickable(role = Role.Button, onClick = toggle) else Modifier,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Outlined.Description, null, tint = colors.primaryText, modifier = Modifier.size(FlareSizes.iconSizeXs))
        Spacer(Modifier.width(FlareSizes.spacingXs))
        Text(if (open) flareStrings().hideTranscript else flareStrings().showTranscript, color = colors.primaryText, fontSize = FlareSizes.fontSizeSm)
    }
    if (open) {
        Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
        Text(transcript, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, modifier = Modifier.padding(top = FlareSizes.spacing3xs))
    }
}

internal const val WAVE_SAMPLES = 32
private val defaultSamples = List(WAVE_SAMPLES) { 0.25 + 0.6 * abs(sin(it * 0.6)) }

internal fun voiceSeekFraction(x: Float, width: Int): Double =
    if (width <= 0) 0.0 else (x.toDouble() / width).coerceIn(0.0, 1.0)

/** An idle waveform dims as a whole. Once playback advances, only the remaining bars dim. */
internal fun voiceWaveBarColor(accent: Color, fraction: Double, index: Int, count: Int = WAVE_SAMPLES): Color = when {
    fraction <= 0.0 -> accent.copy(alpha = 0.76f)
    index < fraction * count -> accent
    else -> accent.copy(alpha = 0.34f)
}

internal fun voicePreviewClock(ms: Int) = "${voiceClock(ms / 1000)}.${ms / 100 % 10}"

internal fun voiceStep(fraction: Double, forward: Boolean, previewMs: Int?): Double {
    val step = if (previewMs != null && previewMs > 0) 100.0 / previewMs else 1.0 / WAVE_SAMPLES
    return (fraction + if (forward) step else -step).coerceIn(0.0, 1.0)
}

/** A drag previews the target locally. Only the release asks the media engine to seek. */
@Composable
internal fun VoiceWaveform(
    modifier: Modifier,
    progress: Double,
    amplitudes: List<Double> = emptyList(),
    onSeek: ((Double) -> Unit)? = null,
    accent: Color = flareColors().primaryText,
    previewMs: Int? = null,
) {
    val colors = flareColors()
    val samples = amplitudes.ifEmpty { defaultSamples }
    val seek by rememberUpdatedState(onSeek)
    var drag by remember { mutableStateOf<Double?>(null) }
    var focused by remember { mutableStateOf(false) }
    val fraction = (drag ?: progress).coerceIn(0.0, 1.0)
    val strings = flareStrings()
    val label = if (previewMs != null) strings.voicePreviewPosition else strings.voiceMessage
    val position = (fraction * (previewMs ?: 0)).roundToInt()
    val remaining = (previewMs ?: 0) - position
    val input = if (onSeek == null) Modifier else Modifier
        .semantics {
            contentDescription = label
            if (previewMs != null) stateDescription = strings.voicePreviewTime
                .replace("{elapsed}", voicePreviewClock(position)).replace("{remaining}", voicePreviewClock(remaining))
            progressBarRangeInfo = ProgressBarRangeInfo(fraction.toFloat(), 0f..1f, ((previewMs ?: 0) / 100 - 1).coerceAtLeast(0))
            setProgress { onSeek(it.toDouble().coerceIn(0.0, 1.0)); true }
        }
        .onKeyEvent {
            if (it.type != KeyEventType.KeyDown) return@onKeyEvent false
            val next = when (it.key) {
                Key.DirectionLeft -> voiceStep(fraction, false, previewMs)
                Key.DirectionRight -> voiceStep(fraction, true, previewMs)
                else -> return@onKeyEvent false
            }
            onSeek(next.coerceIn(0.0, 1.0))
            true
        }
        .onFocusChanged { focused = it.hasFocus }.focusable()
        .pointerInput(Unit) { detectTapGestures { seek?.invoke(voiceSeekFraction(it.x, size.width)) } }
        .pointerInput(Unit) {
            detectHorizontalDragGestures(
                onDragCancel = { drag = null },
                onDragEnd = { drag?.let { seek?.invoke(it) }; drag = null },
            ) { change, _ ->
                change.consume()
                drag = voiceSeekFraction(change.position.x, size.width)
            }
        }
    val ring = if (focused) Modifier.border(FlareSizes.componentFocusRingWidth, colors.borderSelected, RoundedCornerShape(FlareSizes.radiusSm)) else Modifier
    Column(modifier.then(ring).then(input), horizontalAlignment = Alignment.CenterHorizontally) {
        VoiceBars(samples, accent, fraction, if (previewMs != null) samples.size else WAVE_SAMPLES)
        if (previewMs != null) Text(
            "${voiceClock(position / 1000)}  −${voiceClock((remaining + 999) / 1000)}",
            Modifier.clearAndSetSemantics {}, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm,
        )
    }
}

@Composable
private fun VoiceBars(samples: List<Double>, accent: Color, fraction: Double, count: Int) {
    Canvas(Modifier.fillMaxWidth().height(FlareSizes.touchTargetMin).padding(vertical = FlareSizes.spacingSm)) {
        val step = size.width / count
        repeat(count) { i ->
            val x = (i + 0.5f) * step
            val halfHeight = center.y * samples[i % samples.size].toFloat().coerceIn(0f, 1f)
            val color = voiceWaveBarColor(accent, fraction, i, count)
            drawLine(color, Offset(x, center.y - halfHeight), Offset(x, center.y + halfHeight),
                minOf(step / 2, 4.dp.toPx()), cap = StrokeCap.Round)
        }
    }
}
