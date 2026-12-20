package com.flare.im.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow

/**
 * New friends — friend requests with a note: incoming ones with accept / reject,
 * outgoing ones with their pending status and withdraw. Resolved requests show their outcome without action buttons.
 * Spec: Contacts/NewFriendRequests (`NewFriendRequests`).
 *
 * [onView] receives the request id when the row itself is tapped (open the
 * applicant's detail). Without it the row is inert — no dead affordance. Each
 * action button likewise exists only with its callback ([onAccept], [onReject],
 * [onWithdraw]). A request's [FriendRequest.source] is its own line under the message
 * (the same quiet style, one line with an ellipsis), never on the message's line.
 *
 * Each incoming request answers on its own (Vue `pending` / `errors`): while [pending] holds a request's id, the key
 * being carried out spins and both keys take no taps — other rows stay usable. A failure the host keeps in [errors]
 * shows as a danger line under its row, with [retryLabel] running [onRetry] once the row is no longer pending.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun NewFriendRequests(
    items: List<FriendRequest>,
    emptyText: String? = null,
    acceptLabel: String? = null,
    declineLabel: String? = null,
    onAccept: ((FriendRequest) -> Unit)? = null,
    onReject: ((FriendRequest) -> Unit)? = null,
    onView: ((String) -> Unit)? = null,
    withdrawLabel: String? = null,
    onWithdraw: ((FriendRequest) -> Unit)? = null,
    pending: Map<String, FriendRequestAnswer> = emptyMap(),
    errors: Map<String, String> = emptyMap(),
    retryLabel: String? = null,
    onRetry: ((FriendRequest) -> Unit)? = null,
) {
    val strings = flareStrings()
    val emptyText = emptyText ?: strings.newFriendRequestsEmpty
    val acceptLabel = acceptLabel ?: strings.newFriendRequestsAccept
    val declineLabel = declineLabel ?: strings.newFriendRequestsDecline
    val withdrawLabel = withdrawLabel ?: strings.newFriendRequestsWithdraw
    val colors = flareColors()
    val app = LocalFlareAppStrings.current
    if (items.isEmpty()) {
        EmptyState(title = emptyText)
        return
    }
    LazyColumn(Modifier.fillMaxWidth()) {
        items(items, key = { it.id }) { req ->
            val answering = pending[req.id]
            val outcome = requestOutcome(req.state, app, strings, req.direction)
            RequestRow(req, onView) {
                when {
                    outcome != null -> Text(outcome, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
                    req.direction == FriendRequestDirection.Incoming ->
                        IncomingActions(req, answering, acceptLabel, declineLabel, onAccept, onReject)
                    else -> {
                        Text(strings.newFriendRequestsPending, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
                        if (onWithdraw != null) {
                            Spacer(Modifier.width(FlareSizes.spacingSm))
                            Button(label = withdrawLabel, variant = FlareButtonVariant.Quiet,
                                size = FlareControlSize.Sm, disabled = answering != null,
                                loading = answering == FriendRequestAnswer.Withdraw, onClick = { onWithdraw(req) })
                        }
                    }
                }
            }
            errors[req.id]?.takeIf { outcome == null }?.let { message ->
                Box(Modifier.padding(start = FlareSizes.spacingMd, end = FlareSizes.spacingMd, bottom = FlareSizes.spacingSm)) {
                    StatusBanner(
                        text = message, tone = FlareStatusTone.Danger,
                        actionText = retryLabel?.takeIf { answering == null && onRetry != null },
                        onAction = { onRetry?.invoke(req) },
                    )
                }
            }
        }
    }
}

@Composable
private fun RequestRow(req: FriendRequest, onView: ((String) -> Unit)?, actions: @Composable () -> Unit) {
    val colors = flareColors()
    Row(
        Modifier.fillMaxWidth()
            .then(if (newFriendRequestRowTappable(onView != null)) Modifier.clickable { onView?.invoke(req.id) } else Modifier)
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Avatar(userId = req.userId ?: req.id, displayName = req.name, avatarUrl = req.avatarUrl, localPath = req.avatarLocalPath, size = FlareSizes.avatarSize)
        Spacer(Modifier.width(FlareSizes.spacingMd))
        Column(Modifier.weight(1f)) {
            Text(req.name, color = colors.textPrimary, fontWeight = FontWeight.Medium, fontSize = FlareSizes.fontSizeLg)
            for (line in newFriendRequestLines(req)) {
                Text(line, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm,
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        actions()
    }
}

@Composable
private fun IncomingActions(
    req: FriendRequest, answering: FriendRequestAnswer?, acceptLabel: String, declineLabel: String,
    onAccept: ((FriendRequest) -> Unit)?, onReject: ((FriendRequest) -> Unit)?,
) {
    if (onReject != null) {
        Button(label = declineLabel, variant = FlareButtonVariant.Quiet,
            size = FlareControlSize.Sm, disabled = answering != null,
            loading = answering == FriendRequestAnswer.Reject, onClick = { onReject(req) })
    }
    if (onReject != null && onAccept != null) Spacer(Modifier.width(FlareSizes.spacingSm))
    if (onAccept != null) {
        Button(label = acceptLabel, variant = FlareButtonVariant.Primary,
            size = FlareControlSize.Sm, disabled = answering != null,
            loading = answering == FriendRequestAnswer.Accept, onClick = { onAccept(req) })
    }
}

/** Only a pending row can be answered or withdrawn. Unknown states have no action. */
internal fun requestOutcome(
    state: FriendRequestState, app: FlareAppStrings, strings: FlareStrings,
    direction: FriendRequestDirection = FriendRequestDirection.Incoming,
): String? =
    if (direction == FriendRequestDirection.Outgoing && state != FriendRequestState.Pending) {
        strings.newFriendRequestsProcessed
    } else when (state) {
        FriendRequestState.Sending -> strings.messageSending
        FriendRequestState.Pending -> null
        FriendRequestState.Accepted -> app.contactsAccepted
        FriendRequestState.Rejected -> app.contactsRejected
        FriendRequestState.Cancelled -> app.contactsCancelled
        FriendRequestState.Expired -> strings.messageExpired
        FriendRequestState.Unknown -> app.previewUnknown
    }

/** Row-level tap is only wired when the host supplied [NewFriendRequests]' `onView`. */
internal fun newFriendRequestRowTappable(hasOnView: Boolean): Boolean = hasOnView

/** The quiet lines under a request's name, in order: its message, then its source; blank ones are left out. */
internal fun newFriendRequestLines(request: FriendRequest): List<String> =
    listOfNotNull(request.message, request.source).filter { it.isNotEmpty() }
