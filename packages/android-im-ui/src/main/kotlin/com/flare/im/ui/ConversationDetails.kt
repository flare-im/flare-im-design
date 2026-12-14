package com.flare.im.ui

import androidx.compose.foundation.background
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
import androidx.compose.ui.unit.dp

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

    Column(Modifier.fillMaxWidth().background(colors.bgPrimary).verticalScroll(rememberScrollState())) {
        SettingsHeading(conversation.title)
        if (!connectionText.isNullOrEmpty()) {
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(horizontal = pageInset, vertical = FlareSizes.spacingSm)) {
                Box(Modifier.size(8.dp).clip(CircleShape).background(toneColor(colors, connectionTone, tone)))
                Spacer(Modifier.width(FlareSizes.spacingSm))
                Text(connectionText, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
            }
        }
        if (messageCount != null) ChatDetailRow(
            SettingsItem("messages", labels.messages, kind = FlareSettingKind.Value, detail = "$messageCount"),
        )
        if (onMute != null) ChatDetailRow(
            item = SettingsItem("mute", labels.mute, icon = "mute", kind = FlareSettingKind.Toggle, value = muted),
            onToggle = { _, value -> muted = value; onMute(value) },
        )
        if (onPin != null) ChatDetailRow(
            item = SettingsItem("pin", labels.pin, icon = "pin", kind = FlareSettingKind.Toggle, value = pinned),
            onToggle = { _, value -> pinned = value; onPin(value) },
        )

        onMarkRead?.let { ConversationActionRow(labels.markRead, "read", it) }
        onMarkUnread?.let { ConversationActionRow(labels.markUnread, "mark-unread", it) }
        onSync?.let { ConversationActionRow(labels.sync, "refresh", it) }
        onArchive?.let {
            if (conversation.archived) ConversationActionRow(labels.unarchive, "unarchive", it)
            else ConversationActionRow(labels.archive, "archive", it)
        }
        onClearHistory?.let { ConversationActionRow(labels.clearHistory, "clear-history", it) }
        onDelete?.let { ConversationActionRow(labels.delete, "delete", it, danger = true) }
    }
}

/** Keep the label at 48 on a phone and 52 in a wide detail pane with the kit's 20 dp glyph. */
internal fun chatDetailIconGap(phone: Boolean) = if (phone) FlareSizes.spacing2sm else FlareSizes.spacing2md

@Composable
internal fun ChatDetailRow(
    item: SettingsItem,
    onToggle: ((SettingsItem, Boolean) -> Unit)? = null,
    onSelect: ((SettingsItem) -> Unit)? = null,
) {
    SettingsRow(item, onToggle, onSelect, iconGap = chatDetailIconGap(flareCompactOverlays()))
}

@Composable
private fun ConversationActionRow(label: String, icon: String, onClick: () -> Unit, danger: Boolean = false) {
    ChatDetailRow(
        SettingsItem(icon, label, icon, FlareSettingKind.Action, danger = danger),
        onSelect = { onClick() },
    )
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
