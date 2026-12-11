package com.flare.im.ui

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.TextButton
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Semantic tone of a [StatusBanner]. */
enum class FlareStatusTone { Info, Success, Warning, Danger, Neutral }

/**
 * A compact status strip (connection / sync / runtime state) with an optional
 * pulsing dot and an optional inline action. Spec: General/StatusBanner
 * (`StatusBanner`). [dismissible] draws a close key (named `close`) that calls [onDismiss]; the host removes the
 * banner and remembers it (R8 of docs/plugin-experience.md: an action's failure). [strip] draws it as a strip across
 * the window above the page (the shell's connection notice): no corner radius and only a bottom hairline, not a card
 * floating in the page (Vue `FlareConnectionNotice`).
 */
@Composable
fun StatusBanner(
    text: String,
    tone: FlareStatusTone = FlareStatusTone.Info,
    dot: Boolean = true,
    pulse: Boolean = false,
    actionText: String? = null,
    onAction: (() -> Unit)? = null,
    floating: Boolean = false,
    strip: Boolean = false,
    dismissible: Boolean = false,
    onDismiss: (() -> Unit)? = null,
    actionDisabled: Boolean = false,
) {
    val colors = flareColors()
    val toneColor = statusToneColor(colors, tone)
    val shape = if (strip) RectangleShape else RoundedCornerShape(FlareSizes.radiusLg)
    val hairline = toneColor.copy(alpha = 0.24f)
    Row(
        modifier = Modifier
            // 浮层形态：色调 10% 单独用在内容之上是透的，底下的字会透上来 ——
            // 所以把色调压在一层不透明面上，再加一点高度表明它在页面之上。
            .then(if (floating) Modifier.shadow(6.dp, shape, clip = false) else Modifier)
            .clip(shape)
            .then(if (floating) Modifier.background(colors.bgElevated) else Modifier)
            .background(toneColor.copy(alpha = 0.10f))
            .then(
                if (strip) {
                    Modifier.drawBehind {
                        val y = size.height - 0.5.dp.toPx()
                        drawLine(hairline, Offset(0f, y), Offset(size.width, y), strokeWidth = 1.dp.toPx())
                    }
                } else {
                    Modifier.border(1.dp, hairline, shape)
                },
            )
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (dot) {
            val dotAlpha = if (pulse) {
                val transition = rememberInfiniteTransition(label = "status-pulse")
                val a by transition.animateFloat(
                    initialValue = 1f,
                    targetValue = 0.35f,
                    animationSpec = infiniteRepeatable(
                        animation = tween(700),
                        repeatMode = RepeatMode.Reverse,
                    ),
                    label = "status-pulse-alpha",
                )
                a
            } else {
                1f
            }
            Spacer(
                Modifier
                    .size(FlareSizes.spacingSm)
                    .alpha(dotAlpha)
                    .clip(CircleShape)
                    .background(toneColor),
            )
            Spacer(Modifier.width(FlareSizes.spacingSm))
        }
        Text(
            text,
            color = colors.textPrimary,
            fontSize = FlareSizes.fontSizeMd.value.sp,
            modifier = Modifier.weight(1f),
        )
        if (!actionText.isNullOrBlank() && onAction != null) {
            Spacer(Modifier.width(FlareSizes.spacingSm))
            TextButton(onClick = onAction, enabled = !actionDisabled, modifier = Modifier.widthIn(max = 160.dp).defaultMinSize(minWidth = 48.dp, minHeight = 48.dp)) {
                Text(actionText, color = if (actionDisabled) colors.textTertiary else colors.textPrimary, fontSize = FlareSizes.fontSizeMd.value.sp)
            }
        }
        if (dismissible && onDismiss != null) {
            IconButton(icon = "close", contentDescription = flareStrings().close, size = FlareControlSize.Sm, onClick = onDismiss)
        }
    }
}

internal fun statusToneColor(colors: FlareColors, tone: FlareStatusTone): Color = when (tone) {
    FlareStatusTone.Info -> colors.info
    FlareStatusTone.Success -> colors.success
    FlareStatusTone.Warning -> colors.warning
    FlareStatusTone.Danger -> colors.error
    FlareStatusTone.Neutral -> colors.textSecondary
}
