package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Connection-status tone — spec union `'ok' | 'warn' | 'error'`. */
enum class FlareConnectionTone { Ok, Warn, Error }

/**
 * The conversation info/settings panel — counts, connection state, and
 * per-conversation actions. Spec: Conversation/ConversationDetails
 * (`ConversationDetails`).
 */
@Composable
fun ConversationDetails(
    conversation: FlareConversationSummary,
    /** Row labels — overridable so hosts can localize them. */
    labels: FlareConversationDetailsLabels = conversationDetailLabels(flareStrings()),
    connectionText: String? = null,
    connectionTone: FlareConnectionTone = FlareConnectionTone.Ok,
    tone: FlareStatusTone? = null,
    messageCount: Int? = null,
    onMute: ((Boolean) -> Unit)? = null,
    onPin: ((Boolean) -> Unit)? = null,
    onArchive: (() -> Unit)? = null,
    onClearHistory: (() -> Unit)? = null,
    onDelete: (() -> Unit)? = null,
    onMarkRead: (() -> Unit)? = null,
    onMarkUnread: (() -> Unit)? = null,
    onSync: (() -> Unit)? = null,
) {
    val colors = flareColors()
    var muted by remember(conversation.id, conversation.muted) { mutableStateOf(conversation.muted) }
    var pinned by remember(conversation.id, conversation.pinned) { mutableStateOf(conversation.pinned) }

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = FlareSizes.spacingLg)) {
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
            Avatar(userId = conversation.id, displayName = conversation.title, size = 64.dp)
            Spacer(Modifier.size(FlareSizes.spacingSm))
            Text(conversation.title, color = colors.textPrimary, fontSize = FlareSizes.fontSize4xl.value.sp, fontWeight = FontWeight.SemiBold)
            if (conversation.kind == FlareConversationKind.Group && conversation.memberCount != null) {
                Text(flareStrings().memberCount(conversation.memberCount), color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm.value.sp)
            }
            if (!connectionText.isNullOrEmpty()) {
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(top = FlareSizes.spacingSm)) {
                    Box(Modifier.size(8.dp).clip(CircleShape).background(toneColor(colors, connectionTone, tone)))
                    Spacer(Modifier.width(FlareSizes.spacingSm))
                    Text(connectionText, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd.value.sp)
                }
            }
        }
        Spacer(Modifier.size(FlareSizes.spacingLg))

        if (messageCount != null) infoRow(labels.messages, "$messageCount", colors)

        gap(colors)
        if (onMute != null) SettingsRow(
            item = SettingsItem("mute", labels.mute, icon = "mute", kind = FlareSettingKind.Toggle, value = muted),
            onToggle = { _, value -> muted = value; onMute(value) },
        )
        if (onPin != null) SettingsRow(
            item = SettingsItem("pin", labels.pin, icon = "pin", kind = FlareSettingKind.Toggle, value = pinned),
            onToggle = { _, value -> pinned = value; onPin(value) },
        )

        gap(colors)
        // The same glyphs as ConversationActionSheet: read / mark-unread, archive / unarchive, and
        // clear-history, which is not delete.
        onMarkRead?.let { actionRow(labels.markRead, flareIconVector("read"), colors, it) }
        onMarkUnread?.let { actionRow(labels.markUnread, flareIconVector("mark-unread"), colors, it) }
        onSync?.let { actionRow(labels.sync, Icons.Rounded.Sync, colors, it) }

        gap(colors)
        onArchive?.let {
            actionRow(
                if (conversation.archived) labels.unarchive else labels.archive,
                flareIconVector(if (conversation.archived) "unarchive" else "archive"),
                colors, it,
            )
        }
        onClearHistory?.let { actionRow(labels.clearHistory, flareIconVector("clear-history"), colors, it) }
        onDelete?.let { actionRow(labels.delete, flareIconVector("delete"), colors, it, danger = true) }
    }
}

private fun toneColor(colors: FlareColors, connectionTone: FlareConnectionTone, tone: FlareStatusTone?): Color = when (tone) {
    FlareStatusTone.Info -> colors.info
    FlareStatusTone.Success -> colors.success
    FlareStatusTone.Warning -> colors.warning
    FlareStatusTone.Danger -> colors.error
    FlareStatusTone.Neutral -> colors.textSecondary
    null -> when (connectionTone) {
        FlareConnectionTone.Ok -> colors.success
        FlareConnectionTone.Warn -> colors.warning
        FlareConnectionTone.Error -> colors.error
    }
}

@Composable
private fun infoRow(label: String, value: String, colors: FlareColors) {
    Row(Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
        horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg.value.sp)
        Text(value, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg.value.sp)
    }
}

@Composable
private fun actionRow(label: String, icon: ImageVector, colors: FlareColors, onClick: () -> Unit, danger: Boolean = false) {
    val c = if (danger) colors.error else colors.textPrimary
    Row(Modifier.fillMaxWidth().clickable { onClick() }.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingMd),
        verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, tint = if (danger) colors.errorText else colors.textSecondary)
        Spacer(Modifier.width(FlareSizes.spacingMd))
        Text(label, color = c, fontSize = FlareSizes.fontSizeLg.value.sp)
    }
}

@Composable
private fun gap(colors: FlareColors) {
    HorizontalDivider(Modifier.padding(vertical = FlareSizes.spacingSm), color = colors.borderSecondary)
}

private val conversationDefaults = FlareStrings()

/** Localizable row labels for [ConversationDetails]. Hosts may override individual entries. */
data class FlareConversationDetailsLabels(
    val messages: String = conversationDefaults.conversationDetailsMessages,
    val mute: String = conversationDefaults.conversationDetailsMute,
    val pin: String = conversationDefaults.conversationDetailsPin,
    val markRead: String = conversationDefaults.conversationDetailsMarkRead,
    val markUnread: String = conversationDefaults.conversationDetailsMarkUnread,
    val sync: String = conversationDefaults.conversationDetailsSync,
    val archive: String = conversationDefaults.conversationDetailsArchive,
    val unarchive: String = conversationDefaults.conversationDetailsUnarchive,
    val clearHistory: String = conversationDefaults.conversationDetailsClearHistory,
    val delete: String = conversationDefaults.conversationDetailsDelete,
)

internal fun conversationDetailLabels(strings: FlareStrings) = FlareConversationDetailsLabels(
    messages = strings.conversationDetailsMessages,
    mute = strings.conversationDetailsMute,
    pin = strings.conversationDetailsPin,
    markRead = strings.conversationDetailsMarkRead,
    markUnread = strings.conversationDetailsMarkUnread,
    sync = strings.conversationDetailsSync,
    archive = strings.conversationDetailsArchive,
    unarchive = strings.conversationDetailsUnarchive,
    clearHistory = strings.conversationDetailsClearHistory,
    delete = strings.conversationDetailsDelete,
)
