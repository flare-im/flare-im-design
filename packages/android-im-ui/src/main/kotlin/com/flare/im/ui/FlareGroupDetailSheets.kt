package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight

/** The visible choice and the answer sent to the host stay together. */
internal enum class GroupJoinDecision(
    val label: (FlareGroupDetailLabels) -> String,
    val variant: FlareButtonVariant,
    val approved: Boolean,
) {
    Approve(FlareGroupDetailLabels::approve, FlareButtonVariant.Primary, true),
    Reject(FlareGroupDetailLabels::reject, FlareButtonVariant.Secondary, false),
}

@Composable
internal fun GroupJoinRequestsSheet(
    labels: FlareGroupDetailLabels,
    joinRequests: List<FlareGroupJoinRequestView>,
    loading: Boolean,
    onRespondRequest: (String, Boolean) -> Unit,
    onClose: () -> Unit,
) {
    val colors = flareColors()
    BottomSheet(onClose = onClose, title = labels.joinRequests) {
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                .padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
        ) {
            if (loading && joinRequests.isEmpty()) {
                Row(Modifier.fillMaxWidth().padding(FlareSizes.spacingLg), horizontalArrangement = Arrangement.Center) {
                    BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
                }
            } else if (joinRequests.isEmpty()) {
                Text(labels.noRequests, color = colors.textTertiary, fontSize = FlareSizes.fontSizeLg)
            } else {
                joinRequests.forEach { req ->
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Avatar(userId = req.applicantId, displayName = req.applicantName, size = FlareSizes.avatarSize)
                        Spacer(Modifier.width(FlareSizes.spacingMd))
                        Column(Modifier.weight(1f)) {
                            Text(req.applicantName, color = colors.textPrimary, fontWeight = FontWeight.Medium, fontSize = FlareSizes.fontSizeXl)
                            req.message?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd) }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                            GroupJoinDecision.entries.forEach { decision ->
                                Button(
                                    label = decision.label(labels),
                                    variant = decision.variant,
                                    size = FlareControlSize.Sm,
                                    maintainTouchTarget = true,
                                    onClick = { onRespondRequest(req.requestId, decision.approved) },
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
internal fun GroupInviteLinkDialog(
    labels: FlareGroupDetailLabels,
    inviteCode: String?,
    loading: Boolean,
    onClose: () -> Unit,
) {
    val colors = flareColors()
    val clipboard = LocalClipboardManager.current
    FormDialog(
        title = labels.inviteLink,
        confirmLabel = labels.copyCode,
        cancelLabel = labels.close,
        onClose = onClose,
        onConfirm = {
            inviteCode?.let { clipboard.setText(AnnotatedString(it)) }
            onClose()
        },
        confirmEnabled = !inviteCode.isNullOrEmpty(),
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
            Text(labels.inviteLinkHint, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd)
            if (loading && inviteCode.isNullOrEmpty()) {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
                    BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
                }
            } else if (inviteCode.isNullOrEmpty()) {
                Text(labels.cannotGenerate, color = colors.textTertiary)
            } else {
                FlareQrMatrix(payload = inviteCode, label = labels.inviteLink)
                Text(labels.inviteCodeLabel, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd)
                Text(inviteCode, color = colors.textPrimary, fontWeight = FontWeight.SemiBold, fontSize = FlareSizes.fontSize3xl)
            }
        }
    }
}
