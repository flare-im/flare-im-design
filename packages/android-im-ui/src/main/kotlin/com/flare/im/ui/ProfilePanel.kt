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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.height
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow

/**
 * The identity row opens the editor. The QR control is its sibling and has its own TalkBack label.
 * [page] supplies frequent services, personal records and the final settings row. [onEntry] receives
 * their original item keys, [FlareMePage.ALL_SERVICES] for the directory and [FlareMePage.MANAGE_SERVICES] for management.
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
    /** Replaces only the identity area while loading or retrying a failed profile. */
    identity: (@Composable () -> Unit)? = null,
    modifier: Modifier = Modifier,
    sidebarScrollState: ScrollState? = null,
) {
    val groups = if (page == null) profilePanelGroups(sections, entries, flareStrings()) else buildList {
        if (page.records.isNotEmpty()) add(SettingsSection(items = page.records))
        page.settings?.let { add(SettingsSection(items = listOf(it))) }
    }
    Column(if (sidebar) modifier.fillMaxSize() else modifier.fillMaxWidth()) {
        if (identity != null) identity() else ProfileIdentity(
            user, onEdit, onQr, identityActionLabel, sidebar,
            signaturePlaceholder,
        )
        Column(if (sidebar) Modifier.weight(1f).verticalScroll(sidebarScrollState ?: rememberScrollState()) else Modifier) {
            page?.services?.let {
                ProfileBand()
                MeServicesPanel(it, current, onEntry)
            }
            groups.forEach { group ->
                if (group.items.isNotEmpty()) ProfileGroup(group, current, onEntry, onToggle)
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
    signaturePlaceholder: String?,
) {
    val colors = flareColors()
    val wide = sidebar || !meIdentityShowsAvatar(LocalFlareShellResponsiveMode.current)
    val editLabel = identityActionLabel?.takeIf { it.isNotBlank() } ?: flareStrings().profilePanelEditProfile(user.name)
    val edit = if (onEdit == null) Modifier else Modifier
        .navigationFocusRing()
        .clickable(role = Role.Button, onClick = onEdit)
        .semantics { contentDescription = editLabel }
    Row(Modifier.fillMaxWidth().background(colors.bgPrimary), verticalAlignment = Alignment.CenterVertically) {
        Row(
            Modifier.weight(1f).then(edit)
                .padding(
                    start = pageInset, end = FlareSizes.spacingSm,
                    top = if (wide) FlareSizes.spacingSm else FlareSizes.spacingLg,
                    bottom = if (wide) FlareSizes.spacingMd else FlareSizes.spacingXl,
                )
                .heightIn(min = FlareSizes.touchTargetMin),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2md),
        ) {
            if (!wide) {
                Box(Modifier.clearAndSetSemantics {}) {
                    Avatar(
                        userId = user.id, displayName = user.name, avatarUrl = user.avatarUrl,
                        localPath = user.avatarLocalPath,
                        size = FlareSizes.componentMeIdentityAvatarSize,
                    )
                }
            }
            Column(Modifier.weight(1f)) {
                Text(
                    user.name, color = colors.textPrimary, fontWeight = FontWeight.Bold,
                    fontSize = if (wide) FlareTextRoles.SubPageTitleMobile.fontSize else FlareSizes.fontSize5xl,
                    lineHeight = (if (wide) FlareTextRoles.SubPageTitleMobile.fontSize else FlareSizes.fontSize5xl) * FlareSizes.lineHeightSnug,
                    maxLines = 2, overflow = TextOverflow.Ellipsis,
                    modifier = if (onEdit != null) Modifier.clearAndSetSemantics {} else Modifier,
                )
                flareStrings().profileAccountLabel(user.flareId)?.let {
                    val size = if (wide) FlareSizes.fontSizeMd else FlareSizes.fontSizeLg
                    Text(it, color = colors.textSecondary, fontSize = size, lineHeight = size * FlareSizes.lineHeightNormal,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = FlareSizes.spacing3xs))
                }
                profileSignatureLine(wide, user.signature, signaturePlaceholder)?.let { line ->
                    Text(
                        line, color = if (user.signature.isNullOrBlank()) colors.textTertiary else colors.textSecondary,
                        fontSize = FlareSizes.fontSizeMd, lineHeight = FlareSizes.fontSizeMd * FlareSizes.lineHeightNormal,
                        maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.padding(top = FlareSizes.spacing2xs),
                    )
                }
            }
        }
        if (onQr != null) {
            val phone = !wide && flareCompactOverlays()
            // A standalone wide panel keeps its avatar row and its original 44 dp key.
            val hit = if (!wide && !phone) DpSize(FlareSizes.touchTargetMin, FlareSizes.touchTargetMin)
                else pageIconSize(phone)
            FlareIconControl(
                label = flareStrings().myQrCode, onClick = onQr, minSize = hit.height,
                shape = RoundedCornerShape(FlareSizes.radiusMd),
                modifier = Modifier.width(hit.width).navigationFocusRing(),
            ) { FlareIcon("qr", size = controlIconSize(phone), tint = colors.textPrimary) }
        }
        Spacer(Modifier.width(FlareSizes.spacingXs))
    }
}

/** Missing public handles leave the line empty. The internal [UserProfile.id] is never a label. */
fun FlareStrings.profileAccountLabel(flareId: String?): String? =
    flareId?.trim()?.takeIf { it.isNotEmpty() }?.let { "$contactDetailFlareId · $it" }

/** A read-only overview in the wide detail column. Both editing routes use the host's draft editor. */
@Composable
fun ProfileOverview(user: UserProfile, onEdit: () -> Unit) {
    val app = LocalFlareAppStrings.current
    val colors = flareColors()
    Row(
        Modifier.fillMaxWidth().padding(vertical = FlareSizes.spacing2xl, horizontal = pageInset),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXl),
    ) {
        Avatar(user.id, user.name, size = 112.dp, avatarUrl = user.avatarUrl, localPath = user.avatarLocalPath)
        Column(Modifier.weight(1f)) {
            Text(user.name, fontSize = FlareSizes.fontSize5xl, color = colors.textPrimary, fontWeight = FontWeight.Bold,
                maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = FlareSizes.fontSize5xl * FlareSizes.lineHeightSnug)
            flareStrings().profileAccountLabel(user.flareId)?.let {
                Text(it, fontSize = FlareSizes.fontSizeLg, color = colors.textSecondary,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, lineHeight = FlareSizes.fontSizeLg * FlareSizes.lineHeightNormal)
            }
            Spacer(Modifier.height(FlareSizes.spacingMd))
            Button(label = app.meEditProfile, icon = "pencil-line", onClick = onEdit)
        }
    }
    Box(Modifier.padding(horizontal = pageInset)) { FlareHairline() }
    Spacer(Modifier.height(FlareSizes.spacingXl))
    SettingsHeading(app.mePersonalInfo)
    SettingsRow(
        SettingsItem("signature", app.profileBio, icon = "quote", detail = user.signature?.trim()?.takeIf { it.isNotEmpty() }),
        onSelect = { onEdit() },
    )
}

/** Phone profiles have a signature even when the page model supplies their menu. Sidebars omit it. */
internal fun profileSignatureLine(sidebar: Boolean, signature: String?, placeholder: String?): String? =
    if (sidebar) null else signature?.takeIf { it.isNotBlank() } ?: placeholder?.takeIf { it.isNotBlank() }

@Composable
private fun ProfileBand() {
    SettingsBand()
    Spacer(Modifier.height(FlareSizes.spacingXs))
}

@Composable
private fun ProfileGroup(
    group: SettingsSection,
    current: String?,
    onEntry: ((SettingsItem) -> Unit)?,
    onToggle: ((SettingsItem, Boolean) -> Unit)?,
) {
    if (group.separated) ProfileBand()
    group.title?.let { SettingsHeading(it) }
    FlareGroupedCard {
        group.items.forEach { item -> SettingsRow(item, onToggle, onEntry, current = item.key == current) }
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
