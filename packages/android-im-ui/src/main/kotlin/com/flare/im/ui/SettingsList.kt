package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.selection.selectable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material3.Icon
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTag
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.draw.clip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.text.style.TextAlign

/** All directory and settings surfaces share a readable body with the same 18dp inset. */
internal val pageInset = FlareSizes.spacingLg + FlareSizes.spacing3xs

@Composable
internal fun listRowRole() = if (flareCompactOverlays()) FlareTextRoles.ListRowMobile else FlareTextRoles.ListRow

@Composable
internal fun SettingsBand() {
    Spacer(Modifier.fillMaxWidth().height(FlareSizes.spacingSm).background(flareColors().bgSecondary))
}

/** Between settings sections the colored band is followed by a short gap on the list surface. */
@Composable
internal fun SettingsSectionGap() {
    SettingsBand()
    Spacer(Modifier.height(FlareSizes.spacingXs))
}

@Composable
internal fun SettingsHeading(title: String, modifier: Modifier = Modifier) {
    val role = FlareTextRoles.Section
    Text(
        title, color = flareColors().textSecondary, fontSize = role.fontSize, fontWeight = role.fontWeight,
        lineHeight = role.fontSize * 1.48f,
        modifier = modifier.fillMaxWidth().heightIn(min = 34.dp).semantics { heading() }
            .padding(start = pageInset, end = pageInset, top = FlareSizes.spacingSm, bottom = 5.dp),
    )
}

/** A full-width explanation above a list, including on its empty and loading screens. */
@Composable
fun SettingsNotice(text: String) {
    Text(
        text, color = flareColors().textPrimary, fontSize = FlareSizes.fontSizeLg, lineHeight = FlareSizes.fontSizeLg * 1.55f,
        modifier = Modifier.fillMaxWidth().background(flareColors().bgSecondary)
            .padding(horizontal = FlareSizes.spacingLg, vertical = 9.dp),
    )
}

@Composable
fun FlareGroupedCard(
    modifier: Modifier = Modifier,
    content: @Composable androidx.compose.foundation.layout.ColumnScope.() -> Unit,
) {
    Column(modifier.fillMaxWidth().background(flareColors().bgPrimary), content = content)
}

/** A full-width hairline between two parts of a page (the Vue panels' `border-bottom`, e.g. under a search's type row). */
@Composable
fun FlareHairline() {
    HorizontalDivider(thickness = 1.dp, color = flareColors().borderPrimary)
}

/** The indented hairline used within plugin cards. */
@Composable
fun FlareGroupedCardDivider() {
    HorizontalDivider(color = flareColors().borderSecondary, modifier = Modifier.padding(start = FlareSizes.spacingMd))
}

/**
 * Settings list — grouped toggle / navigation / value rows. A generic settings
 * container. Spec: Profile/SettingsList (`SettingsList`).
 */
@Composable
fun SettingsList(
    sections: List<SettingsSection>,
    onToggle: ((SettingsItem, Boolean) -> Unit)? = null,
    onSelect: ((SettingsItem) -> Unit)? = null,
    /** Set false when the host already owns vertical scrolling. */
    scrollable: Boolean = true,
) {
    if (scrollable) {
        LazyColumn(Modifier.fillMaxWidth()) {
            sections.forEachIndexed { index, section ->
                item(key = "section-$index") { SettingsSectionContent(section, onToggle, onSelect, index) }
            }
        }
    } else {
        Column(Modifier.fillMaxWidth()) {
            sections.forEachIndexed { index, section -> SettingsSectionContent(section, onToggle, onSelect, index) }
        }
    }
}

@Composable
private fun SettingsSectionContent(
    section: SettingsSection,
    onToggle: ((SettingsItem, Boolean) -> Unit)?,
    onSelect: ((SettingsItem) -> Unit)?,
    index: Int,
) {
    if (index > 0 && section.separated) SettingsSectionGap()
    section.title?.takeIf { it.isNotEmpty() }?.let { SettingsHeading(it) }
    FlareGroupedCard {
        section.items.forEach { item -> SettingsRow(item, onToggle, onSelect) }
    }
    SettingsSectionFooter(section.footer)
}

/** The note under a section's card, in the section title's quiet colour. */
@Composable
internal fun SettingsSectionFooter(text: String?) {
    if (text.isNullOrEmpty()) return
    Text(
        text,
        color = flareColors().textSecondary,
        fontSize = FlareSizes.fontSizeSm,
        lineHeight = FlareSizes.fontSizeSm * FlareSizes.lineHeightNormal,
        modifier = Modifier.padding(start = pageInset, end = pageInset, top = FlareSizes.spacingXs,
            bottom = FlareSizes.spacingMd),
    )
}

/** Values longer than this many characters go under the label (Vue `FlareSettingsRow`). */
internal const val SETTINGS_ROW_STACK_AFTER_CHARACTERS = 16

/**
 * Whether [item]'s value goes under its label: a value (or navigation detail) longer than
 * [SETTINGS_ROW_STACK_AFTER_CHARACTERS] characters, counted in code points. Toggles never stack.
 */
internal fun settingsRowStacked(item: SettingsItem): Boolean {
    val detail = item.detail ?: return false
    return item.kind != FlareSettingKind.Toggle && item.kind != FlareSettingKind.Select && detail.codePointCount(0, detail.length) > SETTINGS_ROW_STACK_AFTER_CHARACTERS
}

/** Whether [kind] draws the trailing chevron: only a row that opens a page or a picker does. */
internal fun settingsRowHasChevron(kind: FlareSettingKind): Boolean = kind == FlareSettingKind.Navigation

/** Whether [item] draws its red dot: every kind but a toggle, whose end is the switch. */
internal fun settingsRowDrawsBadge(item: SettingsItem): Boolean = item.badge && item.kind != FlareSettingKind.Toggle

/** Whether [item] draws its count badge ([SettingsItem.count] above 0): every kind but a toggle. */
internal fun settingsRowDrawsCount(item: SettingsItem): Boolean =
    item.kind != FlareSettingKind.Toggle && flareCountBadgeDrawn(item.count, item.countMore)

/** The count belongs to the row for accessibility. */
@Composable
private fun SettingsRowCount(item: SettingsItem) {
    Spacer(Modifier.width(FlareSizes.spacing2xs))
    UnreadBadge(item.count, item.countMore)
}

/** Cap directory badges at 99+, including counts whose server page is incomplete. */
@Composable
fun UnreadBadge(count: Int?, more: Boolean = false, muted: Boolean = false) {
    if (flareCountBadgeDrawn(count, more)) CountCapsule(flareCountBadgeText(count, more), muted, FlareSizes.fontSizeSm)
}

@Composable
internal fun CountCapsule(text: String, muted: Boolean = false, fontSize: TextUnit = FlareSizes.fontSizeXs) {
    val colors = flareColors()
    Box(
        Modifier.defaultMinSize(minWidth = 18.dp, minHeight = 18.dp)
            .clip(RoundedCornerShape(FlareSizes.radiusFull))
            .background(if (muted) colors.borderSecondary else colors.error)
            .padding(horizontal = FlareSizes.spacingXs),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text, maxLines = 1, fontSize = fontSize, fontWeight = FontWeight.SemiBold,
            lineHeight = fontSize * FlareSizes.lineHeightTight,
            color = if (muted) colors.textSecondary else colors.messageOutgoingForeground,
        )
    }
}

/** [item]'s tag when it draws one: every kind but a toggle, and only non-blank words. */
internal fun settingsRowTag(item: SettingsItem): String? =
    item.tag?.trim()?.takeIf { it.isNotEmpty() && item.kind != FlareSettingKind.Toggle }

/** The warning tag of [SettingsItem.tag], drawn as a plugin badge (the kit's tinted capsule). */
@Composable
private fun SettingsRowTag(text: String) {
    Spacer(Modifier.width(FlareSizes.spacing2xs))
    PluginBadgeTag(PluginBadge(text, PluginTone.Warning), Modifier.semantics { testTag = "settings.row.tag" })
}

/** The red dot of [SettingsItem.badge]. The row merges its description, so a screen reader hears it with the row. */
@Composable
private fun SettingsRowDot() {
    val description = flareStrings().settingsRowBadge
    Spacer(Modifier.width(FlareSizes.spacingSm))
    Box(
        Modifier.size(FlareSizes.spacingSm)
            .clip(CircleShape)
            .background(flareColors().error)
            .semantics { contentDescription = description },
    )
}

/**
 * One settings/profile entry row — icon, label, then the trailing affordance for its
 * [FlareSettingKind]: a switch (Toggle), detail + chevron (Navigation), a plain button (Action) or
 * read-only information (Value).
 *
 * A [FlareSettingKind.Value] row is **not a control**: it takes no click, has no button role and merges
 * its label and detail into one element, so a screen reader reads "群公告，欢迎大家" instead of offering an
 * action that does not exist. An [FlareSettingKind.Action] row runs in place, so it is a button without a
 * chevron (`danger` colours the destructive ones).
 *
 * A short value stays end-aligned on one line and truncates; a value longer than 16 characters (a group
 * announcement) goes under the label on up to three lines in the secondary text colour ([settingsRowStacked]).
 * A [SettingsItem.description] goes under the label in a smaller size (a switch's title, explanation and switch);
 * the end of the row stays centred beside both lines.
 *
 * Shared by [SettingsList] and [ProfilePanel] so the two can't drift — previously `ProfilePanel`
 * re-implemented this row and silently dropped `kind` and `detail`, rendering every entry as a bare
 * label + chevron.
 *
 * [current] marks the row whose page is showing beside the list (Vue `item.current`): the selected fill, the label in
 * the primary text colour and semibold, so not by colour alone, and read out as selected.
 */
@Composable
fun SettingsRow(
    item: SettingsItem,
    onToggle: ((SettingsItem, Boolean) -> Unit)? = null,
    onSelect: ((SettingsItem) -> Unit)? = null,
    current: Boolean = false,
    iconGap: Dp = if (item.tile == null) FlareSizes.spacing2sm else 9.dp,
) {
    val colors = flareColors()
    val stacked = settingsRowStacked(item)
    val behaviour = when (item.kind) {
        FlareSettingKind.Toggle -> Modifier.toggleable(
            value = item.value, enabled = !item.disabled && onToggle != null, role = Role.Switch,
            onValueChange = { onToggle?.invoke(item, it) },
        )
        // Information, not an action: nothing to press, and one element to read out.
        FlareSettingKind.Value -> Modifier.semantics(mergeDescendants = true) {}
        FlareSettingKind.Select -> Modifier.selectable(
            selected = item.value, enabled = !item.disabled && !item.loading && onSelect != null, role = Role.RadioButton,
            onClick = { onSelect?.invoke(item) },
        )
        FlareSettingKind.Navigation, FlareSettingKind.Action ->
            Modifier.clickable(enabled = !item.disabled && !item.loading && onSelect != null, role = Role.Button) { onSelect?.invoke(item) }
    }
    val role = listRowRole()
    if (item.centered && item.kind == FlareSettingKind.Action) {
        val tint = if (item.danger) colors.errorText else colors.primaryText
        Row(
            modifier = Modifier.fillMaxWidth().then(behaviour)
                .heightIn(min = FlareSizes.touchTargetMin)
                .padding(horizontal = pageInset, vertical = FlareSizes.spacingXs)
                .flareDimmed(if (item.disabled || item.loading) FlareOpacity.disabled else 1f),
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(item.label, Modifier.weight(1f, fill = false), fontSize = role.fontSize,
                fontWeight = FontWeight.Medium, color = tint, textAlign = TextAlign.Center)
            if (item.loading) BusySpinner(FlareSizes.iconSizeSm, tint, flareStrings().loading)
        }
        return
    }
    Row(
        Modifier.fillMaxWidth()
            .heightIn(min = FlareSizes.componentListRowMinHeight)
            .flareDimmed(if (item.disabled) FlareOpacity.disabled else 1f)
            .then(if (current) Modifier.background(colors.bgSelected).semantics { selected = true } else Modifier)
            .then(behaviour)
            .padding(horizontal = pageInset, vertical = FlareSizes.spacingMd),
        verticalAlignment = if (stacked) Alignment.Top else Alignment.CenterVertically,
    ) {
        item.icon?.let { name ->
            if (item.tile != null) FlareIconTile(name, item.tile)
            else FlareIcon(name = name, size = FlareSizes.iconSizeMd, tint = colors.textPrimary)
            Spacer(Modifier.width(iconGap))
        }
        Column(
            Modifier.weight(1f).padding(end = FlareSizes.spacingSm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
        ) {
            Text(
                item.label, color = if (item.danger) colors.errorText else if (current) colors.primaryText else colors.textPrimary,
                fontSize = role.fontSize, lineHeight = role.fontSize * role.lineHeight,
                fontWeight = when {
                    current -> FontWeight.SemiBold
                    item.kind == FlareSettingKind.Select && item.value -> FontWeight.Bold
                    else -> role.fontWeight
                },
            )
            item.description?.let {
                Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
                    lineHeight = FlareSizes.fontSizeLg * 1.48f, maxLines = 3, overflow = TextOverflow.Ellipsis)
            }
            if (stacked) Text(item.detail.orEmpty(), color = colors.textSecondary,
                fontSize = FlareSizes.fontSizeMd, maxLines = 3, overflow = TextOverflow.Ellipsis)
        }
        SettingsRowTrailing(item, stacked)
    }
}

@Composable
private fun SettingsRowTrailing(item: SettingsItem, stacked: Boolean) {
    val colors = flareColors()
    if (item.kind == FlareSettingKind.Toggle) {
        FlareSwitchTrack(item.value, size = FlareControlSize.Sm)
        return
    }
    if (item.loading) {
        SettingsRowSpinner()
        return
    }
    if (item.kind == FlareSettingKind.Select) {
        if (item.value) Icon(Icons.Filled.CheckCircle, contentDescription = null, tint = colors.primaryText)
        return
    }
    if (!stacked) item.detail?.let {
        Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    settingsRowTag(item)?.let { SettingsRowTag(it) }
    if (settingsRowDrawsCount(item)) SettingsRowCount(item)
    if (settingsRowDrawsBadge(item)) SettingsRowDot()
    if (settingsRowHasChevron(item.kind)) {
        Spacer(Modifier.width(FlareSizes.spacing2sm))
        FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.textSecondary)
    }
}

/** A running row's end: a 16 spinner in the tertiary ink, read as loading. */
@Composable
internal fun SettingsRowSpinner() {
    val label = flareStrings().loading
    BusySpinner(FlareSizes.iconSizeSm, flareColors().textTertiary, label)
}

/** The host determines which consents are persisted and performs revocation after confirmation. */
fun serviceConsentItem(
    key: String, label: String, capability: String, params: Map<String, Any?>?, revoke: String, strings: FlareStrings,
): SettingsItem {
    val icon = when (capability) {
        "locationOnce" -> "location"
        "documentCapture", "camera" -> "camera"
        "microphone" -> "mic"
        "rtcSession" -> "video"
        else -> "admin"
    }
    return SettingsItem(
        key, label, icon, tile = flareTileTone(icon), detail = revoke,
        description = FlareCapabilityRules.label(strings, capability, params),
    )
}
