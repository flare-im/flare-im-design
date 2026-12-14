package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.autofill.AutofillNode
import androidx.compose.ui.autofill.AutofillType
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalAutofill
import androidx.compose.ui.platform.LocalAutofillTree

/** Credential purpose, independent of the keyboard or current visibility of a password. */
enum class FlareInputAutofill { Username, Password, NewPassword, OneTimeCode }

@OptIn(ExperimentalComposeUiApi::class)
internal fun FlareInputAutofill.platformType(): AutofillType = when (this) {
    FlareInputAutofill.Username -> AutofillType.Username
    FlareInputAutofill.Password -> AutofillType.Password
    FlareInputAutofill.NewPassword -> AutofillType.NewPassword
    FlareInputAutofill.OneTimeCode -> AutofillType.SmsOtpCode
}

@OptIn(ExperimentalComposeUiApi::class)
@Composable
internal fun Modifier.inputAutofill(purpose: FlareInputAutofill?, onFill: (String) -> Unit): Modifier {
    if (purpose == null) return this
    val autofill = LocalAutofill.current ?: return this
    val tree = LocalAutofillTree.current
    val fill by rememberUpdatedState(onFill)
    val node = remember(purpose) {
        AutofillNode(autofillTypes = listOf(purpose.platformType()), onFill = { fill(it) })
    }
    var focused by remember(node) { mutableStateOf(false) }
    // A node belongs only to this editor and task. Remove it on disable, mode change and dismissal.
    DisposableEffect(tree, node) {
        tree += node
        onDispose {
            tree.children.remove(node.id)
            autofill.cancelAutofillForNode(node)
        }
    }
    // A programmatic focus request after registration can precede the first layout.
    return onGloballyPositioned {
        val firstLayout = node.boundingBox == null
        node.boundingBox = it.boundsInWindow()
        if (firstLayout && focused) autofill.requestAutofillForNode(node)
    }.onFocusChanged {
        focused = it.isFocused
        if (focused && node.boundingBox != null) autofill.requestAutofillForNode(node)
        else if (!focused) autofill.cancelAutofillForNode(node)
    }
}
