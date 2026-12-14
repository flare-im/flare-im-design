package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics

/** Both the send key and the keyboard shortcut follow the host's current draft and lock. */
internal class CommentComposerState(value: String, busy: Boolean, disabled: Boolean, error: String?, maxLength: Int) {
    val locked = busy || disabled
    val limit = maxLength.coerceAtLeast(0)
    val canSubmit = !locked && value.isNotBlank() && value.length <= limit
    val showCount = value.length.toLong() * 5 >= limit.toLong() * 4
    val failure = error?.takeIf { it.isNotEmpty() }

    fun submit(action: () -> Unit) {
        if (canSubmit) action()
    }
}

/**
 * Controlled input under a moment detail. The host retains the draft and [replyTo] until submission
 * succeeds. [busy] shows progress while [disabled] locks a refresh without implying a send.
 * Enter adds a line. Ctrl/Cmd+Enter submits once the IME has committed its text.
 */
@Composable
fun CommentComposer(
    value: String,
    onValueChange: (String) -> Unit,
    onSubmit: () -> Unit,
    placeholder: String? = null,
    replyTo: MomentComment? = null,
    onCancelReply: (() -> Unit)? = null,
    error: String? = null,
    busy: Boolean = false,
    disabled: Boolean = false,
    maxLength: Int = 500,
) {
    val strings = flareStrings()
    val state = CommentComposerState(value, busy, disabled, error, maxLength)
    val focus = remember { FocusRequester() }
    LaunchedEffect(replyTo?.id) {
        if (replyTo != null && !state.locked) focus.requestFocus()
    }
    val submit = { state.submit(onSubmit) }
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
        if (replyTo != null) {
            FlareComposerReplyStrip(
                senderName = replyTo.author.name, summary = replyTo.text, label = strings.momentReplyTo,
                onCancel = onCancelReply.takeUnless { state.locked },
            )
        }
        state.failure?.let {
            Text(
                it, color = flareColors().errorText, fontSize = FlareSizes.fontSizeSm,
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
            )
        }
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
            Box(Modifier.weight(1f)) {
                TextareaField(
                    value = value, placeholder = placeholder, size = FlareControlSize.Sm, rows = 1, maxRows = 3,
                    showCount = state.showCount, maxlength = state.limit, disabled = state.locked,
                    onChange = onValueChange, onSubmit = submit,
                    inputModifier = Modifier.focusRequester(focus).semantics {
                        contentDescription = replyTo?.let { strings.momentReplyToComment(it.author.name, it.text) } ?: strings.comment
                    },
                )
            }
            Button(
                label = if (state.failure != null) strings.retry else strings.send, size = FlareControlSize.Sm,
                disabled = !state.canSubmit, loading = busy, maintainTouchTarget = true, onClick = submit,
            )
        }
    }
}

/** Feed comment or reply, with a retained draft and an inline retry on a failed submission. */
@Composable
fun CommentSheet(
    title: String,
    replyDescription: String?,
    placeholder: String,
    value: String,
    busy: Boolean,
    error: String?,
    onValueChange: (String) -> Unit,
    onClose: () -> Unit,
    onSubmit: () -> Unit,
) {
    val strings = flareStrings()
    val state = CommentComposerState(value, busy, disabled = false, error = error, maxLength = 500)
    val focus = remember { FocusRequester() }
    val submit = { state.submit(onSubmit) }
    FormDialog(
        title = title, confirmLabel = if (state.failure != null) strings.retry else strings.send,
        cancelLabel = strings.cancel, onClose = onClose, onConfirm = submit, busy = busy,
        confirmEnabled = state.canSubmit,
    ) {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
            replyDescription?.let {
                Text(
                    it, color = flareColors().textSecondary, fontSize = FlareSizes.fontSizeSm,
                    maxLines = 2, overflow = TextOverflow.Ellipsis,
                )
            }
            TextareaField(
                value = value, placeholder = placeholder, size = FlareControlSize.Sm, rows = 2, maxRows = 5,
                showCount = state.showCount, maxlength = state.limit, disabled = state.locked,
                onChange = onValueChange, onSubmit = submit,
                inputModifier = Modifier.focusRequester(focus).semantics { contentDescription = replyDescription ?: title },
            )
            state.failure?.let {
                Text(
                    it, color = flareColors().errorText, fontSize = FlareSizes.fontSizeLg,
                    modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                )
            }
        }
        LaunchedEffect(Unit) { if (!state.locked) focus.requestFocus() }
    }
}
