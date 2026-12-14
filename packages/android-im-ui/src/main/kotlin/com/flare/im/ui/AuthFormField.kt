package com.flare.im.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.focusGroup
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.material3.Text
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

internal data class AuthField(val label: String?, val error: String?)
internal val LocalAuthField = compositionLocalOf<AuthField?> { null }

@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun AuthFormField(
    layout: AuthLayout, label: String?, required: Boolean, hint: String?, error: String?, counter: String?,
    content: @Composable () -> Unit,
) {
    val strings = flareStrings()
    val qualifier = if (required) strings.pluginFormRequired else strings.inviteCodeOptional
    val field = AuthField(label?.let { "$it $qualifier" }, error)
    // Scroll the entire field, including the persistent label and feedback, when the IME
    // changes the viewport or asynchronous validation inserts another line.
    val requester = remember { BringIntoViewRequester() }
    var focused by remember { mutableStateOf(false) }
    LaunchedEffect(focused, layout.height, error, hint) {
        if (focused) {
            withFrameNanos { }
            requester.bringIntoView()
        }
    }
    Column(
        Modifier.fillMaxWidth().bringIntoViewRequester(requester)
            .onFocusChanged { focused = it.hasFocus }.focusGroup(),
    ) {
        if (label != null) {
            AuthLabel(label, qualifier.takeUnless { required })
            Spacer(Modifier.height(layout.labelGap))
        }
        CompositionLocalProvider(LocalAuthField provides field) { content() }
        if (error != null || hint != null || counter != null) AuthFieldNote(error, hint, counter)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun AuthLabel(label: String, optional: String?) {
    val colors = flareColors()
    FlowRow(
        Modifier.clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(9.dp),
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
    ) {
        Text(label, color = colors.textPrimary, fontWeight = FontWeight.SemiBold,
            fontSize = FlareSizes.fontSizeXl, lineHeight = 22.sp, letterSpacing = 0.sp)
        if (optional != null) {
            Text(optional, modifier = Modifier.align(Alignment.CenterVertically), color = colors.textSecondary,
                fontSize = FlareSizes.fontSizeLg, lineHeight = 20.sp, letterSpacing = 0.sp)
        }
    }
}

@Composable
private fun AuthFieldNote(error: String?, hint: String?, counter: String?) {
    val colors = flareColors()
    val ink = if (error == null) colors.textSecondary else colors.errorText
    Row(Modifier.fillMaxWidth().padding(top = FlareSizes.spacing2xs)) {
        if (error != null) {
            Box(Modifier.padding(top = 2.dp)) { FlareIcon("error", size = FlareSizes.iconSizeSm, tint = ink) }
            Spacer(Modifier.width(7.dp))
        }
        Text(
            error ?: hint.orEmpty(), color = ink, fontSize = FlareSizes.fontSizeLg,
            lineHeight = 21.sp, letterSpacing = 0.sp,
            modifier = Modifier.weight(1f).semantics { if (error != null) liveRegion = LiveRegionMode.Polite },
        )
        if (counter != null) Text(counter, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
    }
}
