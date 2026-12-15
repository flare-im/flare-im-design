package com.flare.im.ui

import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.Typeface
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.text.Editable
import android.text.InputType
import android.text.Layout
import android.text.Spanned
import android.text.TextWatcher
import android.text.style.DynamicDrawableSpan
import android.text.style.ImageSpan
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.editableText
import androidx.compose.ui.semantics.focused
import androidx.compose.ui.semantics.insertTextAtCursor
import androidx.compose.ui.semantics.isEditable
import androidx.compose.ui.semantics.requestFocus
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setText
import androidx.compose.ui.semantics.text
import androidx.compose.ui.semantics.textSelectionRange
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.viewinterop.AndroidView

/** Each explicit replacement requests one selection update, even for two identical tokens. */
internal class ComposerReplacement(val text: String, val start: Int, val end: Int, val focus: Boolean = false)

/**
 * Native editable composer field whose storage remains `[emoji_key]` while
 * Android draws the bundled image over that range. Copy, drafts, typing
 * signals and send callbacks therefore keep the wire-format token.
 */
@Composable
internal fun FlareComposerEmojiEditText(
    value: String,
    onValueChange: (String) -> Unit,
    enabled: Boolean,
    placeholder: String,
    expanded: Boolean,
    textColor: Color,
    hintColor: Color,
    fontWeight: FontWeight,
    fontStyle: FontStyle,
    textDecoration: TextDecoration,
    modifier: Modifier = Modifier,
    emojiSize: Dp = FlareSizes.iconSizeLg + FlareSizes.spacing3xs,
    metrics: ComposerEditorMetrics? = null,
    onFocus: () -> Unit = {},
    onSubmit: (() -> Unit)? = null,
    editPreview: String? = null,
    replyKey: String? = null,
    replacement: ComposerReplacement? = null,
    /** The selection as the person moves it, for a format key to wrap or prefix. */
    onSelectionChange: (Int, Int) -> Unit = { _, _ -> },
    onPasteImage: ((android.net.Uri) -> Unit)? = null,
) {
    val catalogLoaded = rememberCatalogLoaded()
    val catalogRevision by FlareEmojiStickerCatalog.revision.collectAsState()
    val currentOnValueChange = rememberUpdatedState(onValueChange)
    val currentSubmit = rememberUpdatedState(onSubmit)
    val currentOnFocus = rememberUpdatedState(onFocus)
    val inputMode = LocalInputModeManager.current
    val currentMetrics = rememberUpdatedState(metrics)
    val currentOnSelectionChange = rememberUpdatedState(onSelectionChange)
    val emojiSizePx = with(LocalDensity.current) { emojiSize.roundToPx() }
    val editorHolder = remember { arrayOfNulls<FlareEmojiEditText>(1) }
    var focusedState by remember { mutableStateOf(false) }
    // Disabling the last focused action briefly gives the native editor focus
    // before the panel takes it back. Dismiss only after that hand-off settles.
    LaunchedEffect(focusedState) {
        if (focusedState && editorHolder[0]?.hasFocus() == true) currentOnFocus.value()
    }
    LaunchedEffect(editPreview) {
        if (enabled && editPreview != null) editorHolder[0]?.focusForTyping(value.length)
    }
    // Summary and name updates on a quoted message must not reopen the keyboard.
    LaunchedEffect(replyKey) {
        if (enabled && replyKey != null) editorHolder[0]?.focusForTyping()
    }
    LaunchedEffect(replacement) {
        if (enabled && replacement?.focus == true) editorHolder[0]?.focusForTyping(replacement.end)
    }
    val selection = editorHolder[0]?.let {
        TextRange(it.selectionStart.coerceAtLeast(0), it.selectionEnd.coerceAtLeast(0))
    } ?: TextRange(value.length)
    val accessibleModifier = modifier.semantics {
        editableText = AnnotatedString(value)
        text = AnnotatedString(if (value.isEmpty()) placeholder else value)
        textSelectionRange = selection
        focused = focusedState
        if (!enabled) {
            disabled()
        } else {
            isEditable = true
            requestFocus { editorHolder[0]?.requestFocus() ?: false }
            setText { replacement ->
                currentOnValueChange.value(replacement.text)
                true
            }
            insertTextAtCursor { insertion ->
                val field = editorHolder[0]
                val start = field?.selectionStart?.coerceAtLeast(0)?.coerceAtMost(value.length)
                    ?: value.length
                val end = field?.selectionEnd?.coerceAtLeast(start)?.coerceAtMost(value.length)
                    ?: start
                currentOnValueChange.value(value.replaceRange(start, end, insertion.text))
                true
            }
        }
    }

    AndroidView(
        modifier = accessibleModifier,
        factory = { context ->
            FlareEmojiEditText(context).apply {
                editorHolder[0] = this
                setOnKeyListener { _, code, event ->
                    val submit = currentSubmit.value ?: return@setOnKeyListener false
                    if (!composerHardwareSubmit(
                            code, event.isShiftPressed, BaseInputConnection.getComposingSpanStart(text) >= 0,
                            event.flags and KeyEvent.FLAG_SOFT_KEYBOARD != 0,
                        )) return@setOnKeyListener false
                    if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) submit()
                    true
                }
                pointerDown = {
                    currentMetrics.value?.focus = ComposerFocus.Pointer
                    currentOnFocus.value()
                }
                setOnFocusChangeListener { _, focused ->
                    focusedState = focused
                    currentMetrics.value?.focus = when {
                        !focused -> ComposerFocus.None
                        handlingPointer -> ComposerFocus.Pointer
                        !isInTouchMode || inputMode.inputMode == InputMode.Keyboard -> ComposerFocus.Keyboard
                        else -> ComposerFocus.Pointer
                    }
                }
                rawTextChanged = { currentOnValueChange.value(it) }
                selectionChanged = { start, end -> currentOnSelectionChange.value(start, end) }
            }
        },
        update = { field ->
            field.pasteImage = onPasteImage
            field.rawTextChanged = { currentOnValueChange.value(it) }
            field.update(
                raw = value,
                enabled = enabled,
                hint = placeholder,
                expanded = expanded,
                textColor = textColor.toArgb(),
                hintColor = hintColor.toArgb(),
                bold = fontWeight >= FontWeight.Bold,
                italic = fontStyle == FontStyle.Italic,
                strike = textDecoration.contains(TextDecoration.LineThrough),
                underline = textDecoration.contains(TextDecoration.Underline),
                renderEmoji = catalogLoaded,
                emojiSizePx = emojiSizePx,
                catalogRevision = catalogRevision,
                replacement = replacement,
            )
            // Measure the actual Editable (including ImageSpan), never the hint or the wrapped layout.
            metrics?.intrinsicWidth = field.intrinsicWidth
        },
    )
}

/** Shift remains a native line break. IME commits and software keyboards keep their own Enter. */
internal fun composerHardwareSubmit(code: Int, shift: Boolean, composing: Boolean, software: Boolean): Boolean =
    !software && !shift && (code == KeyEvent.KEYCODE_ENTER || code == KeyEvent.KEYCODE_NUMPAD_ENTER) &&
        resolveFormKeyboardIntent("enter", composing = composing, submitOnEnter = true) == FlareFormKeyboardIntent.Submit

private class FlareEmojiEditText(context: Context) : EditText(context) {
    var pasteImage: ((android.net.Uri) -> Unit)? = null

    override fun onTextContextMenuItem(id: Int): Boolean {
        val receive = pasteImage
        if (id == android.R.id.paste && isEnabled && receive != null) {
            val clipboard = context.getSystemService(android.content.ClipboardManager::class.java)
            val clip = runCatching { clipboard?.primaryClip }.getOrNull()
            if (clip != null && clip.itemCount == 1 && clip.description.hasMimeType("image/*")) {
                clip.getItemAt(0).uri?.let { receive(it); return true }
            }
        }
        return super.onTextContextMenuItem(id)
    }

    var rawTextChanged: (String) -> Unit = {}
    var intrinsicWidth = 0f
        private set
    var pointerDown: () -> Unit = {}
    var handlingPointer = false
        private set

    // A reply sheet can own the window for another frame as it closes. Request
    // the IME once Android hands this editor its window back.
    private var showKeyboardPending = false

    fun focusForTyping(caret: Int? = null) {
        if (!isEnabled || !requestFocus()) return
        if (caret != null) setSelection(caret.coerceIn(0, length()))
        showKeyboardPending = true
        showKeyboardIfReady()
    }

    override fun onWindowFocusChanged(hasWindowFocus: Boolean) {
        super.onWindowFocusChanged(hasWindowFocus)
        if (hasWindowFocus) showKeyboardIfReady()
    }

    private fun showKeyboardIfReady() {
        if (!showKeyboardPending || !hasWindowFocus()) return
        showKeyboardPending = false
        post {
            if (isEnabled && hasFocus() && isAttachedToWindow) {
                context.getSystemService(InputMethodManager::class.java)?.showSoftInput(this, 0)
            }
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        handlingPointer = true
        return try {
            if (event.actionMasked == MotionEvent.ACTION_DOWN && hasFocus()) pointerDown()
            super.onTouchEvent(event)
        } finally {
            handlingPointer = false
        }
    }
    // Nullable: EditText reports a selection from its own constructor, before this property is set.
    var selectionChanged: ((Int, Int) -> Unit)? = null

    override fun onSelectionChanged(selStart: Int, selEnd: Int) {
        super.onSelectionChanged(selStart, selEnd)
        selectionChanged?.invoke(selStart, selEnd)
    }

    private var syncing = false
    private val emojiDrawableStates = mutableMapOf<String, Drawable.ConstantState>()
    private var appliedCatalogRevision = -1
    private var appliedReplacement: ComposerReplacement? = null
    private var measuredText: String? = null
    private var measuredEmojiSize = 0
    private var measuredTypeface: Typeface? = null

    init {
        background = null
        gravity = Gravity.TOP or Gravity.START
        inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE or
            InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
        isSingleLine = false
        includeFontPadding = false
        setPadding(0, 0, 0, 0)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, FlareSizes.fontSize2xl.value)
        val lineHeightPx = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, FlareSizes.fontSize2xl.value * FlareSizes.lineHeightNormal, resources.displayMetrics)
        setLineSpacing(lineHeightPx - paint.getFontMetricsInt(null), 1f)
        addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
            override fun afterTextChanged(editable: Editable?) {
                if (syncing || editable == null) return
                rawTextChanged(editable.toString())
            }
        })
    }

    fun update(
        raw: String,
        enabled: Boolean,
        hint: String,
        expanded: Boolean,
        textColor: Int,
        hintColor: Int,
        bold: Boolean,
        italic: Boolean,
        strike: Boolean,
        underline: Boolean,
        renderEmoji: Boolean,
        emojiSizePx: Int,
        catalogRevision: Int,
        replacement: ComposerReplacement?,
    ) {
        isEnabled = enabled
        this.hint = hint
        setTextColor(textColor)
        setHintTextColor(hintColor)
        minLines = if (expanded) 6 else 1
        maxLines = when {
            expanded -> 14
            raw.isEmpty() -> 1 // A long conversation title must not grow an empty composer.
            else -> 6
        }
        typeface = Typeface.create(
            Typeface.DEFAULT,
            when {
                bold && italic -> Typeface.BOLD_ITALIC
                bold -> Typeface.BOLD
                italic -> Typeface.ITALIC
                else -> Typeface.NORMAL
            },
        )
        paint.isStrikeThruText = strike
        paint.isUnderlineText = underline

        val replace = text.toString() != raw
        val request = replacement?.takeIf { it !== appliedReplacement && it.text == raw }
        if (replace || request != null) {
            val start = (request?.start ?: raw.length).coerceIn(0, raw.length)
            syncing = true
            if (replace) setText(raw)
            setSelection(start, (request?.end ?: start).coerceIn(0, raw.length))
            syncing = false
        }
        appliedReplacement = replacement
        val emojiSize = if (renderEmoji) emojiSizePx else 0
        if (!replace && measuredText == raw && appliedCatalogRevision == catalogRevision &&
            measuredEmojiSize == emojiSize && measuredTypeface == typeface) return
        if (appliedCatalogRevision != catalogRevision) {
            appliedCatalogRevision = catalogRevision
            emojiDrawableStates.clear()
        }
        applyEmojiSpans(renderEmoji, emojiSizePx)
        intrinsicWidth = Layout.getDesiredWidth(text, paint)
        measuredText = raw
        measuredEmojiSize = emojiSize
        measuredTypeface = typeface
    }

    private fun applyEmojiSpans(renderEmoji: Boolean, emojiSizePx: Int) {
        val editable = text ?: return
        editable.getSpans(0, editable.length, FlareComposerEmojiImageSpan::class.java)
            .forEach(editable::removeSpan)
        if (!renderEmoji || editable.isEmpty()) return

        flareInlineEmojiRuns(editable.toString(), FlareEmojiStickerCatalog::hasEmojiKey).forEach { run ->
            val drawable = emojiDrawable(run.key, emojiSizePx) ?: return@forEach
            editable.setSpan(
                FlareComposerEmojiImageSpan(drawable),
                run.start,
                run.end,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        }
    }

    private fun emojiDrawable(key: String, sizePx: Int): Drawable? {
        val state = emojiDrawableStates[key] ?: runCatching {
            val preview = FlareEmojiStickerCatalog.emojiStaticPreviewBytes(key)
            val bitmap = if (preview != null) {
                BitmapFactory.decodeByteArray(preview, 0, preview.size)
            } else {
                context.assets.open("${FlareEmojiStickerCatalog.ASSET_ROOT}/emoji/$key.webp").use(BitmapFactory::decodeStream)
            }
            bitmap?.let { BitmapDrawable(resources, it).constantState }
        }.getOrNull()?.also { emojiDrawableStates[key] = it }
        return state?.newDrawable(resources)?.mutate()?.apply { setBounds(0, 0, sizePx, sizePx) }
    }
}

private class FlareComposerEmojiImageSpan(drawable: Drawable) :
    ImageSpan(drawable, DynamicDrawableSpan.ALIGN_CENTER)
