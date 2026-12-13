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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlin.math.abs
import kotlin.math.sin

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
        val shape = RoundedCornerShape(
            FlareSizes.radiusBubble, FlareSizes.radiusBubble,
            if (outbound) FlareSizes.radiusBubbleTail else FlareSizes.radiusBubble,
            if (outbound) FlareSizes.radiusBubble else FlareSizes.radiusBubbleTail,
        )
        Modifier.clip(shape)
            .background(if (outbound) colors.bgSelected else colors.bgPrimary)
            .border(1.dp, if (outbound) colors.primary.copy(alpha = FlareOpacity.tintStrong) else colors.borderPrimary, shape)
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacing2xs)
    }
    Column(surface, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            FlareIconControl(label = control.label, onClick = onToggle) {
                Box(
                    Modifier.size(FlareSizes.controlHeightSm).clip(CircleShape)
                        .background(colors.primary.copy(alpha = FlareOpacity.tintWeak)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(flareIconVector(control.icon), null, tint = colors.primaryText, modifier = Modifier.size(FlareSizes.iconSizeSm))
                    if (unplayed && !playing) Box(
                        Modifier.align(Alignment.TopEnd).size(FlareSizes.iconSizeXs).padding(FlareSizes.spacing3xs)
                            .clip(CircleShape).background(colors.error),
                    )
                }
            }
            if (!failed) VoiceWaveform(Modifier.weight(1f), progress, amplitudes, onSeek)
            Text(
                when {
                    failed -> strings.voicePlaybackFailed
                    playing && elapsedLabel != null -> elapsedLabel
                    else -> durationLabel
                },
                color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm,
            )
            if (!failed && onCycleSpeed != null) VoiceSpeed(speed, onCycleSpeed)
        }
        if (transcript != null) VoiceTranscript(transcript, transcriptOpen, onToggleTranscript)
    }
}

@Composable
private fun VoiceSpeed(speed: Double, cycle: () -> Unit) {
    val colors = flareColors()
    Box(
        Modifier.defaultMinSize(FlareSizes.touchTarget, FlareSizes.touchTarget)
            .clip(CircleShape).clickable(role = Role.Button, onClick = cycle),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            speed.toString().removeSuffix(".0") + "×", color = colors.textSecondary, fontWeight = FontWeight.SemiBold,
            fontSize = FlareSizes.fontSizeSm, maxLines = 1,
            modifier = Modifier.clip(CircleShape).background(colors.textSecondary.copy(alpha = FlareOpacity.tintWeak))
                .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacing3xs),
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

/** A drag previews the target locally. Only the release asks the media engine to seek. */
@Composable
internal fun VoiceWaveform(
    modifier: Modifier,
    progress: Double,
    amplitudes: List<Double> = emptyList(),
    onSeek: ((Double) -> Unit)? = null,
) {
    val colors = flareColors()
    val samples = amplitudes.ifEmpty { defaultSamples }
    val seek by rememberUpdatedState(onSeek)
    var drag by remember { mutableStateOf<Double?>(null) }
    var focused by remember { mutableStateOf(false) }
    val fraction = (drag ?: progress).coerceIn(0.0, 1.0)
    val label = flareStrings().voiceMessage
    val input = if (onSeek == null) Modifier else Modifier
        .semantics {
            contentDescription = label
            progressBarRangeInfo = ProgressBarRangeInfo(fraction.toFloat(), 0f..1f)
            setProgress { onSeek(it.toDouble().coerceIn(0.0, 1.0)); true }
        }
        .onKeyEvent {
            if (it.type != KeyEventType.KeyDown) return@onKeyEvent false
            val next = when (it.key) {
                Key.DirectionLeft -> fraction - 1.0 / WAVE_SAMPLES
                Key.DirectionRight -> fraction + 1.0 / WAVE_SAMPLES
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
    Canvas(modifier.height(FlareSizes.touchTarget).then(ring).then(input).padding(vertical = FlareSizes.spacingSm)) {
        val step = size.width / WAVE_SAMPLES
        repeat(WAVE_SAMPLES) { i ->
            val x = (i + 0.5f) * step
            val halfHeight = center.y * samples[i % samples.size].toFloat().coerceIn(0f, 1f)
            val color = if (i < fraction * WAVE_SAMPLES) colors.primary else colors.textSecondary.copy(alpha = FlareOpacity.tintStrong)
            drawLine(color, Offset(x, center.y - halfHeight), Offset(x, center.y + halfHeight), step / 2, cap = StrokeCap.Round)
        }
    }
}
