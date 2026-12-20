package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

private val contactDefaults = FlareStrings()

/** Defaults for hosts supplying only a subset of the labels. */
data class FlareContactDetailLabels(
    val message: String = contactDefaults.sendMessage,
    val voice: String = contactDefaults.contactDetailVoice,
    val video: String = contactDefaults.contactDetailVideo,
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

/** Only the public handle is displayed, never the internal account id. */
internal fun contactAccountLine(contact: Contact, account: String): String? =
    contact.flareId?.trim()?.takeIf { it.isNotEmpty() }?.let { "$account　$it" }

/** Only a host offering the friend page may expose the viewer's private remark. */
internal fun contactRemarkAndTagsItem(label: String, handled: Boolean): SettingsItem? =
    if (!handled) null else SettingsItem(
        "remarkAndTags", label, icon = "edit",
    )

internal fun contactDetailMoreItems(
    labels: FlareContactDetailLabels, blocks: Boolean, removes: Boolean, extras: List<FlareDetailExtraAction>,
): List<FlareActionItem> = buildList {
    for (extra in extras) {
        add(FlareActionItem(EXTRA_PREFIX + extra.id, extra.label, icon = extra.icon, danger = extra.danger))
    }
    if (blocks) add(FlareActionItem("block", labels.block, icon = "block", group = "manage"))
    if (removes) add(FlareActionItem("remove", labels.remove, icon = "delete", group = "manage", danger = true))
}

@Composable
private fun ContactDetailHeader(contact: Contact, contextLines: List<String>) {
    val colors = flareColors()
    val role = FlareTextRoles.StateTitle
    Column(
        Modifier.fillMaxWidth().padding(
            start = pageInset, end = pageInset, top = FlareSizes.spacingXl, bottom = FlareSizes.spacingLg + FlareSizes.spacing2sm,
        ),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Avatar(contact.id, contact.name, size = 86.dp, avatarUrl = contact.avatarUrl, localPath = contact.avatarLocalPath, presence = contact.presence)
        Text(
            contact.name, color = colors.textPrimary, fontSize = role.fontSize, fontWeight = FontWeight.Bold,
            textAlign = TextAlign.Center, lineHeight = role.fontSize * role.lineHeight,
            modifier = Modifier.padding(top = FlareSizes.spacing2xs),
        )
        val account = contactAccountLine(contact, LocalFlareAppStrings.current.authAccountLabel)
        val lines = (listOfNotNull(account, contact.signature) + contextLines).filter { it.isNotBlank() }
        if (lines.isNotEmpty()) Column(
            Modifier.padding(top = FlareSizes.spacingSm),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            for (line in lines) Text(
                line, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
                textAlign = TextAlign.Center, lineHeight = FlareSizes.fontSizeLg * 1.65f,
            )
        }
    }
}

@Composable
private fun ContactMenu(label: String, items: List<FlareActionItem>, select: (String) -> Unit) {
    if (items.isEmpty()) return
    Box {
        var expanded by remember { mutableStateOf(false) }
        IconButton("more", label, tint = flareColors().textPrimary, onClick = { expanded = true })
        ActionMenu(expanded, items, onDismiss = { expanded = false }, onSelect = { expanded = false; select(it) }, label = label)
    }
}

/** A page when [onBack] is supplied, or a profile inside the host's existing page. */
@Composable
fun ContactDetail(
    contact: Contact,
    modifier: Modifier = Modifier,
    labels: FlareContactDetailLabels = flareContactDetailLabels(flareStrings()),
    onMessage: (() -> Unit)? = null,
    onBack: (() -> Unit)? = null,
    notice: (@Composable () -> Unit)? = null,
    onCall: (() -> Unit)? = null,
    onVideo: (() -> Unit)? = null,
    /** Opens the host's 备注与标签 page. Omit it for non-friends. */
    onRemarkAndTags: (() -> Unit)? = null,
    onBlock: (() -> Unit)? = null,
    onRemove: (() -> Unit)? = null,
    /** The relation bar scrolls below the profile controls. */
    after: (@Composable () -> Unit)? = null,
    /** Extra menu items appear before block and remove, separate from inline profile links. */
    menuActions: List<FlareDetailExtraAction> = emptyList(),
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
    val app = LocalFlareAppStrings.current
    val extras = if (onExtraAction != null) extraActions else emptyList()
    val more = contactDetailMoreItems(labels, onBlock != null, onRemove != null, menuActions.takeIf { onExtraAction != null }.orEmpty())
    val notes = contactRemarkAndTagsItem(app.contactDetailRemarkAndTags, onRemarkAndTags != null)
    fun select(id: String) {
        when (id) {
            "block" -> onBlock?.invoke()
            "remove" -> onRemove?.invoke()
            else -> if (id.startsWith(EXTRA_PREFIX)) onExtraAction?.invoke(id.removePrefix(EXTRA_PREFIX))
        }
    }
    val content: @Composable () -> Unit = {
        Column(modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = FlareSizes.spacingLg)) {
            notice?.invoke()
            Box(Modifier.fillMaxWidth()) {
                ContactDetailHeader(contact, contextLines)
                if (onBack == null) Box(Modifier.align(Alignment.TopEnd)) { ContactMenu(moreLabel, more, ::select) }
            }
            if (notes != null) SettingsRow(notes, onSelect = { onRemarkAndTags?.invoke() })
            for (extra in extras) SettingsRow(
                SettingsItem(EXTRA_PREFIX + extra.id, extra.label, icon = extra.icon), onSelect = { select(it.key) },
            )
            val row = contactDetailRow(
                hasPrimary = contactDetailHasPrimaryAction(primaryActionLabel, onPrimaryAction != null),
                intents = contactDetailActions(onMessage != null, onCall != null, onVideo != null),
            )
            if (row.isNotEmpty()) Column(
                Modifier.fillMaxWidth().padding(horizontal = pageInset).padding(top = FlareSizes.spacingLg),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingLg),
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
            if (after != null) Box(Modifier.padding(top = FlareSizes.spacingSm)) { after() }
        }
    }
    if (onBack == null) content() else FlareScreen(
        title = app.contactDetailFriendTitle, onBack = onBack, scroll = false,
        actions = { ContactMenu(moreLabel, more, ::select) }, content = content,
    )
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
        block = true,
        loading = busy,
        maintainTouchTarget = true,
        onClick = onClick,
    )
}
