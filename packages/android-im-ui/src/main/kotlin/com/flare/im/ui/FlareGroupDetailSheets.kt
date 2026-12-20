package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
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
    Reject(FlareGroupDetailLabels::reject, FlareButtonVariant.Secondary, false),
    Approve(FlareGroupDetailLabels::approve, FlareButtonVariant.Primary, true),
}

@Composable
internal fun GroupJoinRequestsSheet(
    labels: FlareGroupDetailLabels,
    joinRequests: List<FlareGroupJoinRequestView>,
    loading: Boolean,
    failed: Boolean,
    onRetry: () -> Unit,
    onRespondRequest: (String, Boolean) -> Unit,
    onClose: () -> Unit,
) {
    val colors = flareColors()
    BottomSheet(onClose = onClose, title = labels.joinRequests, fill = true) {
        if (failed && !loading) StatusBanner(
            text = LocalFlareAppStrings.current.groupDetailJoinRequestsLoadFailed,
            tone = FlareStatusTone.Warning, actionText = flareStrings().retry, onAction = onRetry,
        )
        if (joinRequests.isEmpty() && !failed) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(if (loading) labels.loading else labels.noRequests, color = colors.textPrimary)
            }
        } else LazyColumn(Modifier.fillMaxSize()) {
            items(joinRequests, key = { it.requestId }) { req ->
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingLg),
                ) {
                    Avatar(req.applicantId, req.applicantName, avatarUrl = req.avatarUrl, localPath = req.avatarLocalPath, size = FlareSizes.avatarSize)
                    Column(Modifier.weight(1f)) {
                        Text(req.applicantName, color = colors.textPrimary, fontSize = FlareSizes.fontSize2xl)
                        req.message?.takeIf { it.isNotEmpty() }?.let {
                            Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                        GroupJoinDecision.entries.forEach { decision ->
                            Button(
                                label = decision.label(labels), variant = decision.variant,
                                size = FlareControlSize.Sm, disabled = req.answering,
                                onClick = { onRespondRequest(req.requestId, decision.approved) },
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
internal fun GroupInviteLinkSheet(
    labels: FlareGroupDetailLabels,
    model: FlareGroupDetailModel?,
    invite: FlareGroupInvite?,
    loading: Boolean,
    onClose: () -> Unit,
) {
    val colors = flareColors()
    val code = invite?.code?.takeIf { it.isNotBlank() }
    val clipboard = LocalClipboardManager.current
    BottomSheet(title = labels.inviteLink, onClose = onClose) {
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState()).padding(FlareSizes.spacingXl),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingLg),
        ) {
            Text(labels.inviteLinkHint, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg)
            when {
                loading -> Box(Modifier.fillMaxWidth().padding(FlareSizes.spacingLg), contentAlignment = Alignment.Center) {
                    BusySpinner(FlareSizes.iconSizeXl, colors.primaryText, flareStrings().loading)
                }
                code == null -> Text(labels.cannotGenerate, color = colors.textTertiary)
                else -> {
                    invite?.qrPayload?.takeIf(String::isNotBlank)?.let { payload ->
                        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                            QRCard(
                                name = model?.name ?: labels.fallbackTitle, avatarUrl = model?.avatarUrl,
                                qrPayload = payload, hint = labels.inviteLinkHint,
                                avatarLocalPath = model?.avatarLocalPath,
                            )
                        }
                    }
                    SelectionContainer {
                        Text(
                            code, color = colors.textPrimary, fontWeight = FontWeight.Bold, fontSize = FlareSizes.fontSize3xl,
                            textAlign = TextAlign.Center, letterSpacing = 1.2.sp,
                            modifier = Modifier.fillMaxWidth().background(colors.bgSecondary, RoundedCornerShape(FlareSizes.radiusLg))
                                .padding(FlareSizes.spacingLg),
                        )
                    }
                    Button(label = labels.copyCode, icon = "copy", block = true, onClick = {
                        clipboard.setText(AnnotatedString(code))
                        onClose()
                    })
                }
            }
        }
    }
}

@Composable
internal fun GroupAnnouncementSheet(
    model: FlareGroupDetailModel,
    labels: FlareGroupDetailLabels,
    canEdit: Boolean,
    onClose: () -> Unit,
    onEdit: () -> Unit,
) {
    val colors = flareColors()
    BottomSheet(title = labels.announcement, onClose = onClose) {
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState()).padding(FlareSizes.spacingXl),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXl),
        ) {
            SelectionContainer {
                Text(
                    model.announcementText(labels), fontSize = FlareSizes.fontSizeLg, lineHeight = FlareSizes.fontSizeLg * 1.6f,
                    color = if (model.announcement.isNullOrBlank()) colors.textTertiary else colors.textPrimary,
                )
            }
            if (canEdit) Button(
                label = labels.editAnnouncement, icon = "edit", block = true, onClick = { onClose(); onEdit() },
            )
        }
    }
}

@Composable
internal fun GroupInviteMembersSheet(
    labels: FlareGroupDetailLabels,
    members: List<Contact>,
    contacts: List<Contact>,
    onClose: () -> Unit,
    onInvite: (List<String>) -> Unit,
) {
    val options = remember(members, contacts) {
        val ids = members.mapTo(hashSetOf()) { it.id }
        contacts.filterNot { it.id in ids }
    }
    var picked by remember { mutableStateOf(emptySet<String>()) }
    val valid = picked.intersect(options.mapTo(hashSetOf()) { it.id })
    val strings = flareStrings()
    val colors = flareColors()
    BottomSheet(title = labels.invite, onClose = onClose, fill = true) {
        Box(Modifier.fillMaxWidth().weight(1f), contentAlignment = Alignment.Center) {
            if (options.isEmpty()) Text(strings.groupDetailInviteEmpty, color = colors.textPrimary)
            else LazyColumn(Modifier.fillMaxSize()) {
                items(options, key = { it.id }) { contact ->
                    val checked = contact.id in picked
                    Row(
                        Modifier.fillMaxWidth().toggleable(checked, role = Role.Checkbox) {
                            picked = if (it) picked + contact.id else picked - contact.id
                        }.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Avatar(contact.id, contact.name, avatarUrl = contact.avatarUrl, localPath = contact.avatarLocalPath, size = FlareSizes.avatarSize)
                        Spacer(Modifier.width(FlareSizes.spacingMd))
                        Text(contact.name, color = colors.textPrimary, modifier = Modifier.weight(1f),
                            maxLines = 1, overflow = TextOverflow.Ellipsis)
                        FlareCheckboxMark(checked)
                    }
                }
            }
        }
        Box(Modifier.padding(FlareSizes.spacingLg)) {
            Button(
                label = strings.groupDetailInviteConfirm(valid.size), block = true, disabled = valid.isEmpty(),
                onClick = { onClose(); onInvite(valid.toList()) },
            )
        }
    }
}
