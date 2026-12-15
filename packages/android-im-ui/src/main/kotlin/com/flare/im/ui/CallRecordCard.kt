package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp

/** A call record's conversation kind. Spec: dataTypes `FlareCallRecordScope`. */
enum class FlareCallRecordScope { Single, Group }

/** Where the recorded call is. Spec: dataTypes `FlareCallRecordState`. */
enum class FlareCallRecordState { Ringing, Ongoing, Ended }

/** Why an ended call ended. Spec: dataTypes `FlareCallEndReason`. */
enum class FlareCallEndReason { Completed, Cancelled, Declined, Missed, Busy, Unavailable, Failed }

/** The status line a call record shows, viewer-relative (spec/call-record-vectors.json `rules.status`). */
enum class FlareCallRecordStatus {
    WaitingAnswer, Incoming, GroupRinging, InCall, GroupOngoing, GroupInProgress, Duration, GroupEndedDuration,
    GroupEnded, CancelledByYou, CancelledByCaller, DeclinedByPeer, DeclinedByYou, NoAnswer, Missed, PeerBusy,
    MissedBusy, Unavailable, Failed,
}

/** The status line's tone: [Danger] for a call the viewer did not pick up. */
enum class FlareCallRecordTone { Neutral, Danger }

/** The one action a call record offers. */
enum class FlareCallRecordAction { Join, CallBack }

/** The status line for the viewer (spec/call-record-vectors.json `rules.status`). A missing [endReason] reads completed. */
fun flareCallRecordStatus(
    scope: FlareCallRecordScope,
    state: FlareCallRecordState,
    viewerIsInitiator: Boolean,
    endReason: FlareCallEndReason? = null,
    durationSeconds: Int? = null,
    joinedCount: Int? = null,
): FlareCallRecordStatus {
    val group = scope == FlareCallRecordScope.Group
    when (state) {
        FlareCallRecordState.Ringing -> return when {
            group -> FlareCallRecordStatus.GroupRinging
            viewerIsInitiator -> FlareCallRecordStatus.WaitingAnswer
            else -> FlareCallRecordStatus.Incoming
        }
        FlareCallRecordState.Ongoing -> return when {
            !group -> FlareCallRecordStatus.InCall
            (joinedCount ?: 0) >= 1 -> FlareCallRecordStatus.GroupOngoing
            else -> FlareCallRecordStatus.GroupInProgress
        }
        FlareCallRecordState.Ended -> Unit
    }
    val reason = endReason ?: FlareCallEndReason.Completed
    if (group) {
        return when (reason) {
            FlareCallEndReason.Completed ->
                if (durationSeconds == null) FlareCallRecordStatus.GroupEnded else FlareCallRecordStatus.GroupEndedDuration
            FlareCallEndReason.Unavailable -> FlareCallRecordStatus.Unavailable
            FlareCallEndReason.Failed -> FlareCallRecordStatus.Failed
            else -> FlareCallRecordStatus.GroupEnded
        }
    }
    return when (reason) {
        FlareCallEndReason.Completed -> FlareCallRecordStatus.Duration
        FlareCallEndReason.Cancelled ->
            if (viewerIsInitiator) FlareCallRecordStatus.CancelledByYou else FlareCallRecordStatus.CancelledByCaller
        FlareCallEndReason.Declined ->
            if (viewerIsInitiator) FlareCallRecordStatus.DeclinedByPeer else FlareCallRecordStatus.DeclinedByYou
        FlareCallEndReason.Missed -> if (viewerIsInitiator) FlareCallRecordStatus.NoAnswer else FlareCallRecordStatus.Missed
        FlareCallEndReason.Busy -> if (viewerIsInitiator) FlareCallRecordStatus.PeerBusy else FlareCallRecordStatus.MissedBusy
        FlareCallEndReason.Unavailable -> FlareCallRecordStatus.Unavailable
        FlareCallEndReason.Failed -> FlareCallRecordStatus.Failed
    }
}

/** A call the viewer did not pick up reads in the danger tone. */
fun flareCallRecordTone(status: FlareCallRecordStatus): FlareCallRecordTone =
    if (status == FlareCallRecordStatus.Missed) FlareCallRecordTone.Danger else FlareCallRecordTone.Neutral

/**
 * The one action the card offers, or null (spec/call-record-vectors.json `rules.action`): join a group call in
 * progress, call back after a 1:1 call; nothing while the plugin is unavailable.
 */
fun flareCallRecordAction(
    scope: FlareCallRecordScope,
    state: FlareCallRecordState,
    canJoin: Boolean,
    canCallBack: Boolean,
    disabled: Boolean = false,
): FlareCallRecordAction? = when {
    disabled -> null
    scope == FlareCallRecordScope.Group && state != FlareCallRecordState.Ended && canJoin -> FlareCallRecordAction.Join
    scope == FlareCallRecordScope.Single && state == FlareCallRecordState.Ended && canCallBack -> FlareCallRecordAction.CallBack
    else -> null
}

/** A call's length: mm:ss under an hour, h:mm:ss from an hour (spec/call-record-vectors.json `duration`). */
fun flareCallDurationLabel(seconds: Int): String {
    val total = seconds.coerceAtLeast(0)
    val hours = total / 3600
    val minutes = (total % 3600) / 60
    val rest = total % 60
    return if (hours > 0) "%d:%02d:%02d".format(hours, minutes, rest) else "%02d:%02d".format(minutes, rest)
}

/** The status line's copy in [strings]. */
fun flareCallRecordStatusText(
    strings: FlareStrings,
    status: FlareCallRecordStatus,
    joinedCount: Int? = null,
    durationSeconds: Int? = null,
): String {
    val duration = flareCallDurationLabel(durationSeconds ?: 0)
    return when (status) {
        FlareCallRecordStatus.WaitingAnswer -> strings.callRecordWaitingAnswer
        FlareCallRecordStatus.Incoming -> strings.callRecordIncoming
        FlareCallRecordStatus.GroupRinging -> strings.callRecordGroupRinging
        FlareCallRecordStatus.InCall -> strings.callRecordInCall
        FlareCallRecordStatus.GroupOngoing -> strings.callRecordGroupOngoing.replace("{n}", "${joinedCount ?: 0}")
        FlareCallRecordStatus.GroupInProgress -> strings.callRecordGroupInProgress
        FlareCallRecordStatus.Duration -> strings.callRecordDuration.replace("{duration}", duration)
        FlareCallRecordStatus.GroupEndedDuration -> strings.callRecordGroupEndedDuration.replace("{duration}", duration)
        FlareCallRecordStatus.GroupEnded -> strings.callRecordGroupEnded
        FlareCallRecordStatus.CancelledByYou -> strings.callRecordCancelledByYou
        FlareCallRecordStatus.CancelledByCaller -> strings.callRecordCancelledByCaller
        FlareCallRecordStatus.DeclinedByPeer -> strings.callRecordDeclinedByPeer
        FlareCallRecordStatus.DeclinedByYou -> strings.callRecordDeclinedByYou
        FlareCallRecordStatus.NoAnswer -> strings.callRecordNoAnswer
        FlareCallRecordStatus.Missed -> strings.callRecordMissed
        FlareCallRecordStatus.PeerBusy -> strings.callRecordPeerBusy
        FlareCallRecordStatus.MissedBusy -> strings.callRecordMissedBusy
        FlareCallRecordStatus.Unavailable -> strings.callRecordUnavailable
        FlareCallRecordStatus.Failed -> strings.callRecordFailed
    }
}

/** Test tag of the tappable callback card or the group join button. */
const val CALL_RECORD_ACTION_TAG = "flare-call-record-action"

/** Optional context supplied by the timeline outside the plugin renderer. */
data class FlareCallRecordDetails(val peer: String, val timeLabel: String?)
val LocalCallRecordDetails = compositionLocalOf<FlareCallRecordDetails?> { null }

internal fun callRecordMediaLabel(name: String, status: FlareCallRecordStatus, outgoing: Boolean, strings: FlareStrings): String {
    if (status != FlareCallRecordStatus.Duration) return name
    val direction = if (outgoing) strings.callRecordDirectionOutgoing else strings.callRecordDirectionIncoming
    return "$name · $direction"
}

internal enum class CallPrompt { Details, Confirm }

internal fun callRecordPrompt(action: FlareCallRecordAction?, enabled: Boolean, details: FlareCallRecordDetails?): CallPrompt? =
    when {
        action == null || !enabled -> null
        action == FlareCallRecordAction.CallBack && details != null -> CallPrompt.Details
        else -> CallPrompt.Confirm
    }

/**
 * The call record in the chat timeline — the media icon, one viewer-relative status line, the media name and at most
 * one action. Spec: Call/CallRecordCard (`CallRecordCard`); the rules are the shared table
 * spec/call-record-vectors.json ([flareCallRecordStatus], [flareCallRecordTone], [flareCallRecordAction]).
 *
 * Presentational only: the host maps the call plugin's record and the viewer's own facts onto these parameters and
 * owns what [onJoin] and [onCallBack] do. [canJoin] (a group call in progress the viewer is not in) and [canCallBack]
 * (calls available for this conversation) are the host's decisions; [disabled] (the plugin is unavailable) keeps the
 * record and drops the action, and [busy] shows the action in progress without taking another tap.
 *
 * The card is the message's card surface (the kit card shell, at most `componentRichCardWidth` like every card): the
 * timeline draws no bubble around it. A completed 1:1 record is the callback target and asks for confirmation;
 * only an in-progress group call adds a separate join button, matching Flutter.
 */
@Composable
fun CallRecordCard(
    media: FlareCallMode,
    scope: FlareCallRecordScope,
    state: FlareCallRecordState,
    viewerIsInitiator: Boolean,
    canJoin: Boolean,
    canCallBack: Boolean,
    modifier: Modifier = Modifier,
    endReason: FlareCallEndReason? = null,
    durationSeconds: Int? = null,
    joinedCount: Int? = null,
    disabled: Boolean = false,
    busy: Boolean = false,
    onJoin: (() -> Unit)? = null,
    onCallBack: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val status = flareCallRecordStatus(scope, state, viewerIsInitiator, endReason, durationSeconds, joinedCount)
    val danger = flareCallRecordTone(status) == FlareCallRecordTone.Danger
    val action = flareCallRecordAction(scope, state, canJoin, canCallBack, disabled)
    val text = flareCallRecordStatusText(strings, status, joinedCount, durationSeconds)
    val name = if (media == FlareCallMode.Video) strings.callRecordVideo else strings.callRecordVoice
    val mediaText = callRecordMediaLabel(name, status, viewerIsInitiator, strings)
    val accent = if (danger) colors.error else colors.primary
    val ink = if (danger) colors.errorText else colors.primaryText
    val quote = LocalFlareCardQuote.current
    val details = LocalCallRecordDetails.current
    val join = action == FlareCallRecordAction.Join
    val handler = if (join) onJoin else onCallBack
    val first = callRecordPrompt(action, !busy && handler != null, details)
    val callbackEnabled = action == FlareCallRecordAction.CallBack && first != null
    var prompt by remember(media, scope, state, endReason, durationSeconds, joinedCount, viewerIsInitiator, action, first, details) {
        mutableStateOf<CallPrompt?>(null)
    }
    Box(modifier) {
        FlareMessageCardShell(card = true, quote = quote, padded = false, fillWidth = false) { shell ->
            val callback = if (action == FlareCallRecordAction.CallBack) {
                Modifier.testTag(CALL_RECORD_ACTION_TAG)
                    .heightIn(min = FlareSizes.touchTarget)
                    .clip(RoundedCornerShape(FlareSizes.radiusLg))
                    .then(if (onCallBack != null) Modifier.clickable(
                        enabled = callbackEnabled,
                        role = Role.Button,
                        onClickLabel = if (details == null) strings.callRecordCallBack else strings.callRecordDetails,
                    ) { if (prompt == null) prompt = first } else Modifier)
            } else Modifier
            Row(
                shell.then(callback).padding(horizontal = FlareSizes.spacingSm,
                    vertical = if (callbackEnabled) FlareSizes.spacing2xs else FlareSizes.spacingXs),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                Box(
                    Modifier.size(FlareSizes.controlHeightSm).clip(CircleShape).background(accent.copy(alpha = FlareOpacity.tintWeak))
                        .clearAndSetSemantics {},
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(flareIconVector(if (media == FlareCallMode.Video) "video" else "phone"), contentDescription = null, tint = ink,
                        modifier = Modifier.size(FlareSizes.iconSizeMd))
                }
                // One node for what the card says; the action names itself.
                Column(
                    Modifier.weight(1f, fill = false).clearAndSetSemantics {
                        contentDescription = mediaText
                        stateDescription = text
                    },
                    verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
                ) {
                    Text(text, color = if (danger) colors.errorText else colors.textPrimary,
                        fontSize = FlareSizes.fontSizeLg.value.sp, fontWeight = FontWeight.Medium,
                        lineHeight = (FlareSizes.fontSizeLg.value * FlareSizes.lineHeightSnug).sp)
                    Text(mediaText, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm.value.sp,
                        lineHeight = (FlareSizes.fontSizeSm.value * FlareSizes.lineHeightSnug).sp,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (join && onJoin != null) {
                    Box(Modifier.testTag(CALL_RECORD_ACTION_TAG)) {
                        Button(
                            label = strings.callRecordJoin,
                            variant = FlareButtonVariant.Secondary,
                            size = FlareControlSize.Sm,
                            loading = busy,
                            onClick = { if (prompt == null) prompt = first },
                        )
                    }
                }
            }
        }
    }
    if (prompt != null && first != null) {
        val showDetails = prompt == CallPrompt.Details && details != null
        val title = if (showDetails || join) strings.callRecordDetails else strings.callRecordCallBack
        Modal(
            title = "$title · $name",
            onClose = { prompt = null },
            footer = {
                Row(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                    Button(label = strings.cancel, variant = FlareButtonVariant.Secondary,
                        onClick = { prompt = null })
                    val confirm = when {
                        showDetails -> strings.callRecordCallBack
                        join -> strings.callRecordJoinCall
                        else -> strings.confirm
                    }
                    Button(label = confirm, onClick = {
                        if (showDetails) prompt = CallPrompt.Confirm
                        else if (prompt == CallPrompt.Confirm) {
                            prompt = null
                            handler?.invoke()
                        }
                    })
                }
            },
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                if (showDetails) {
                    Text(details.peer, color = colors.textPrimary)
                    details.timeLabel?.let { Text(it, color = colors.textSecondary) }
                }
                Text(if (showDetails || join) text else strings.callRecordConfirmCallBack, color = colors.textPrimary)
            }
        }
    }
}
