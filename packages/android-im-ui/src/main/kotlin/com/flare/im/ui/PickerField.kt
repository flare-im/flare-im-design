package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

internal enum class PickerFieldKind(val minWidth: Dp, val icon: String? = null) {
    Select(FlareSizes.componentSelectFieldMinWidth),
    Time(FlareSizes.componentTimeFieldMinWidth, "clock"),
    Date(FlareSizes.componentDateFieldMinWidth, "calendar"),
}

/** Keeps the opener focused in its own window while the kit sheet owns input in the foreground. */
@Composable
internal fun PickerField(
    label: String?,
    placeholder: String?,
    size: FlareControlSize,
    disabled: Boolean,
    kind: PickerFieldKind,
    sheet: @Composable (dismiss: () -> Unit) -> Unit,
) {
    val colors = flareColors()
    val icon = kind.icon
    val focus = remember { FocusRequester() }
    var focused by remember { mutableStateOf(false) }
    var open by remember(disabled) { mutableStateOf(false) }
    val active = !disabled && (open || focused)
    val shape = RoundedCornerShape(FlareSizes.radiusLg)
    Row(
        Modifier.sizeIn(minWidth = kind.minWidth, minHeight = size.visualHeight())
            .drawBehind {
                if (active) {
                    val width = FlareSizes.componentFocusRingWidth.toPx()
                    drawRoundRect(
                        colors.focusRing, topLeft = Offset(-width / 2, -width / 2),
                        size = Size(this.size.width + width, this.size.height + width),
                        cornerRadius = CornerRadius(FlareSizes.radiusLg.toPx() + width / 2),
                        style = Stroke(width),
                    )
                }
            }
            .clip(shape).background(colors.bgSecondary)
            .border(1.dp, if (active) colors.borderSelected else colors.borderPrimary, shape)
            .flareDimmed(if (disabled) FlareOpacity.disabled else 1f)
            .focusRequester(focus).focusProperties { canFocus = !disabled }
            .onFocusChanged { focused = it.isFocused }
            .clickable(enabled = !disabled, role = Role.Button) {
                focus.requestFocus()
                open = true
            }
            .padding(horizontal = size.fieldInset),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        if (icon != null) FlareIcon(icon, FlareSizes.iconSizeSm, colors.textTertiary)
        Text(
            label ?: placeholder.orEmpty(), color = if (label != null) colors.textPrimary else colors.textTertiary,
            fontSize = size.fieldFont, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = icon == null),
        )
        if (icon == null) FlareIcon(if (open) "chevron-up" else "chevron-down", FlareSizes.iconSizeSm, colors.textTertiary)
    }
    if (open) sheet { open = false }
}

/** Cancel always comes before the primary choice, including on a narrow or short display. */
@Composable
internal fun PickerActions(
    cancelLabel: String,
    actionLabel: String,
    onDismiss: () -> Unit,
    enabled: Boolean = true,
    onAction: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacing2sm),
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        Box(Modifier.weight(1f)) {
            Button(label = cancelLabel, variant = FlareButtonVariant.Secondary, block = true, onClick = onDismiss)
        }
        Box(Modifier.weight(1f)) {
            Button(label = actionLabel, disabled = !enabled, block = true, onClick = onAction)
        }
    }
}
