package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.runtime.rememberUpdatedState
import kotlinx.coroutines.delay

/**
 * The registration form's invite-code field. Spec: Form/InviteCodeField (`InviteCodeField`).
 *
 * The app decides whether it exists ([mode]), the person types or pastes a code, the field
 * normalizes it the way the server reads it (what reaches [onValueChange] is already normalized) and
 * — once the code is complete — asks the host to pre-check it through [onCheck]. The host owns the
 * request: it sets [checking], then hands back [checkResult] (or an [error] it has already localized).
 * The field never touches the network. With [onScan] it shows a scan button at the end of the input;
 * the host scans and writes the code back through [onValueChange].
 */
@Composable
fun InviteCodeField(
    value: String,
    onValueChange: (String) -> Unit,
    mode: FlareInviteCodeMode = FlareInviteCodeMode.Optional,
    /** Deep-link value applied once while the field is empty. */
    prefill: String? = null,
    checking: Boolean = false,
    checkResult: FlareInviteCodeCheckResult? = null,
    /** Host-localized error shown instead of the hint; wins over [checkResult]. */
    error: String? = null,
    disabled: Boolean = false,
    label: String? = null,
    placeholder: String? = null,
    /** A complete, normalized code the host should pre-check; debounced after typing stops. */
    onCheck: ((String) -> Unit)? = null,
    /** Shows a scan button at the end of the input. The host opens its scanner and writes the code it reads back. */
    onScan: (() -> Unit)? = null,
    hint: String? = null,
    focusRequester: FocusRequester? = null,
    onNext: (() -> Unit)? = null,
    onBlur: (() -> Unit)? = null,
) {
    val state = inviteCodeFieldState(mode, value, checking, checkResult, error, disabled)
    if (state == FlareInviteCodeFieldState.Off) return
    val strings = flareStrings()
    val auth = LocalAuthLayout.current != null

    // Deep-link prefill: applied once, while the field is empty. A person who clears the field
    // afterwards is not re-filled.
    var prefillApplied by remember { mutableStateOf(false) }
    LaunchedEffect(prefill, mode) {
        if (prefillApplied || prefill.isNullOrEmpty() || value.isNotEmpty()) return@LaunchedEffect
        val next = normalizeInviteCode(prefill)
        if (inviteCodeToCheck(next) == null) return@LaunchedEffect
        prefillApplied = true
        onValueChange(next)
    }

    // Debounced pre-check: one request about 400 ms after the last change, and only for a complete
    // code. Keyed on the value, so every keystroke restarts the wait.
    val check by rememberUpdatedState(onCheck)
    val codeToCheck = inviteCodeToCheck(value, mode, disabled)
    LaunchedEffect(codeToCheck, onCheck != null) {
        if (codeToCheck == null || check == null || !error.isNullOrEmpty() || checkResult != null) return@LaunchedEffect
        delay(FLARE_INVITE_CHECK_DEBOUNCE_MS)
        check?.invoke(codeToCheck)
    }

    val resultMatches = inviteCodeToCheck(value) != null
    val errorLine = when {
        !error.isNullOrEmpty() -> error
        value.length >= 4 && !resultMatches -> strings.inviteCodeInvalid
        state == FlareInviteCodeFieldState.Invalid && resultMatches -> strings.inviteCodeInvalid
        else -> null
    }
    val status = state == FlareInviteCodeFieldState.Checking ||
        (state == FlareInviteCodeFieldState.Valid && resultMatches)
    val scan: (@Composable () -> Unit)? = onScan?.let {
        { InviteScan(auth, disabled, it) }
    }
    FormField(
        label = label ?: strings.inviteCodeLabel,
        required = mode == FlareInviteCodeMode.Required,
        error = errorLine,
        hint = hint.takeUnless { status },
    ) {
        Column(Modifier.fillMaxWidth()) {
            Row(
                Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(Modifier.weight(1f)) {
                    Input(
                        value = value, onValueChange = { raw -> onValueChange(normalizeInviteCode(raw)) },
                        placeholder = placeholder ?: strings.inviteCodePlaceholder,
                        disabled = disabled, monospace = !auth, focusRequester = focusRequester,
                        onNext = onNext, onBlur = onBlur, trailing = scan.takeIf { auth },
                    )
                }
                if (!auth) scan?.invoke()
            }
            if (status) InviteCheckStatus(checking, checkResult?.inviterDisplayName?.trim(), auth)
        }
    }
}

@Composable
private fun InviteScan(auth: Boolean, disabled: Boolean, scan: () -> Unit) {
    val label = flareStrings().inviteCodeScan
    if (auth) {
        FlareIconControl(label, scan, enabled = !disabled) {
            FlareIcon("scan", size = FlareSizes.iconSizeMd)
        }
    } else {
        IconButton(icon = "scan", contentDescription = label, variant = FlareIconButtonVariant.Tinted,
            disabled = disabled, onClick = scan)
    }
}

@Composable
private fun InviteCheckStatus(checking: Boolean, inviter: String?, auth: Boolean) {
    val strings = flareStrings()
    val colors = flareColors()
    val ink = when {
        checking -> colors.textSecondary
        auth -> colors.authSuccess
        else -> colors.successText
    }
    val text = when {
        checking -> strings.inviteCodeChecking
        !inviter.isNullOrEmpty() -> strings.inviteCodeInviter.replace("{name}", inviter)
        else -> strings.inviteCodeValid
    }
    val font = if (auth) FlareSizes.fontSizeLg else FlareSizes.fontSizeSm
    Spacer(Modifier.height(FlareSizes.spacing2xs))
    Row(Modifier.semantics { liveRegion = LiveRegionMode.Polite }, verticalAlignment = Alignment.CenterVertically) {
        if (checking) BusySpinner(FlareSizes.iconSizeSm, ink, strings.loading)
        else FlareIcon("success", size = FlareSizes.iconSizeSm, tint = ink)
        Spacer(Modifier.width(if (auth) 7.dp else FlareSizes.spacing2xs))
        Text(text, color = ink, fontSize = font, lineHeight = font * 1.5f, letterSpacing = 0.sp)
    }
}
