package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp

/**
 * Screen-share state reported by the host / RTC plugin.
 * Idle — nothing is being shared, the local user may start. Requesting — a share was requested and the
 * system / plugin has not answered yet. Sharing — the local user is sharing. Viewing — someone else is
 * sharing and the local user is watching. Unavailable — the runtime or plugin does not support it.
 */
enum class FlareScreenShareState { Idle, Requesting, Sharing, Viewing, Unavailable }

enum class FlareScreenShareAction { Start, Stop, Cancel }

/** Semantic tone per state; every state also carries an icon and text, never colour alone. */
fun screenShareTone(state: FlareScreenShareState): FlareStatusTone = when (state) {
    FlareScreenShareState.Idle -> FlareStatusTone.Neutral
    FlareScreenShareState.Requesting -> FlareStatusTone.Warning
    FlareScreenShareState.Sharing -> FlareStatusTone.Success
    FlareScreenShareState.Viewing -> FlareStatusTone.Info
    FlareScreenShareState.Unavailable -> FlareStatusTone.Neutral
}

/** Kit icon per state; the same semantic names resolve on Vue / Flutter / iOS. */
fun screenShareIconName(state: FlareScreenShareState): String = when (state) {
    FlareScreenShareState.Idle -> "screen-share"
    FlareScreenShareState.Requesting -> "refresh"
    FlareScreenShareState.Sharing -> "video"
    FlareScreenShareState.Viewing -> "eye"
    FlareScreenShareState.Unavailable -> "warning"
}

/**
 * Which actions are visible, and whether they may be pressed.
 * [start] only while idle, [stop] only while sharing (a viewer can never stop someone else's share),
 * [cancel] only while requesting; [enabled] is false while busy so visible actions keep their place.
 */
data class FlareScreenShareActions(
    val start: Boolean,
    val stop: Boolean,
    val cancel: Boolean,
    val enabled: Boolean,
) {
    operator fun contains(action: FlareScreenShareAction): Boolean = when (action) {
        FlareScreenShareAction.Start -> start
        FlareScreenShareAction.Stop -> stop
        FlareScreenShareAction.Cancel -> cancel
    }

    fun isEmpty(): Boolean = !start && !stop && !cancel

    fun isNotEmpty(): Boolean = !isEmpty()
}

/**
 * Actions the host may currently trigger. Viewing and unavailable never expose one — an unsupported
 * runtime shows the reason instead of a button that would do nothing. Visibility ignores [busy] on
 * purpose so buttons do not disappear mid-command.
 */
fun screenShareActions(
    state: FlareScreenShareState,
    hasStart: Boolean,
    hasStop: Boolean,
    hasCancel: Boolean,
    busy: Boolean = false,
): FlareScreenShareActions = FlareScreenShareActions(
    start = state == FlareScreenShareState.Idle && hasStart,
    stop = state == FlareScreenShareState.Sharing && hasStop,
    cancel = state == FlareScreenShareState.Requesting && hasCancel,
    enabled = !busy,
)

/** Only one action can be visible in any share state. Keep its place while a request is pending. */
internal data class ScreenShareControl(
    val action: FlareScreenShareAction,
    val variant: FlareButtonVariant,
    val icon: String?,
    val onClick: (() -> Unit)?,
)

internal fun screenShareControl(
    state: FlareScreenShareState,
    busy: Boolean,
    onStart: (() -> Unit)?,
    onStop: (() -> Unit)?,
    onCancel: (() -> Unit)?,
): ScreenShareControl? {
    val actions = screenShareActions(state, onStart != null, onStop != null, onCancel != null, busy)
    val shareIcon = screenShareIconName(FlareScreenShareState.Idle)
    return when {
        actions.start -> ScreenShareControl(FlareScreenShareAction.Start, FlareButtonVariant.Primary, shareIcon, onStart.takeIf { actions.enabled })
        actions.stop -> ScreenShareControl(FlareScreenShareAction.Stop, FlareButtonVariant.Danger, shareIcon, onStop.takeIf { actions.enabled })
        actions.cancel -> ScreenShareControl(FlareScreenShareAction.Cancel, FlareButtonVariant.Secondary, null, onCancel.takeIf { actions.enabled })
        else -> null
    }
}

/**
 * Screen-share control and status panel for an ongoing call. Capture, source enumeration and encoding
 * belong to the host / RTC plugin; this view only presents the reported state and dispatches
 * start / stop / cancel intents. Permission denial is NOT handled here: the host renders
 * `PermissionPrompt(kind = FlarePermissionKind.Screen, state = FlarePermissionState.Denied)` instead,
 * so one intent keeps exactly one path. Spec: Call/ScreenShare (`ScreenShare`).
 */
@Suppress("NAME_SHADOWING")
@Composable
fun ScreenShare(
    state: FlareScreenShareState,
    sourceLabel: String? = null,
    presenterName: String? = null,
    detail: String? = null,
    busy: Boolean = false,
    title: String? = null,
    idleText: String? = null,
    requestingText: String? = null,
    sharingText: String? = null,
    viewingText: String? = null,
    unavailableText: String? = null,
    sourceRowLabel: String? = null,
    presenterRowLabel: String? = null,
    startText: String? = null,
    stopText: String? = null,
    cancelText: String? = null,
    onStart: (() -> Unit)? = null,
    onStop: (() -> Unit)? = null,
    onCancel: (() -> Unit)? = null,
) {
    val strings = flareStrings()
    val title = title ?: strings.screenShareTitle
    val colors = flareColors()
    val stateText = when (state) {
        FlareScreenShareState.Idle -> idleText ?: strings.screenShareIdle
        FlareScreenShareState.Requesting -> requestingText ?: strings.screenShareRequesting
        FlareScreenShareState.Sharing -> sharingText ?: strings.screenShareSharing
        FlareScreenShareState.Viewing -> viewingText ?: strings.screenShareViewing
        FlareScreenShareState.Unavailable -> unavailableText ?: strings.screenShareUnavailable
    }
    val control = screenShareControl(state, busy, onStart, onStop, onCancel)
    val source = if (state == FlareScreenShareState.Sharing) sourceLabel?.trim().orEmpty() else ""
    val presenter = if (state == FlareScreenShareState.Viewing) presenterName?.trim().orEmpty() else ""

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(FlareSizes.radiusXl))
            .background(colors.bgPrimary)
            .border(1.dp, colors.borderPrimary, RoundedCornerShape(FlareSizes.radiusXl))
            .padding(FlareSizes.spacingLg)
            .semantics { contentDescription = title },
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
    ) {
        Text(title, color = colors.textPrimary, fontSize = FlareSizes.fontSize2xl, fontWeight = FontWeight.SemiBold)
        ScreenShareStatus(state, stateText, detail?.trim().orEmpty(), colors)
        if (state == FlareScreenShareState.Requesting) {
            ProgressBar(tone = FlareProgressBarTone.Warning, label = stateText)
        }
        if (source.isNotEmpty()) ScreenShareMetaRow(sourceRowLabel ?: strings.screenShareSourceRow, source, colors)
        if (presenter.isNotEmpty()) ScreenShareMetaRow(presenterRowLabel ?: strings.screenSharePresenterRow, presenter, colors)
        if (control != null) {
            val label = when (control.action) {
                FlareScreenShareAction.Start -> startText ?: strings.screenShareStart
                FlareScreenShareAction.Stop -> stopText ?: strings.screenShareStop
                FlareScreenShareAction.Cancel -> cancelText ?: strings.screenShareCancel
            }
            Button(
                label = label, variant = control.variant, icon = control.icon, size = FlareControlSize.Lg,
                disabled = busy, onClick = control.onClick,
            )
        }
    }
}

@Composable
private fun ScreenShareStatus(state: FlareScreenShareState, stateText: String, detail: String, colors: FlareColors) {
    val tone = statusToneColor(colors, screenShareTone(state))
    val shape = RoundedCornerShape(FlareSizes.radiusLg)
    Row(
        modifier = Modifier.fillMaxWidth().clip(shape)
            .background(tone.copy(alpha = FlareOpacity.tintWeak))
            .border(1.dp, tone.copy(alpha = FlareOpacity.tintStrong), shape)
            .padding(FlareSizes.spacingMd)
            .semantics { liveRegion = LiveRegionMode.Polite },
        verticalAlignment = Alignment.Top,
    ) {
        FlareIcon(screenShareIconName(state), size = FlareSizes.iconSizeMd, tint = tone)
        Spacer(Modifier.width(FlareSizes.spacingMd))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            Text(stateText, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, fontWeight = FontWeight.SemiBold)
            if (detail.isNotEmpty()) Text(detail, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
        }
    }
}

@Composable
private fun ScreenShareMetaRow(label: String, value: String, colors: FlareColors) {
    Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
        Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
        Text(value, color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd, modifier = Modifier.weight(1f))
    }
}
