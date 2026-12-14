package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.boundsInRoot
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp

internal class SearchTapRegion {
    var coordinates: LayoutCoordinates? = null
}

internal class SearchTapScope {
    var active: SearchTapRegion? = null
}

internal val LocalSearchTapScope = compositionLocalOf<SearchTapScope?> { null }

/** Observes an outside tap before child controls receive it, without consuming the gesture. */
@Composable
internal fun Modifier.dismissSearchOnOutsideTap(scope: SearchTapScope, dismiss: () -> Unit): Modifier {
    val root = remember { SearchTapRegion() }
    return onGloballyPositioned { root.coordinates = it }.pointerInput(scope) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            val search = scope.active ?: return@awaitEachGesture
            val container = root.coordinates?.takeIf { it.isAttached } ?: return@awaitEachGesture
            val coordinates = search.coordinates?.takeIf { it.isAttached } ?: return@awaitEachGesture
            if (coordinates.boundsInRoot().contains(container.localToRoot(down.position))) return@awaitEachGesture
            val up = waitForUpOrCancellation(PointerEventPass.Initial) ?: return@awaitEachGesture
            if (scope.active === search && container.isAttached && coordinates.isAttached &&
                !coordinates.boundsInRoot().contains(container.localToRoot(up.position))
            ) dismiss()
        }
    }
}

/**
 * Unified search field — the entry to conversation/contact/message search, with
 * clear and submit. Spec: General/SearchBar (`SearchBar`).
 *
 * [readOnly] keeps the look (icon plus value or placeholder) without a text field:
 * no caret, no focus as an input, no clear button. With [onActivate] the whole bar is
 * then one button named by the placeholder — tap, Enter or Space opens the real search;
 * without it the bar only displays.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun SearchBar(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String? = null,
    loading: Boolean = false,
    onSubmit: (() -> Unit)? = null,
    readOnly: Boolean = false,
    onActivate: (() -> Unit)? = null,
    /** Vue's `appearance="quiet"`: no fill and no rounded corners — a search that heads a list. */
    quiet: Boolean = false,
    dismissesKeyboardOnOutsideTap: Boolean = false,
    /** The 34 dp field inside a constrained picker. */
    compact: Boolean = false,
) {
    var draft by remember { mutableStateOf(TextFieldValue(value)) }
    SearchBar(
        value = if (draft.text == value) draft else TextFieldValue(value),
        onValueChange = { next ->
            draft = next
            if (next.text != value) onValueChange(next.text)
        },
        placeholder = placeholder,
        loading = loading,
        onSubmit = onSubmit,
        readOnly = readOnly,
        onActivate = onActivate,
        quiet = quiet,
        dismissesKeyboardOnOutsideTap = dismissesKeyboardOnOutsideTap,
        compact = compact,
    )
}

/** Null means the IME is still composing. An empty string means the search was cleared. */
fun TextFieldValue.flareCommittedSearchQuery(): String? = text.trim().takeIf { composition == null }

/** Controlled field for searches that need to distinguish an IME draft from confirmed text. */
@Suppress("NAME_SHADOWING")
@Composable
fun SearchBar(
    value: TextFieldValue,
    onValueChange: (TextFieldValue) -> Unit,
    placeholder: String? = null,
    loading: Boolean = false,
    onSubmit: (() -> Unit)? = null,
    readOnly: Boolean = false,
    onActivate: (() -> Unit)? = null,
    /** Vue's `appearance="quiet"`: no fill and no rounded corners — a search that heads a list. */
    quiet: Boolean = false,
    dismissesKeyboardOnOutsideTap: Boolean = false,
    /** The 34 dp field inside a constrained picker. */
    compact: Boolean = false,
    /** Applied only to the editor. The clear button owns its keyboard actions. */
    inputModifier: Modifier = Modifier,
    /** A command palette has a quiet search field and a dedicated Escape key. */
    onEscape: (() -> Unit)? = null,
) {
    val placeholder = placeholder ?: flareStrings().search
    val colors = flareColors()
    val activate = onActivate?.takeIf { readOnly }
    val style = searchFieldStyle(readOnly, quiet, compact, palette = onEscape != null)
    var focused by remember { mutableStateOf(false) }
    val tapScope = LocalSearchTapScope.current.takeIf { dismissesKeyboardOnOutsideTap && !readOnly }
    val tapRegion = remember { SearchTapRegion() }
    val focus = LocalFocusManager.current
    DisposableEffect(tapScope) {
        onDispose { if (tapScope != null && tapScope.active === tapRegion) tapScope.active = null }
    }
    val shape = if (style.filled) RoundedCornerShape(style.radius) else RectangleShape
    val clearable = value.text.isNotEmpty() && !readOnly && !loading
    Row(
        Modifier.fillMaxWidth()
            .then(if (activate != null) searchEntry(placeholder, activate) else Modifier)
            .padding(vertical = if (activate != null) style.hitInset else 0.dp)
            .heightIn(min = style.height)
            .then(if (tapScope == null) Modifier else Modifier.onGloballyPositioned { tapRegion.coordinates = it })
            .clip(shape).background(if (style.filled) colors.bgTertiary else Color.Transparent)
            .then(if (focused && style != SearchFieldStyle.Palette) Modifier.border(
                if (style.filled) FlareSizes.componentFocusRingWidth else 1.dp, colors.borderSelected, shape,
            ) else Modifier)
            .padding(start = style.inset, end = when {
                onEscape != null -> FlareSizes.spacingSm
                clearable -> 0.dp
                else -> style.inset
            }),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        FlareIcon("search", size = style.icon, tint = if (onEscape != null) colors.primaryText else colors.textSecondary)
        Spacer(Modifier.width(when (style) {
            SearchFieldStyle.Editor -> 9.dp
            SearchFieldStyle.Palette -> FlareSizes.spacing2sm
            SearchFieldStyle.Entry -> 7.dp
            else -> FlareSizes.spacingSm
        }))
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
            if (readOnly || value.text.isEmpty()) {
                Text(
                    value.text.ifEmpty { placeholder },
                    color = if (value.text.isEmpty()) colors.textSecondary else colors.textPrimary,
                    fontSize = style.fontSize, lineHeight = style.fontSize * FlareTextRoles.ListRow.lineHeight,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            if (!readOnly) SearchEditor(
                value, onValueChange, placeholder, style.fontSize,
                inputModifier.onFocusChanged {
                    focused = it.isFocused
                    if (tapScope != null) {
                        if (focused) tapScope.active = tapRegion
                        else if (tapScope.active === tapRegion) tapScope.active = null
                    }
                },
            ) {
                if (dismissesKeyboardOnOutsideTap) focus.clearFocus()
                onSubmit?.invoke()
            }
        }
        SearchKeys(loading, clearable, style.height, onEscape) { onValueChange(TextFieldValue()) }
    }
}

internal enum class SearchFieldStyle(
    val height: Dp, val fontSize: TextUnit, val icon: Dp, val inset: Dp, val filled: Boolean = true,
) {
    Entry(40.dp, FlareTextRoles.ListRow.fontSize, FlareSizes.iconSizeSm, 13.dp),
    Editor(FlareSizes.touchTargetMin, FlareTextRoles.ListRow.fontSize, 18.dp, 13.dp),
    Quiet(FlareSizes.touchTarget, FlareSizes.fontSizeLg, FlareSizes.iconSizeMd, FlareSizes.spacingSm, false),
    Compact(34.dp, FlareSizes.fontSizeMd, FlareSizes.iconSizeSm, FlareSizes.spacingMd),
    Palette(FlareSizes.touchTargetMin, FlareTextRoles.SubPageTitleMobile.fontSize, FlareSizes.iconSizeMd, FlareSizes.spacingXl, false);

    val radius: Dp get() = if (this == Compact) 9.dp else FlareSizes.radiusLg
    val hitInset: Dp get() = if (this == Entry) (FlareSizes.touchTargetMin - height) / 2 else 0.dp
}

internal fun searchFieldStyle(readOnly: Boolean, quiet: Boolean, compact: Boolean, palette: Boolean): SearchFieldStyle =
    when {
        palette -> SearchFieldStyle.Palette
        compact -> SearchFieldStyle.Compact
        quiet -> SearchFieldStyle.Quiet
        readOnly -> SearchFieldStyle.Entry
        else -> SearchFieldStyle.Editor
    }

private fun searchEntry(placeholder: String, activate: () -> Unit): Modifier =
    Modifier.onKeyEvent { event ->
        // Clickable answers Enter. A button answers Space as well.
        if (event.key != Key.Spacebar) return@onKeyEvent false
        if (event.type == KeyEventType.KeyUp) activate()
        true
    }.clickable(role = Role.Button, onClick = activate)
        .semantics { contentDescription = placeholder }

@Composable
private fun SearchEditor(
    value: TextFieldValue, onValueChange: (TextFieldValue) -> Unit,
    placeholder: String, fontSize: TextUnit, modifier: Modifier, submit: () -> Unit,
) {
    val colors = flareColors()
    BasicTextField(
        value = value,
        onValueChange = onValueChange,
        singleLine = true,
        textStyle = LocalTextStyle.current.copy(
            color = colors.textPrimary, fontSize = fontSize, lineHeight = fontSize * FlareTextRoles.ListRow.lineHeight,
        ),
        cursorBrush = SolidColor(colors.primary),
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        keyboardActions = KeyboardActions(onSearch = { if (value.composition == null) submit() }),
        modifier = modifier.fillMaxWidth().semantics { contentDescription = placeholder },
    )
}

@Composable
private fun SearchKeys(
    loading: Boolean, clearable: Boolean, height: Dp, onEscape: (() -> Unit)?, clear: () -> Unit,
) {
    val strings = flareStrings()
    val tint = flareColors().textSecondary
    if (loading) {
        BusySpinner(FlareSizes.iconSizeXs, flareColors().textTertiary, strings.loading, track = flareColors().borderPrimary)
    } else if (clearable) {
        IconButton(onClick = clear, modifier = Modifier.width(FlareSizes.touchTargetMin).height(minOf(height, FlareSizes.touchTargetMin))) {
            if (onEscape != null) {
                Box(
                    Modifier.size(FlareSizes.iconSizeSm).border(1.dp, tint, CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    FlareIcon("close", size = 12.dp, tint = tint, contentDescription = strings.clear)
                }
            } else FlareIcon("close", size = FlareSizes.iconSizeSm, tint = tint, contentDescription = strings.clear)
        }
    }
    if (onEscape != null) {
        Box(
            Modifier.size(FlareSizes.touchTargetMin)
                .clickable(role = Role.Button, onClick = onEscape)
                .semantics { contentDescription = strings.close },
            contentAlignment = Alignment.Center,
        ) {
            Text("Esc", color = tint, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium)
        }
    }
}
