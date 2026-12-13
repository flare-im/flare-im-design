package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight

private val contactDefaults = FlareStrings()

/** Defaults for hosts supplying only a subset of the labels. */
data class FlareContactDetailLabels(
    val message: String = contactDefaults.sendMessage,
    val voice: String = contactDefaults.contactDetailVoice,
    val video: String = contactDefaults.contactDetailVideo,
    val infoSection: String = contactDefaults.contactDetailInfoSection,
    val flareId: String = contactDefaults.contactDetailFlareId,
    val remark: String = contactDefaults.contactDetailRemark,
    val description: String = contactDefaults.contactDetailDescription,
    val star: String = contactDefaults.contactDetailStar,
    val notSet: String = contactDefaults.contactDetailNotSet,
    val block: String = contactDefaults.contactDetailBlock,
    val remove: String = contactDefaults.contactDetailRemove,
)

/**
 * [ContactDetail]'s labels from [strings] — the `contactDetail*` keys (plus `sendMessage`), which is what
 * [ContactDetail] uses when the host passes none. Without this the data class's own defaults won silently,
 * so a host that had translated the kit through [LocalFlareStrings] still got Chinese here.
 */
fun flareContactDetailLabels(strings: FlareStrings): FlareContactDetailLabels = FlareContactDetailLabels(
    message = strings.sendMessage,
    voice = strings.contactDetailVoice,
    video = strings.contactDetailVideo,
    infoSection = strings.contactDetailInfoSection,
    flareId = strings.contactDetailFlareId,
    remark = strings.contactDetailRemark,
    description = strings.contactDetailDescription,
    star = strings.contactDetailStar,
    notSet = strings.contactDetailNotSet,
    block = strings.contactDetailBlock,
    remove = strings.contactDetailRemove,
)

/** The contact intents the action row can offer, in their order. */
internal enum class ContactDetailAction { Message, Call, Video }

/** The action row's buttons: only the intents the host handles, so a host without calls gets no call buttons. */
internal fun contactDetailActions(handlesMessage: Boolean, handlesCall: Boolean, handlesVideo: Boolean): List<ContactDetailAction> = buildList {
    if (handlesMessage) add(ContactDetailAction.Message)
    if (handlesCall) add(ContactDetailAction.Call)
    if (handlesVideo) add(ContactDetailAction.Video)
}

/** The host's primary action is drawn: a label and a handler. */
internal fun contactDetailHasPrimaryAction(label: String?, handled: Boolean): Boolean = handled && !label.isNullOrBlank()

/** One key of the action row: the host's primary action ([intent] null) or a contact intent, and whether it is the primary key. */
internal data class ContactDetailRowKey(val intent: ContactDetailAction?, val primary: Boolean)

/**
 * The action row in order: the host's primary action first when there is one ([hasPrimary]), then the handled intents.
 * The primary key is the host's action, else Message, which follows it as a secondary key when both are there.
 */
internal fun contactDetailRow(hasPrimary: Boolean, intents: List<ContactDetailAction>): List<ContactDetailRowKey> = buildList {
    if (hasPrimary) add(ContactDetailRowKey(null, primary = true))
    for (intent in intents) add(ContactDetailRowKey(intent, primary = intent == ContactDetailAction.Message && !hasPrimary))
}

/** Whether [key] spins and takes no clicks: only the host's primary action, and only while [primaryActionBusy]. */
internal fun contactDetailKeyBusy(key: ContactDetailRowKey, primaryActionBusy: Boolean): Boolean =
    primaryActionBusy && key.intent == null

private const val EXTRA_PREFIX = "extra:"

/** The public handle, never the account id. A stranger has no friend-only rows. */
internal fun contactDetailInfoItems(
    contact: Contact,
    starred: Boolean,
    description: String?,
    labels: FlareContactDetailLabels,
    editsRemark: Boolean,
    editsDescription: Boolean,
    togglesStar: Boolean,
    extras: List<FlareDetailExtraAction> = emptyList(),
): List<SettingsItem> = buildList {
    contact.flareId?.takeIf { it.isNotBlank() }?.let { handle ->
        add(SettingsItem("flareId", labels.flareId, icon = "id", kind = FlareSettingKind.Value, detail = handle))
    }
    val remark = contact.remark.orEmpty()
    if (editsRemark || remark.isNotEmpty()) {
        val kind = if (editsRemark) FlareSettingKind.Navigation else FlareSettingKind.Value
        add(SettingsItem("remark", labels.remark, icon = "edit", kind = kind, detail = remark.ifEmpty { labels.notSet }))
    }
    if (!editsDescription && !description.isNullOrEmpty()) {
        add(SettingsItem("description", labels.description, icon = "comment", kind = FlareSettingKind.Value, detail = description))
    }
    if (togglesStar) add(SettingsItem("star", labels.star, icon = "star", kind = FlareSettingKind.Toggle, value = starred))
    for (extra in extras) {
        if (!extra.danger) add(SettingsItem(EXTRA_PREFIX + extra.id, extra.label))
    }
}

/** Keep secondary editing separate from destructive commands. Prefix host keys so they cannot invoke built-ins. */
internal fun contactDetailMoreItems(
    labels: FlareContactDetailLabels,
    editsDescription: Boolean,
    blocks: Boolean,
    removes: Boolean,
    extras: List<FlareDetailExtraAction>,
): List<FlareActionItem> = buildList {
    if (editsDescription) add(FlareActionItem("description", labels.description, group = "profile"))
    for (extra in extras) {
        if (extra.danger) add(FlareActionItem(EXTRA_PREFIX + extra.id, extra.label, group = "danger", danger = true))
    }
    if (blocks) add(FlareActionItem("block", labels.block, group = "danger", danger = true))
    if (removes) add(FlareActionItem("remove", labels.remove, group = "danger", danger = true))
}

@Composable
private fun ContactDetailHeader(
    contact: Contact, contextLines: List<String>, starLabel: String?, moreLabel: String,
    more: List<FlareActionItem>, onSelect: (String) -> Unit,
) {
    val colors = flareColors()
    Row(
        Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingLg),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2md),
    ) {
        Avatar(contact.id, contact.name, size = FlareSizes.componentMeIdentityAvatarSize, presence = contact.presence, avatarUrl = contact.avatarUrl)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                Text(
                    contact.name, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl,
                    fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f, fill = false),
                )
                if (starLabel != null) Icon(
                    flareIconVector("star"), contentDescription = starLabel,
                    tint = colors.primaryText, modifier = Modifier.size(FlareSizes.iconSizeSm),
                )
            }
            if (!contact.signature.isNullOrEmpty()) {
                Text(contact.signature, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
            }
            for (line in contextLines) if (line.isNotBlank()) {
                Text(line, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
            }
        }
        if (more.isNotEmpty()) Box {
            var expanded by remember(contact.id) { mutableStateOf(false) }
            IconButton("more", moreLabel, customSize = FlareSizes.touchTarget, onClick = { expanded = true })
            ActionMenu(expanded, more, onDismiss = { expanded = false }, onSelect = onSelect, label = moreLabel)
        }
    }
}

/**
 * Contact profile. Only handled intents are shown. The message button is primary unless the host supplies
 * [primaryActionLabel] and [onPrimaryAction] together (for example, adding a contact).
 *
 * The profile rows include remark, star and the host's ordinary [extraActions]. The header's [moreLabel]
 * menu groups the description editor, destructive host actions, block and remove. The host owns confirmations.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ContactDetail(
    contact: Contact,
    modifier: Modifier = Modifier,
    /** Whether the viewer has starred (favorited) this contact. */
    starred: Boolean = false,
    /** Free-text description the viewer set for this contact. */
    description: String? = null,
    labels: FlareContactDetailLabels = flareContactDetailLabels(flareStrings()),
    onMessage: (() -> Unit)? = null,
    onCall: (() -> Unit)? = null,
    onVideo: (() -> Unit)? = null,
    /** Edit the remark (备注). */
    onEditRemark: (() -> Unit)? = null,
    /** Edit the description (描述). */
    onEditDescription: (() -> Unit)? = null,
    onToggleStar: ((Boolean) -> Unit)? = null,
    onBlock: (() -> Unit)? = null,
    onRemove: (() -> Unit)? = null,
    /** Normal actions appear as profile links. Destructive ones go in the menu. */
    extraActions: List<FlareDetailExtraAction> = emptyList(),
    onExtraAction: ((String) -> Unit)? = null,
    /** The page's primary action for someone who is not a contact yet ("Add to contacts"), first in the action row. */
    primaryActionLabel: String? = null,
    onPrimaryAction: (() -> Unit)? = null,
    /** The host is carrying out the primary action: that key spins and takes no clicks; the others stay usable. */
    primaryActionBusy: Boolean = false,
    moreLabel: String = flareStrings().more,
    /** Localized context such as a relationship or referral, kept separate from the contact's own signature. */
    contextLines: List<String> = emptyList(),
) {
    val colors = flareColors()
    val extras = if (onExtraAction != null) extraActions else emptyList()
    val more = contactDetailMoreItems(labels, onEditDescription != null, onBlock != null, onRemove != null, extras)
    fun select(id: String) {
        when (id) {
            "remark" -> onEditRemark?.invoke()
            "description" -> onEditDescription?.invoke()
            "block" -> onBlock?.invoke()
            "remove" -> onRemove?.invoke()
            else -> if (id.startsWith(EXTRA_PREFIX)) onExtraAction?.invoke(id.removePrefix(EXTRA_PREFIX))
        }
    }
    Column(modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        ContactDetailHeader(contact, contextLines, labels.star.takeIf { starred }, moreLabel, more, ::select)
        val row = contactDetailRow(
            hasPrimary = contactDetailHasPrimaryAction(primaryActionLabel, onPrimaryAction != null),
            intents = contactDetailActions(onMessage != null, onCall != null, onVideo != null),
        )
        if (row.isNotEmpty()) FlowRow(
            Modifier.fillMaxWidth().background(colors.bgPrimary)
                .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm),
        ) {
            row.forEach { key ->
                when (key.intent) {
                    null -> action(primaryActionLabel.orEmpty(), "person-add", onPrimaryAction, primary = true, busy = contactDetailKeyBusy(key, primaryActionBusy))
                    ContactDetailAction.Message -> action(labels.message, null, onMessage, primary = key.primary)
                    ContactDetailAction.Call -> action(labels.voice, "phone", onCall)
                    ContactDetailAction.Video -> action(labels.video, "video", onVideo)
                }
            }
        }
        val infoItems = contactDetailInfoItems(
            contact, starred, description, labels,
            editsRemark = onEditRemark != null,
            editsDescription = onEditDescription != null,
            togglesStar = onToggleStar != null,
            extras = extras,
        )
        if (infoItems.isNotEmpty()) {
            Spacer(Modifier.height(FlareSizes.spacingSm))
            SettingsList(
                scrollable = false,
                sections = listOf(SettingsSection(title = labels.infoSection, items = infoItems)),
                onSelect = { item -> select(item.key) },
                onToggle = { item, v -> if (item.key == "star") onToggleStar?.invoke(v) },
            )
        }
    }
}

@Composable
private fun action(
    label: String,
    icon: String?,
    onClick: (() -> Unit)?,
    primary: Boolean = false,
    busy: Boolean = false,
) {
    // The primary key spans the row and Message draws no glyph, as on Vue's phone layout.
    Button(
        label = label,
        icon = icon,
        variant = if (primary) FlareButtonVariant.Primary else FlareButtonVariant.Secondary,
        size = FlareControlSize.Lg,
        block = primary,
        loading = busy,
        maintainTouchTarget = true,
        onClick = onClick,
    )
}
