package com.flare.im.ui

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Semantic tone of a [StatusBanner]. */
enum class FlareStatusTone { Info, Success, Warning, Danger, Neutral }

/** Reserve the action's whole hit area in the strip, including in the desktop inbox pane. */
internal class StatusStripLayout(phone: Boolean) {
    val horizontalInset = FlareSizes.spacingLg
    val verticalInset = 9.dp
    val actionMinWidth = FlareSizes.touchTarget
    val actionMinHeight = if (phone) FlareSizes.touchTargetMin else FlareSizes.controlHeightMd
}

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
    /** Cut the words short after this many lines (the connection strip keeps to one). */
    maxLines: Int = Int.MAX_VALUE,
    modifier: Modifier = Modifier,
) {
    val colors = flareColors()
    if (LocalAuthLayout.current != null) {
        AuthStatusBanner(text, tone, dot, actionText, onAction, actionDisabled, onDismiss.takeIf { dismissible })
        return
    }
    val toneColor = statusToneColor(colors, tone)
    val layout = if (strip && tone == FlareStatusTone.Neutral) StatusStripLayout(flareCompactOverlays()) else null
    val shape = if (strip) RectangleShape else RoundedCornerShape(FlareSizes.radiusLg)
    val hairline = toneColor.copy(alpha = 0.24f)
    Row(
        modifier = modifier
            // 浮层形态：色调 10% 单独用在内容之上是透的，底下的字会透上来 ——
            // 所以把色调压在一层不透明面上，再加一点高度表明它在页面之上。
            .then(if (floating) Modifier.shadow(6.dp, shape, clip = false) else Modifier)
            .clip(shape)
            .then(if (floating) Modifier.background(colors.bgElevated) else Modifier)
            .background(if (layout != null) colors.bgSecondary else toneColor.copy(alpha = 0.10f))
            .then(
                if (layout != null) Modifier else if (strip) {
                    Modifier.drawBehind {
                        val y = size.height - 0.5.dp.toPx()
                        drawLine(hairline, Offset(0f, y), Offset(size.width, y), strokeWidth = 1.dp.toPx())
                    }
                } else {
                    Modifier.border(1.dp, hairline, shape)
                },
            )
            .padding(horizontal = layout?.horizontalInset ?: FlareSizes.spacingMd,
                vertical = layout?.verticalInset ?: FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (dot && layout == null) {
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
            fontSize = if (layout != null) FlareSizes.fontSizeLg else FlareSizes.fontSizeMd,
            lineHeight = if (layout != null) FlareSizes.fontSizeLg * 1.55f else FlareSizes.fontSizeMd * 1.48f,
            maxLines = maxLines,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        if (!actionText.isNullOrBlank() && onAction != null) {
            Spacer(Modifier.width(if (layout != null) FlareSizes.spacing2sm else FlareSizes.spacingSm))
            if (layout != null) Box(
                Modifier.sizeIn(minWidth = layout.actionMinWidth, maxWidth = 160.dp, minHeight = layout.actionMinHeight)
                    .clickable(enabled = !actionDisabled, role = androidx.compose.ui.semantics.Role.Button, onClick = onAction),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    actionText, color = if (actionDisabled) colors.textTertiary else colors.primaryText,
                    fontSize = FlareSizes.fontSizeLg, lineHeight = FlareSizes.fontSizeLg * 1.55f,
                    fontWeight = FontWeight.Medium,
                )
            } else TextButton(onClick = onAction, enabled = !actionDisabled, modifier = Modifier.widthIn(max = 160.dp).defaultMinSize(minWidth = 48.dp, minHeight = 48.dp)) {
                Text(actionText, color = if (actionDisabled) colors.textTertiary else colors.textPrimary, fontSize = FlareSizes.fontSizeMd.value.sp)
            }
        }
        if (dismissible && onDismiss != null) {
            IconButton(icon = "close", contentDescription = flareStrings().close, size = FlareControlSize.Sm, onClick = onDismiss)
        }
    }
}

@Composable
private fun AuthStatusBanner(
    text: String, tone: FlareStatusTone, dot: Boolean, actionText: String?, onAction: (() -> Unit)?,
    actionDisabled: Boolean, onDismiss: (() -> Unit)?,
) {
    val colors = flareColors()
    val action = !actionText.isNullOrBlank() && onAction != null
    val pending = action && tone == FlareStatusTone.Info
    val (icon, ink) = when (tone) {
        FlareStatusTone.Success -> "success" to colors.authSuccess
        FlareStatusTone.Danger -> "error" to colors.errorText
        FlareStatusTone.Warning -> "warning" to colors.warningText
        else -> "info" to if (pending) colors.textPrimary else colors.textSecondary
    }
    val base = Modifier.fillMaxWidth().semantics { liveRegion = LiveRegionMode.Polite }
    val font = if (pending) FlareSizes.fontSizeLg else FlareSizes.fontSizeXl
    Row(
        modifier = if (!pending) base else base.background(colors.bgSecondary, RoundedCornerShape(FlareSizes.radiusLg))
            .padding(start = FlareSizes.spacingMd, top = 3.dp, bottom = 3.dp),
        verticalAlignment = if (action) Alignment.CenterVertically else Alignment.Top,
    ) {
        if (dot && !pending) {
            Box(Modifier.padding(top = 2.dp)) { FlareIcon(icon, FlareSizes.iconSizeSm, ink) }
            Spacer(Modifier.width(7.dp))
        }
        Text(text, color = ink, fontSize = font, lineHeight = font * 1.5f,
            letterSpacing = 0.sp, modifier = Modifier.weight(1f))
        if (action) {
            Box(Modifier.widthIn(max = 140.dp)) {
                Button(actionText, variant = FlareButtonVariant.Text, appearance = FlareButtonAppearance.Text,
                    disabled = actionDisabled, onClick = onAction)
            }
        }
        if (onDismiss != null) IconButton(icon = "close", contentDescription = flareStrings().close, onClick = onDismiss)
    }
}

internal fun statusToneColor(colors: FlareColors, tone: FlareStatusTone): Color = when (tone) {
    FlareStatusTone.Info -> colors.info
    FlareStatusTone.Success -> colors.success
    FlareStatusTone.Warning -> colors.warning
    FlareStatusTone.Danger -> colors.error
    FlareStatusTone.Neutral -> colors.textSecondary
}
