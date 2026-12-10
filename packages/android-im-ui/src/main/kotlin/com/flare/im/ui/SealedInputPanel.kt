package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment

enum class FlareSealedKind(val wireName: String) {
    Pin("pin"), Password("password");

    internal fun allows(value: String): Boolean =
        value.length <= 4096 && value.encodeToByteArray().size <= 4096 &&
            (this != Pin || value.all { it in '0'..'9' })
}

/** A one-shot credential. The host supplies the trusted source and prompt. */
@Composable
fun FlareSealedInputPanel(
    kind: FlareSealedKind,
    prompt: String,
    sourceName: String,
    sourceIcon: String?,
    onSubmit: (String) -> Unit,
    onCancel: () -> Unit,
) {
    var secret by remember { mutableStateOf("") }
    var answered by remember { mutableStateOf(false) }
    val strings = flareStrings()
    fun finish(submit: Boolean) {
        if (answered || (submit && secret.isEmpty())) return
        answered = true
        val value = secret
        secret = ""
        if (submit) onSubmit(value) else onCancel()
    }
    DisposableEffect(Unit) {
        onDispose { secret = "" }
    }
    Modal(
        title = prompt,
        onClose = { finish(false) },
        actions = {
            Button(label = strings.cancel, variant = FlareButtonVariant.Secondary, onClick = { finish(false) })
            Button(label = strings.confirm, disabled = secret.isEmpty() || answered, onClick = { finish(true) })
        },
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                FlareIcon(name = flareIconNameOrFallback(sourceIcon) ?: "plugin")
                Text(sourceName, color = flareColors().textSecondary)
            }
            Input(
                value = secret,
                onValueChange = { if (kind.allows(it) && !answered) secret = it },
                placeholder = prompt,
                secure = true,
                inputMode = if (kind == FlareSealedKind.Pin) FlareInputMode.Numeric else FlareInputMode.Text,
                onSubmit = { finish(true) },
            )
        }
    }
}
