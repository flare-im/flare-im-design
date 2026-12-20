package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.selection.DisableSelection
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight

/** No content renderer, media controller, menu or selection action is mounted for a retained row. */
@Composable
internal fun EphemeralMessage(
    message: FlareMessageData,
    self: Boolean,
    selecting: Boolean,
    onOpen: ((FlareMessageData) -> Unit)?,
) {
    val strings = flareStrings()
    val colors = flareColors()
    val photo = message.lifecycle?.ephemeral == FlareMessageEphemeralState.ReadOnce
    FlareMessageCardShell(card = true, quote = null) { modifier ->
        Column(modifier, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
            Row(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm), verticalAlignment = Alignment.CenterVertically) {
                FlareIcon(if (photo) "eye-off" else "clock", tint = colors.primaryText)
                Text(
                    if (photo) strings.messageReadOnce else strings.messageBurnAfterRead,
                    color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, fontWeight = FontWeight.SemiBold,
                )
            }
            Text(
                if (self) {
                    if (photo) strings.messageReadOnceSentHint else strings.messageBurnSentHint
                } else {
                    if (photo) strings.messageReadOnceHint else strings.messageBurnHint
                },
                color = colors.textSecondary,
            )
            if (!self) Button(
                label = if (onOpen == null) strings.messageOpenOnline else strings.messageOpenOnce,
                disabled = selecting || onOpen == null, block = true,
                onClick = { if (!selecting) onOpen?.invoke(message) },
            )
            MessageMeta(
                timestamp = message.timeLabel, status = message.status.takeIf { self },
                placement = FlareMessageMetaPlacement.Below,
            )
        }
    }
}

/** Not saveable. The host releases the response on dismissal, timeout, or loss of foreground ownership. */
sealed interface FlareEphemeralView {
    object Loading : FlareEphemeralView
    object Failed : FlareEphemeralView
    object Expired : FlareEphemeralView
    class Body(val text: String, val seconds: Int, val initialSeconds: Int) : FlareEphemeralView
    class Photo(val bytes: ByteArray) : FlareEphemeralView
}

/** Observe the dialog window itself. The activity underneath loses focus when this dialog appears. */
@Composable
private fun CloseOnFocusLoss(onClose: () -> Unit) {
    val view = LocalView.current
    val close by rememberUpdatedState(onClose)
    DisposableEffect(view) {
        val observer = view.viewTreeObserver
        val listener = android.view.ViewTreeObserver.OnWindowFocusChangeListener { focused -> if (!focused) close() }
        observer.addOnWindowFocusChangeListener(listener)
        onDispose { if (observer.isAlive) observer.removeOnWindowFocusChangeListener(listener) }
    }
}

@Composable
fun EphemeralViewer(photo: Boolean, state: FlareEphemeralView, onClose: () -> Unit) {
    val strings = flareStrings()
    val colors = flareColors()
    Modal(
        onClose = onClose,
        title = if (photo) strings.messageReadOnce else strings.messageBurnAfterRead,
        footer = if (state is FlareEphemeralView.Body) {
            {
                Text(strings.messageBurnCountdown.replace("{seconds}", state.seconds.toString()), color = colors.textSecondary)
                ProgressBar(value = state.seconds.toDouble() / state.initialSeconds, label = strings.messageBurnAfterRead)
            }
        } else null,
    ) {
        CloseOnFocusLoss(onClose)
        DisableSelection {
            when (state) {
                FlareEphemeralView.Loading -> ProgressBar(indeterminate = true, label = strings.loading)
                FlareEphemeralView.Expired -> Text(strings.messageExpired, color = colors.textSecondary)
                FlareEphemeralView.Failed -> Text(strings.messageOpenFailed, color = colors.textSecondary)
                is FlareEphemeralView.Body -> Text(state.text, color = colors.textPrimary)
                is FlareEphemeralView.Photo -> Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
                    PrivateMemoryImage(
                        state.bytes, contentDescription = strings.actionImage, modifier = Modifier.fillMaxWidth(),
                        errorMessage = strings.messageOpenFailed,
                    )
                    Text(strings.messageReadOnceHint, color = colors.textSecondary)
                }
            }
        }
    }
}

/** The one-use text is never part of the normal composer or its persisted draft. */
@Composable
fun BurnAfterReadPrompt(
    blocked: Boolean,
    busy: Boolean,
    error: String?,
    onClose: () -> Unit,
    onSend: (String) -> Unit,
) {
    val strings = flareStrings()
    var value by remember { mutableStateOf("") }
    BottomSheet(onClose = onClose, title = strings.messageBurnText, dismissible = !busy, maxHeightRatio = 0.85f) {
        CloseOnFocusLoss(onClose)
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(FlareSizes.spacingLg),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
        ) {
            Text(strings.messageBurnHint, color = flareColors().textSecondary)
            Textarea(
                value = value, placeholder = strings.composerPlaceholder, rows = 3, maxRows = 6,
                maxlength = 8192, disabled = busy, onChange = { value = it },
            )
            if (error != null) StatusBanner(error, tone = FlareStatusTone.Danger)
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm, Alignment.End)) {
                Button(label = strings.cancel, variant = FlareButtonVariant.Secondary, disabled = busy, onClick = onClose)
                Button(label = strings.send, disabled = blocked || busy || value.isBlank(), onClick = { onSend(value) })
            }
        }
    }
}
