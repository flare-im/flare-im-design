package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight

/**
 * The identity row opens the editor. The QR control is its sibling and has its own TalkBack label.
 * [page] supplies frequent services, personal records and the final settings row. [onEntry] receives
 * their original item keys, and [FlareMePage.ALL_SERVICES] for the directory link.
 *
 * Hosts with their own menu may provide [sections] or flat [entries]. [sidebar] keeps identity fixed
 * above the scrollable menu. In page mode scrolling belongs to the host.
 */
@Composable
fun ProfilePanel(
    user: UserProfile,
    entries: List<SettingsItem>? = null,
    sections: List<SettingsSection>? = null,
    signaturePlaceholder: String? = null,
    identityActionLabel: String? = null,
    onEdit: (() -> Unit)? = null,
    onQr: (() -> Unit)? = null,
    onEntry: ((SettingsItem) -> Unit)? = null,
    onToggle: ((SettingsItem, Boolean) -> Unit)? = null,
    sidebar: Boolean = false,
    current: String? = null,
    page: FlareMePage? = null,
) {
    val groups = if (page == null) profilePanelGroups(sections, entries, flareStrings()) else buildList {
        if (page.records.isNotEmpty()) add(SettingsSection(items = page.records))
        page.settings?.let { add(SettingsSection(items = listOf(it))) }
    }
    Column(if (sidebar) Modifier.fillMaxSize() else Modifier.fillMaxWidth()) {
        ProfileIdentity(
            user, onEdit, onQr, identityActionLabel, sidebar,
            isMePage = page != null, signaturePlaceholder = signaturePlaceholder,
        )
        Column(if (sidebar) Modifier.weight(1f).verticalScroll(rememberScrollState()) else Modifier) {
            page?.services?.let { MeServicesPanel(it, current, onEntry) }
            groups.forEach { group ->
                if (group.items.isNotEmpty()) ProfileGroup(group, sidebar, current, onEntry, onToggle)
            }
        }
    }
}

/** A wide shell already shows the avatar on the rail and inside the profile editor. */
internal fun meIdentityShowsAvatar(mode: FlareApplicationResponsiveMode?): Boolean =
    mode == null || mode == FlareApplicationResponsiveMode.Mobile

@Composable
private fun ProfileIdentity(
    user: UserProfile,
    onEdit: (() -> Unit)?,
    onQr: (() -> Unit)?,
    identityActionLabel: String?,
    sidebar: Boolean,
    isMePage: Boolean,
    signaturePlaceholder: String?,
) {
    val colors = flareColors()
    val app = LocalFlareAppStrings.current
    val editLabel = identityActionLabel?.takeIf { it.isNotBlank() } ?: flareStrings().profilePanelEditProfile(user.name)
    val edit = if (onEdit == null) Modifier else Modifier
        .navigationFocusRing()
        .clickable(role = Role.Button, onClick = onEdit)
        .semantics { contentDescription = editLabel }
    Row(Modifier.fillMaxWidth().background(colors.bgPrimary), verticalAlignment = Alignment.CenterVertically) {
        Row(
            Modifier.weight(1f).then(edit).padding(FlareSizes.spacingMd).heightIn(min = FlareSizes.touchTarget),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            if (!isMePage || meIdentityShowsAvatar(LocalFlareShellResponsiveMode.current)) {
                Box(Modifier.clearAndSetSemantics {}) {
                    Avatar(
                        userId = user.id, displayName = user.name, avatarUrl = user.avatarUrl,
                        size = FlareSizes.componentMeIdentityAvatarSize,
                    )
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
                Text(
                    user.name, color = colors.textPrimary, fontWeight = FontWeight.SemiBold,
                    fontSize = if (sidebar) FlareSizes.fontSizeLg else FlareSizes.fontSize3xl,
                    modifier = if (onEdit != null) Modifier.clearAndSetSemantics {} else Modifier,
                )
                app.profileAccountLabel(user)?.let {
                    Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
                }
                if (!isMePage) ProfileSignature(user.signature, signaturePlaceholder)
            }
            if (onEdit != null) FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.textTertiary)
        }
        if (onQr != null) {
            FlareIconControl(
                label = app.meMyQrCode, onClick = onQr, minSize = FlareSizes.touchTarget,
                modifier = Modifier.padding(end = FlareSizes.spacingSm).navigationFocusRing(),
            ) { FlareIcon("qr", size = FlareSizes.iconSizeLg) }
        }
    }
}

/** Missing public handles leave the line empty. The internal [UserProfile.id] is never a label. */
internal fun FlareAppStrings.profileAccountLabel(user: UserProfile): String? =
    user.flareId?.trim()?.takeIf { it.isNotEmpty() }?.let { addFriendAccountLabel(it) }

@Composable
private fun ProfileSignature(signature: String?, placeholder: String?) {
    val bio = signature?.takeIf { it.isNotBlank() }
    val line = bio ?: placeholder
    if (!line.isNullOrBlank()) {
        val colors = flareColors()
        Text(line, color = if (bio == null) colors.textTertiary else colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
    }
}

@Composable
private fun ProfileGroup(
    group: SettingsSection,
    sidebar: Boolean,
    current: String?,
    onEntry: ((SettingsItem) -> Unit)?,
    onToggle: ((SettingsItem, Boolean) -> Unit)?,
) {
    val colors = flareColors()
    if (!group.title.isNullOrEmpty()) {
        Text(
            group.title, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(
                start = FlareSizes.spacingLg, end = FlareSizes.spacingLg,
                top = FlareSizes.spacingMd, bottom = FlareSizes.spacingSm,
            ),
        )
    }
    Spacer(Modifier.size(FlareSizes.spacingSm))
    if (sidebar) {
        Column(
            Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingSm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
        ) {
            group.items.forEach { item ->
                val marked = item.key == current
                Box(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(FlareSizes.radiusMd)).drawBehind {
                        if (marked) drawRect(colors.borderSelected, size = Size(FlareSizes.spacing3xs.toPx(), size.height))
                    },
                ) { SettingsRow(item, onToggle, onEntry, current = marked) }
            }
        }
    } else {
        FlareGroupedCard {
            group.items.forEachIndexed { index, item ->
                if (index > 0) FlareGroupedCardDivider()
                SettingsRow(item, onToggle, onEntry, current = item.key == current)
            }
        }
    }
}

/**
 * The profile panel's default entries — favorites, moments and settings — labelled from [strings] (`favorites`,
 * `moments`, `settings`), so a host changes their copy through [LocalFlareStrings]. Mirrors iOS
 * `ProfilePanelView.entries(for:)` and Flutter `FlareProfilePanel.entriesFor`.
 */
fun profileEntries(strings: FlareStrings): List<SettingsItem> = listOf(
    SettingsItem("favorites", strings.favorites, "star"),
    SettingsItem("moments", strings.moments, "moments"),
    SettingsItem("settings", strings.settings, "settings"),
)

/**
 * The groups the panel renders: the host's [sections]; else one group of the host's [entries] (an empty list included,
 * which shows no rows); else one group of [profileEntries] from [strings].
 */
internal fun profilePanelGroups(sections: List<SettingsSection>?, entries: List<SettingsItem>?, strings: FlareStrings): List<SettingsSection> =
    sections ?: listOf(SettingsSection(items = entries ?: profileEntries(strings)))
