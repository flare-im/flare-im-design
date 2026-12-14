package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.error
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Cancel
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
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/** On-screen keyboard an [Input] asks for (spec Input `inputmode`). Masked fields always use the password keyboard. */
enum class FlareInputMode { Text, Numeric, Decimal, Tel, Email, Url, Search }

internal fun FlareInputMode.keyboardType(): KeyboardType = when (this) {
    FlareInputMode.Text, FlareInputMode.Search -> KeyboardType.Text
    FlareInputMode.Numeric -> KeyboardType.Number
    FlareInputMode.Decimal -> KeyboardType.Decimal
    FlareInputMode.Tel -> KeyboardType.Phone
    FlareInputMode.Email -> KeyboardType.Email
    FlareInputMode.Url -> KeyboardType.Uri
}

/**
 * General text input — single/multi-line, char limit, clearable, disabled.
 * Spec: General/Input (`Input`). Token-padded raised field (bgSecondary track, radiusLg corners,
 * focus-tinted border) rather than a Material 56dp box, matching iOS/Flutter.
 */
@Composable
fun Input(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String? = null,
    multiline: Boolean = false,
    maxLength: Int? = null,
    disabled: Boolean = false,
    clearable: Boolean = false,
    /** Mask the value (password entry). Forces single-line and a password keyboard. */
    secure: Boolean = false,
    /** A secure field the person can unmask: the field draws the reveal key itself, named by the kit. */
    revealable: Boolean = false,
    /** Draw the value in the platform's monospaced face (codes, identifiers); the field's geometry does not change. */
    monospace: Boolean = false,
    size: FlareControlSize = FlareControlSize.Md,
    /** A numeric secure field uses the numeric password keyboard. */
    inputMode: FlareInputMode = FlareInputMode.Text,
    onSubmit: (() -> Unit)? = null,
    /** The value is wrong: the field's edge takes the error colour (the form says why under it). */
    error: Boolean = false,
    /** A unit drawn at the field's end in the secondary ink (a money amount's currency, 5.5). */
    suffix: String? = null,
    focusRequester: FocusRequester? = null,
    autofill: FlareInputAutofill? = null,
    onNext: (() -> Unit)? = null,
    onBlur: (() -> Unit)? = null,
    semanticLabel: String? = null,
    /** An inline action. A verification-code action wraps inside the outline when type needs room. */
    trailing: (@Composable () -> Unit)? = null,
) {
    val auth = LocalAuthLayout.current
    val colors = flareColors()
    val field = LocalAuthField.current
    var revealed by remember(auth?.registering) { mutableStateOf(false) }
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    val showClear = clearable && value.isNotEmpty() && !disabled && !secure
    val showReveal = secure && revealable && (!disabled || auth != null)
    val stack = auth?.stackCodeAction == true && trailing != null && autofill == FlareInputAutofill.OneTimeCode
    val inset = if (auth != null) 15.dp else FlareSizes.spacingMd
    val end = if (showClear || showReveal || (trailing != null && !stack)) 0.dp else inset
    val floor = if (flarePlatform().capabilities.pointer == FlarePointerKind.Fine) size.visualHeight() else FlareSizes.touchTargetMin
    val height = if (auth != null) AuthLayout.controlHeight else maxOf(size.visualHeight(), floor)
    val change: (String) -> Unit = { onValueChange(composerTextWithinLimit(it, maxLength)) }
    val lines = if (multiline && !secure) 6 else 1
    val options = inputKeyboardOptions(inputMode, secure, lines, onNext != null, auth != null)
    Column(Modifier.fillMaxWidth()) {
        Column(inputFrame(colors, auth != null, focused && !disabled, error || field?.error != null)) {
            Row(
                Modifier.fillMaxWidth().heightIn(min = height).padding(start = inset, end = end),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.weight(1f)) {
                    InputEditor(
                        value, change, placeholder, disabled, lines, secure && !revealed, monospace,
                        interaction, options, focusRequester, autofill, onNext ?: onSubmit, onBlur, height, semanticLabel,
                    )
                }
                if (suffix != null) {
                    Text(suffix, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg, maxLines = 1,
                        modifier = Modifier.padding(start = FlareSizes.spacingSm))
                }
                if (showClear) {
                    FlareIconControl(label = flareStrings().clear, onClick = { change("") }, minSize = FlareSizes.touchTargetMin) {
                        Icon(Icons.Outlined.Cancel, contentDescription = null, tint = colors.textTertiary, modifier = Modifier.size(18.dp))
                    }
                }
                if (showReveal) RevealControl(revealed, disabled) { revealed = !revealed }
                if (trailing != null && !stack) CompositionLocalProvider(LocalAuthInputAction provides true) { trailing() }
            }
            if (trailing != null && stack) {
                HorizontalDivider(color = colors.authOutline)
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                    CompositionLocalProvider(LocalAuthInputAction provides true) { trailing() }
                }
            }
        }
        if (maxLength != null) {
            Row(Modifier.fillMaxWidth().padding(top = FlareSizes.spacingXs), horizontalArrangement = Arrangement.End) {
                Text(
                    "${value.length}/$maxLength", fontSize = FlareSizes.fontSizeXs,
                    color = if (value.length >= maxLength) colors.errorText else colors.textTertiary,
                )
            }
        }
    }
}

private val standardInputShape = RoundedCornerShape(FlareSizes.radiusLg)
private val authInputShape = RoundedCornerShape(FlareSizes.radiusCard)

private fun inputFrame(colors: FlareColors, auth: Boolean, focused: Boolean, error: Boolean): Modifier {
    if (auth) {
        val ink = when {
            focused -> colors.borderSelected
            error -> colors.errorText
            else -> colors.authOutline
        }
        return Modifier.clip(authInputShape).background(colors.bgPrimary)
            .border(if (focused) 2.dp else 1.dp, ink, authInputShape)
    }
    return Modifier.drawBehind {
        if (focused) {
            val width = FlareSizes.componentFocusRingWidth.toPx()
            val out = width / 2
            drawRoundRect(colors.focusRing, topLeft = Offset(-out, -out), size = Size(size.width + width, size.height + width),
                cornerRadius = CornerRadius(FlareSizes.radiusLg.toPx() + out), style = Stroke(width))
        }
    }.clip(standardInputShape).background(colors.bgSecondary)
        .border(1.dp, if (error) colors.error else if (focused) colors.borderSelected else colors.borderPrimary, standardInputShape)
}

@Composable
private fun RevealControl(revealed: Boolean, disabled: Boolean, toggle: () -> Unit) {
    val strings = flareStrings()
    val colors = flareColors()
    val auth = LocalAuthLayout.current != null
    FlareIconControl(
        label = if (revealed) strings.inputHide else strings.inputReveal,
        onClick = toggle, enabled = !disabled, checked = revealed,
        minSize = if (auth) FlareSizes.touchTarget else FlareSizes.touchTargetMin,
    ) {
        Icon(
            flareIconVector(if (revealed) "eye-off" else "eye"), contentDescription = null,
            tint = if (auth) colors.textSecondary else colors.textTertiary,
            modifier = Modifier.size(if (auth) FlareSizes.iconSizeMd else 18.dp),
        )
    }
}

internal fun inputKeyboardOptions(
    mode: FlareInputMode, secure: Boolean, lines: Int, next: Boolean, auth: Boolean,
) = KeyboardOptions(
    keyboardType = when {
        secure && mode == FlareInputMode.Numeric -> KeyboardType.NumberPassword
        secure -> KeyboardType.Password
        else -> mode.keyboardType()
    },
    autoCorrectEnabled = if (secure || auth) false else null,
    imeAction = when {
        lines > 1 -> ImeAction.Default
        next -> ImeAction.Next
        mode == FlareInputMode.Search -> ImeAction.Search
        else -> ImeAction.Done
    },
)

@Composable
private fun InputEditor(
    value: String, change: (String) -> Unit, placeholder: String?, disabled: Boolean, lines: Int,
    masked: Boolean, monospace: Boolean, interaction: MutableInteractionSource, options: KeyboardOptions,
    focus: FocusRequester?, autofill: FlareInputAutofill?, advance: (() -> Unit)?, onBlur: (() -> Unit)?,
    height: androidx.compose.ui.unit.Dp, semanticLabel: String?,
) {
    val colors = flareColors()
    val auth = LocalAuthLayout.current != null
    val field = LocalAuthField.current
    // Only the editor's selection and composition live here. Credentials stay in the host's
    // volatile model and are never written into Android saved state.
    var selection by remember { mutableStateOf(TextRange(value.length)) }
    var composition by remember { mutableStateOf<TextRange?>(null) }
    val submit = { if (composition == null && !disabled) advance?.invoke() }
    val editor = TextFieldValue(value, selection, composition)
    var wasFocused by remember { mutableStateOf(false) }
    var modifier = Modifier.fillMaxWidth()
    if (focus != null) modifier = modifier.focusRequester(focus)
    if (auth || semanticLabel != null) {
        modifier = modifier.semantics {
            (semanticLabel ?: field?.label)?.let { contentDescription = it }
            field?.error?.let { error(it) }
        }
    }
    if (auth) {
        modifier = modifier.onPreviewKeyEvent { event ->
            if (event.key != Key.Enter && event.key != Key.NumPadEnter) false
            else {
                if (event.type == KeyEventType.KeyDown && event.nativeKeyEvent.repeatCount == 0) submit()
                true
            }
        }
    }
    modifier = modifier.inputAutofill(autofill.takeUnless { disabled }) {
        selection = TextRange(it.length)
        composition = null
        change(it)
    }.onFocusChanged {
        if (!it.isFocused && wasFocused) {
            composition = null
            if (!disabled) onBlur?.invoke()
        }
        wasFocused = it.isFocused
    }
    BasicTextField(
        value = editor,
        onValueChange = {
            selection = it.selection
            composition = it.composition
            if (it.text != value) change(it.text)
        },
        enabled = !disabled, singleLine = lines == 1, maxLines = lines,
        interactionSource = interaction,
        textStyle = TextStyle(
            color = colors.textPrimary, fontSize = if (auth) AuthLayout.inputSize else FlareSizes.fontSizeLg,
            fontFamily = if (monospace) FontFamily.Monospace else null,
            letterSpacing = if (monospace) .08.em else TextUnit.Unspecified,
        ),
        cursorBrush = SolidColor(if (auth) colors.primaryText else colors.primary),
        visualTransformation = if (masked) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = options,
        keyboardActions = KeyboardActions(onNext = { submit() }, onDone = { submit() }, onSearch = { submit() }),
        modifier = modifier,
        decorationBox = { inner ->
            Box(
                Modifier.fillMaxWidth().heightIn(min = if (auth) height else 0.dp).padding(vertical = FlareSizes.spacingSm),
                contentAlignment = Alignment.CenterStart,
            ) {
                if (value.isEmpty() && placeholder != null) {
                    Text(placeholder, color = if (auth) colors.textSecondary else colors.textTertiary,
                        fontSize = if (auth) FlareSizes.fontSize2xl else FlareSizes.fontSizeLg)
                }
                inner()
            }
        },
    )
}
