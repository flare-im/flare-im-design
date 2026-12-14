package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Remove
import androidx.compose.material.icons.outlined.Star
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material3.Icon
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
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlin.math.max
import kotlin.math.round

// MARK: - Textarea

/** Multi-line input — token container, optional char counter. Spec: Form/Textarea. */
@Composable
fun Textarea(
    value: String,
    placeholder: String? = null,
    size: FlareControlSize = FlareControlSize.Md,
    rows: Int = 3,
    maxRows: Int = 0,
    showCount: Boolean = false,
    maxlength: Int? = null,
    disabled: Boolean = false,
    onChange: ((String) -> Unit)? = null,
    /** The value is wrong: the field's edge takes the error colour (the form says why under it). */
    error: Boolean = false,
) {
    TextareaField(
        value, placeholder, size, rows, maxRows, showCount, maxlength, disabled,
        onChange = onChange, error = error,
    )
}

internal fun textareaSubmitKey(key: Key, ctrl: Boolean, meta: Boolean, composing: Boolean): Boolean =
    !composing && (ctrl || meta) && (key == Key.Enter || key == Key.NumPadEnter)

/** The controlled text stays in the host. Keep selection and IME state with the actual input. */
@Composable
internal fun TextareaField(
    value: String,
    placeholder: String?,
    size: FlareControlSize,
    rows: Int,
    maxRows: Int,
    showCount: Boolean,
    maxlength: Int?,
    disabled: Boolean,
    onChange: ((String) -> Unit)?,
    error: Boolean = false,
    inputModifier: Modifier = Modifier,
    onSubmit: (() -> Unit)? = null,
) {
    val colors = flareColors()
    var focused by remember { mutableStateOf(false) }
    var draft by remember { mutableStateOf(TextFieldValue(value)) }
    val field = if (draft.text == value) draft else TextFieldValue(value)
    val font = size.fieldFont
    val lineHeight = font * FlareSizes.lineHeightNormal
    val vertical = when (size) {
        FlareControlSize.Sm -> FlareSizes.spacingSm
        FlareControlSize.Md -> FlareSizes.spacing2sm
        FlareControlSize.Lg -> FlareSizes.spacingMd
    }
    val shape = RoundedCornerShape(FlareSizes.radiusLg)
    val ringColor = colors.focusRing
    val ringRadius = FlareSizes.radiusLg
    val limit = if (maxRows > 0) maxRows else Int.MAX_VALUE

    Box(
        Modifier.fillMaxWidth()
            .drawBehind {
                if (focused) {
                    val ring = FlareSizes.componentFocusRingWidth.toPx()
                    val bounds = this.size
                    drawRoundRect(
                        color = ringColor,
                        topLeft = Offset(-ring / 2f, -ring / 2f),
                        size = Size(bounds.width + ring, bounds.height + ring),
                        cornerRadius = CornerRadius(ringRadius.toPx() + ring / 2f),
                        style = Stroke(width = ring),
                    )
                }
            }
            .clip(shape)
            .background(if (focused) colors.bgPrimary else colors.bgSecondary)
            .border(1.dp, if (error) colors.error else if (focused) colors.borderSelected else colors.borderPrimary, shape)
            .flareDimmed(if (disabled) FlareOpacity.disabled else 1f)
            .padding(horizontal = size.fieldInset, vertical = vertical),
    ) {
        BasicTextField(
            value = field,
            onValueChange = { next ->
                if (!disabled) {
                    val text = composerTextWithinLimit(next.text, maxlength)
                    draft = if (next.text == text) next else next.copy(text = text)
                    if (text != value) onChange?.invoke(text)
                }
            },
            enabled = !disabled,
            minLines = rows.coerceIn(1, limit),
            maxLines = limit,
            textStyle = TextStyle(color = colors.textPrimary, fontSize = font, lineHeight = lineHeight),
            cursorBrush = SolidColor(colors.primary),
            modifier = inputModifier.fillMaxWidth().onFocusChanged { focused = it.isFocused }
                .onPreviewKeyEvent { event ->
                    val submit = !disabled && onSubmit != null &&
                        textareaSubmitKey(event.key, event.isCtrlPressed, event.isMetaPressed, field.composition != null)
                    if (submit && event.type == KeyEventType.KeyDown && event.nativeKeyEvent.repeatCount == 0) onSubmit?.invoke()
                    submit
                },
            decorationBox = { inner ->
                if (value.isEmpty() && placeholder != null) {
                    Text(placeholder, color = colors.textTertiary, fontSize = font, lineHeight = lineHeight)
                }
                inner()
            },
        )
        if (showCount) {
            val count = value.length
            Text(
                if (maxlength != null) "$count / $maxlength" else "$count",
                color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm,
                modifier = Modifier.align(Alignment.BottomEnd),
            )
        }
    }
}

// MARK: - Stepper

/** −/+ numeric stepper. Spec: Form/Stepper. */
@Composable
fun Stepper(
    value: Int,
    min: Int = 0,
    max: Int = Int.MAX_VALUE,
    step: Int = 1,
    size: FlareControlSize = FlareControlSize.Md,
    readonly: Boolean = false,
    disabled: Boolean = false,
    onChange: ((Int) -> Unit)? = null,
) {
    val colors = flareColors()
    val btn = when (size) {
        FlareControlSize.Sm -> FlareSizes.componentIconButtonSideSm
        FlareControlSize.Md -> FlareSizes.componentIconButtonSideMd
        FlareControlSize.Lg -> FlareSizes.componentIconButtonSideLg
    }
    val glyph = when (size) { FlareControlSize.Sm -> 15; FlareControlSize.Md -> 18; FlareControlSize.Lg -> 20 }
    val fieldW = when (size) { FlareControlSize.Lg -> 52; else -> 44 }
    val shape = RoundedCornerShape(FlareSizes.radiusLg)
    val canDec = !disabled && value > min
    val canInc = !disabled && value < max
    fun set(n: Int) { val c = n.coerceIn(min, max); if (c != value) onChange?.invoke(c) }

    Row(
        Modifier.height(size.visualHeight()).clip(shape).background(colors.bgSecondary)
            .border(1.dp, colors.borderPrimary, shape).flareDimmed(if (disabled) FlareOpacity.disabled else 1f),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(btn).flareDimmed(if (canDec || disabled) 1f else FlareOpacity.disabled)
                .then(if (canDec) Modifier.clickable(role = Role.Button, onClickLabel = flareStrings().decrease) { set(value - step) } else Modifier),
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Outlined.Remove, contentDescription = flareStrings().decrease, tint = colors.textSecondary, modifier = Modifier.size(glyph.dp)) }
        Text(
            "$value", color = colors.textPrimary, fontSize = size.fieldFont, textAlign = TextAlign.Center,
            modifier = Modifier.width(fieldW.dp),
        )
        Box(
            Modifier.size(btn).flareDimmed(if (canInc || disabled) 1f else FlareOpacity.disabled)
                .then(if (canInc) Modifier.clickable(role = Role.Button, onClickLabel = flareStrings().increase) { set(value + step) } else Modifier),
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Outlined.Add, contentDescription = flareStrings().increase, tint = colors.textSecondary, modifier = Modifier.size(glyph.dp)) }
    }
}

// MARK: - Slider

/** Range slider with brand-gradient fill + optional value bubble. Spec: Form/Slider. */
@Composable
fun Slider(
    value: Float,
    min: Float = 0f,
    max: Float = 100f,
    step: Float = 1f,
    disabled: Boolean = false,
    showValue: Boolean = false,
    onChange: ((Float) -> Unit)? = null,
) {
    val colors = flareColors()
    val span = (max - min).takeIf { it != 0f } ?: 1f
    val pct = ((value - min) / span).coerceIn(0f, 1f)
    val thumb = 18.dp
    val density = LocalDensity.current
    var dragging by remember { mutableStateOf(false) }
    // Immediate feedback intentionally avoids non-essential custom motion.
    val thumbScale = if (dragging) 1.14f else 1f

    fun emit(fraction: Float) {
        val raw = min + fraction.coerceIn(0f, 1f) * span
        val snapped = if (step > 0f) min + round((raw - min) / step) * step else raw
        onChange?.invoke(snapped.coerceIn(min, max))
    }

    BoxWithConstraints(
        Modifier.fillMaxWidth().height(FlareSizes.touchTarget).flareDimmed(if (disabled) FlareOpacity.disabled else 1f)
            .semantics {
                progressBarRangeInfo = ProgressBarRangeInfo(value, min..max, if (step > 0f) ((max - min) / step).toInt() else 0)
                if (!disabled && onChange != null) setProgress { emit((it - min) / span); true }
            },
        contentAlignment = Alignment.CenterStart,
    ) {
        val trackW = maxWidth
        val thumbPx = with(density) { thumb.toPx() }
        val trackPx = with(density) { trackW.toPx() }
        val usable = max(1f, trackPx - thumbPx)
        val gestureMod = if (!disabled) {
            Modifier.pointerInput(min, max, step, usable) {
                detectTapGestures { emit((it.x - thumbPx / 2f) / usable) }
            }.pointerInput(min, max, step, usable) {
                detectHorizontalDragGestures(
                    onDragStart = { dragging = true },
                    onDragEnd = { dragging = false },
                    onDragCancel = { dragging = false },
                ) { change, _ ->
                    change.consume()
                    emit((change.position.x - thumbPx / 2f) / usable)
                }
            }
        } else Modifier

        // The interaction surface covers the entire touch target, including the thumb.
        Box(Modifier.fillMaxWidth().height(FlareSizes.touchTarget).then(gestureMod))
        Box(Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(FlareSizes.radiusFull)).background(colors.borderHover))
        // fill
        Box(
            Modifier.width((trackW - thumb) * pct + thumb / 2)
                .height(6.dp).clip(RoundedCornerShape(FlareSizes.radiusFull))
                .background(Brush.horizontalGradient(listOf(colors.primary, colors.primaryActive))),
        )
        // thumb — white disc, brand ring, soft drop shadow (parity with iOS/Flutter).
        Box(Modifier.offset(x = (trackW - thumb) * pct).size(thumb).scale(thumbScale)
            .shadow(3.dp, CircleShape, clip = false, ambientColor = Color(0xFF151220), spotColor = Color(0xFF151220))
            .clip(CircleShape)
            .background(Color.White).border(2.dp, colors.primary, CircleShape))
        if (showValue && dragging) {
            Box(Modifier.offset(x = (trackW - thumb) * pct - FlareSizes.spacingSm, y = -FlareSizes.spacingLg)) {
                Text(
                    "${round(value).toInt()}", color = Color.White, fontSize = FlareSizes.fontSizeSm,
                    modifier = Modifier.clip(RoundedCornerShape(FlareSizes.radiusSm)).background(colors.primary)
                        .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacing3xs),
                )
            }
        }
    }
}

// MARK: - Rating

/** Star rating — tap to set, optional clearable / read-only. Spec: Form/Rating. */
@Composable
fun Rating(
    value: Int,
    count: Int = 5,
    size: Int = FlareSizes.iconSizeLg.value.toInt(),
    readonly: Boolean = false,
    clearable: Boolean = false,
    disabled: Boolean = false,
    onChange: ((Int) -> Unit)? = null,
) {
    val colors = flareColors()
    val interactive = !readonly && !disabled
    Row(
        Modifier.flareDimmed(if (disabled) FlareOpacity.disabled else 1f).then(if (interactive) Modifier.selectableGroup() else Modifier),
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        for (n in 1..count) {
            val on = n <= value
            Box(
                Modifier.size(size.dp)
                    // Each star is a radio choice; the one matching the value reports itself selected.
                    .then(if (interactive) Modifier.selectable(selected = n == value, role = Role.RadioButton) {
                        onChange?.invoke(if (clearable && value == n) 0 else n)
                    } else Modifier),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    if (on) Icons.Outlined.Star else Icons.Outlined.StarBorder,
                    contentDescription = "$n",
                    tint = if (on) colors.warningText else colors.borderHover,
                    modifier = Modifier.size(size.dp),
                )
            }
        }
    }
}

/** HH:mm. The sheet owns its draft until the user confirms. */
@Composable
fun TimePicker(
    value: String,
    placeholder: String? = null,
    size: FlareControlSize = FlareControlSize.Md,
    minuteStep: Int = 5,
    title: String? = null,
    disabled: Boolean = false,
    cancelLabel: String? = null,
    confirmLabel: String? = null,
    onChange: ((String) -> Unit)? = null,
) {
    val strings = flareStrings()
    PickerField(value.ifEmpty { null }, placeholder, size, disabled, PickerFieldKind.Time) { dismiss ->
        TimePickerSheet(
            value = value,
            title = title ?: placeholder,
            minuteStep = minuteStep,
            cancelLabel = cancelLabel ?: strings.cancel,
            confirmLabel = confirmLabel ?: strings.confirm,
            onDismiss = dismiss,
            onConfirm = { picked ->
                dismiss()
                onChange?.invoke(picked)
            },
        )
    }
}

/** Calendar day in ISO local date format. The same bounds apply to the grid and Today. */
@Composable
fun DatePicker(
    value: String,
    placeholder: String? = null,
    size: FlareControlSize = FlareControlSize.Md,
    min: String? = null,
    max: String? = null,
    title: String? = null,
    disabled: Boolean = false,
    cancelLabel: String? = null,
    todayLabel: String? = null,
    onChange: ((String) -> Unit)? = null,
) {
    val strings = flareStrings()
    PickerField(value.ifEmpty { null }, placeholder, size, disabled, PickerFieldKind.Date) { dismiss ->
        DatePickerSheet(
            value = value,
            title = title ?: placeholder,
            min = min,
            max = max,
            cancelLabel = cancelLabel ?: strings.cancel,
            todayLabel = todayLabel ?: strings.today,
            onDismiss = dismiss,
            onPick = { picked ->
                dismiss()
                onChange?.invoke(picked)
            },
        )
    }
}
