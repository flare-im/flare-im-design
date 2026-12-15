package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties
import kotlinx.coroutines.delay

@Composable
internal fun voiceElapsed(capture: VoiceRecorder): Int {
    var ms by remember(capture) { mutableIntStateOf(capture.durationMs) }
    LaunchedEffect(capture) {
        while (true) {
            ms = capture.durationMs
            delay(100)
        }
    }
    return ms
}

internal fun voiceCountdown(ms: Int, strings: FlareAppStrings): String? {
    val seconds = (VOICE_LIMIT_MS - ms + 999) / 1000
    return if (seconds in 1..10) strings.voiceAutoSend.replace("{seconds}", seconds.toString()) else null
}

private class VoicePosition(val x: Int, val bottom: Int, val bounds: IntRect, val inset: Int) : PopupPositionProvider {
    fun left(width: Int): Int {
        val min = bounds.left + inset
        return (x - width / 2).coerceIn(min, maxOf(min, bounds.right - width - inset))
    }

    override fun calculatePosition(
        anchorBounds: IntRect, windowSize: IntSize, layoutDirection: LayoutDirection, popupContentSize: IntSize,
    ) = IntOffset(left(popupContentSize.width), (bottom - popupContentSize.height - inset).coerceAtLeast(inset))
}

@Composable
internal fun VoiceFeedback(voice: InlineVoice, bounds: IntRect, text: String) {
    val clip = voice.clip
    val state = clip.state
    val tip = clip.tip ?: state.error
    val input = state.hold
    val mic = clip.anchor
    val lastText = remember(clip) { androidx.compose.runtime.mutableStateOf(text) }
    LaunchedEffect(text) {
        if (lastText.value != text) {
            lastText.value = text
            clip.tip = null
            state.error = null
        }
    }
    LaunchedEffect(tip) {
        if (tip != null) {
            delay(1800)
            clip.tip = null
            state.error = null
        }
    }
    if (input == null && tip == null || mic.isEmpty || bounds.isEmpty) return
    val phone = input == VoiceHold.Touch
    val colors = flareColors()
    val fill = when {
        input == null -> colors.textPrimary
        state.cancelling -> colors.error
        else -> colors.primary
    }
    val density = LocalDensity.current
    val position = VoicePosition(
        if (phone) bounds.center.x else mic.center.x,
        if (input == VoiceHold.Mouse) mic.top else bounds.top,
        bounds, with(density) { 8.dp.roundToPx() },
    )
    Popup(popupPositionProvider = position, properties = PopupProperties(focusable = false)) {
        val maxWidth = with(density) { bounds.width.toDp() - 16.dp }
        Column(Modifier.widthIn(max = maxWidth.coerceAtLeast(1.dp)), horizontalAlignment = Alignment.CenterHorizontally) {
            val bubble = Modifier.padding(bottom = 8.dp).drawBehind {
                val x = (position.x - position.left(size.width.toInt())).toFloat()
                val r = if (input == null) 6.dp.toPx() else 8.dp.toPx()
                drawPath(Path().apply {
                    moveTo(x - r, size.height - 1)
                    lineTo(x, size.height + r)
                    lineTo(x + r, size.height - 1)
                    close()
                }, fill)
            }.background(fill, RoundedCornerShape(if (input == null) 11.dp else if (phone) 24.dp else 19.dp))
            // Popup owns another AndroidComposeView. Keep the composer's font scale across that boundary.
            CompositionLocalProvider(LocalDensity provides density) {
                if (input == null) {
                    Text(tip.orEmpty(), bubble.padding(horizontal = 13.dp, vertical = 8.dp)
                        .semantics { liveRegion = LiveRegionMode.Polite },
                        color = colors.bgPrimary, fontSize = FlareSizes.fontSizeLg)
                } else {
                    VoiceCue(voice, phone, bubble)
                }
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun VoiceCue(voice: InlineVoice, phone: Boolean, modifier: Modifier) {
    val strings = LocalFlareAppStrings.current
    val colors = flareColors()
    val cancel = voice.state.cancelling
    val size = if (phone) FlareTextRoles.SubPageTitleMobile.fontSize else FlareSizes.fontSizeXl
    val capture = voice.clip.capture
    val ms = voiceElapsed(capture)
    val result = when {
        cancel -> strings.voiceReleaseCancel
        voice.blocked -> strings.voiceReleaseKeep
        else -> strings.voiceReleaseSend
    }
    val move = when {
        cancel -> if (phone) strings.voiceSlideResume else strings.voiceMoveResume
        else -> if (phone) strings.voiceSlideCancel else strings.voiceMoveCancel
    }
    val countdown = if (voice.blocked || cancel) null else voiceCountdown(ms, strings)
    val hint: @Composable () -> Unit = {
        FlowRow(
            Modifier.background(if (phone) colors.bgPrimary else Color.Transparent, RoundedCornerShape(FlareSizes.radiusCard))
                .padding(horizontal = 12.dp, vertical = 8.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp, Alignment.CenterHorizontally),
        ) {
            Text(result, Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                color = if (!phone) Color.White else if (cancel) colors.errorText else colors.textPrimary,
                fontSize = size, fontWeight = FontWeight.SemiBold)
            Text((if (cancel) "↓ " else "↑ ") + move + (countdown?.let { " · $it" } ?: ""),
                color = if (phone) colors.textSecondary else Color.White, fontSize = FlareSizes.fontSizeMd)
        }
    }
    Column(modifier.width(if (phone) 246.dp else 226.dp).padding(vertical = if (phone) 12.dp else 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        Row(Modifier.padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            if (cancel) Text("×", color = Color.White, fontSize = size)
            val quiet = flareReducedMotion() || cancel
            val levels = if (quiet) remember { capture.amplitudes } else capture.amplitudes
            VoiceWaveform(Modifier.weight(1f), 1.0, levels, accent = Color.White)
            Text(voiceClock(ms / 1000), color = Color.White, fontSize = size, fontWeight = FontWeight.Medium,
                style = TextStyle(fontFeatureSettings = "tnum"))
        }
        if (!phone) hint()
    }
    if (phone) Box(Modifier.padding(top = 12.dp)) { hint() }
}
