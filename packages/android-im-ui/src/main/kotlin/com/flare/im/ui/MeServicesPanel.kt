package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.text.style.TextOverflow

/** Switch to full-width rows when the scaled service label is as tall as its icon. */
internal fun stackMeServices(labelSize: Dp): Boolean = labelSize >= FlareSizes.iconSizeLg

@Composable
internal fun MeServicesPanel(
    services: FlareMeServices,
    current: String?,
    onEntry: ((SettingsItem) -> Unit)?,
) {
    val stacked = stackMeServices(with(LocalDensity.current) { FlareSizes.fontSizeLg.toDp() })
    if (services.heading) MeServicesHeader(services.all, stacked, onEntry)
    ServiceTiles(services.items, current, onEntry, stacked || !services.heading)
}

/** Service center reuses the same ordering, tile colors and accessibility layout as the Me preview. */
@Composable
fun ServiceDirectory(services: List<SettingsItem>, frequent: FlareMeServices?, permissions: SettingsItem?, onSelect: (SettingsItem) -> Unit) {
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState())) {
        if (frequent != null) {
            SettingsHeading(LocalFlareAppStrings.current.meFrequentServices)
            val stacked = stackMeServices(with(LocalDensity.current) { FlareSizes.fontSizeLg.toDp() })
            ServiceTiles(frequent.items, null, onSelect, stacked)
        }
        services.forEach { item -> SettingsRow(item.withServiceTile(), onSelect = onSelect) }
        if (permissions != null) {
            SettingsBand()
            SettingsRow(permissions.withServiceTile(), onSelect = onSelect)
        }
    }
}

internal fun SettingsItem.withServiceTile(): SettingsItem {
    val name = icon ?: FLARE_ICON_FALLBACK
    return copy(icon = name, tile = tile ?: flareTileTone(name))
}

@Composable
private fun ServiceTiles(items: List<SettingsItem>, current: String?, onEntry: ((SettingsItem) -> Unit)?, stacked: Boolean) {
    if (stacked) {
        items.forEach { item -> SettingsRow(item.withServiceTile(), onSelect = onEntry, current = item.key == current) }
    } else {
        Row(Modifier.fillMaxWidth().padding(bottom = FlareSizes.spacingSm)) {
            val shown = items.take(3)
            shown.forEach { item -> MeServiceTile(item, item.key == current, onEntry, Modifier.weight(1f)) }
            repeat(3 - shown.size) { Spacer(Modifier.weight(1f)) }
        }
    }
}

@Composable
private fun MeServicesHeader(all: Boolean, stacked: Boolean, onEntry: ((SettingsItem) -> Unit)?) {
    val app = LocalFlareAppStrings.current
    val colors = flareColors()
    val title: @Composable (Modifier) -> Unit = { modifier ->
        Text(
            app.meServicesHeading, fontWeight = FlareTextRoles.Section.fontWeight,
            color = colors.textSecondary, fontSize = FlareTextRoles.Section.fontSize,
            modifier = modifier.semantics { heading() },
        )
    }
    val action: @Composable () -> Unit = {
        if (all) {
            val entry = SettingsItem(FlareMePage.ALL_SERVICES, app.meAllServices)
            Button(
                appearance = FlareButtonAppearance.Text, variant = FlareButtonVariant.Text,
                size = FlareControlSize.Sm, maintainTouchTarget = true,
                disabled = onEntry == null,
                onClick = { onEntry?.invoke(entry) },
            ) {
                Text(entry.label, color = colors.primaryText, fontSize = FlareSizes.fontSizeLg, fontWeight = FontWeight.Normal)
                FlareIcon("chevron-right", size = FlareSizes.iconSizeXs, tint = colors.primaryText)
            }
        }
    }
    val bounds = Modifier.fillMaxWidth().padding(horizontal = pageInset)
    if (stacked) {
        Column(bounds.padding(top = FlareSizes.spacingMd)) {
            title(Modifier)
            action()
        }
    } else {
        Row(bounds, verticalAlignment = Alignment.CenterVertically) {
            title(Modifier.weight(1f))
            action()
        }
    }
}

@Composable
private fun MeServiceTile(
    item: SettingsItem,
    current: Boolean,
    onEntry: ((SettingsItem) -> Unit)?,
    modifier: Modifier,
) {
    val colors = flareColors()
    val active = if (current) Modifier.background(colors.bgSelected).semantics { selected = true } else Modifier
    Column(
        modifier.then(active).navigationFocusRing()
            .clickable(enabled = onEntry != null, role = Role.Button) { onEntry?.invoke(item) }
            .padding(vertical = FlareSizes.spacing2xs, horizontal = FlareSizes.spacingXs),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        FlareIconTile(item.icon ?: FLARE_ICON_FALLBACK, size = FlareSizes.componentQuickTileSize, glyphSize = FlareSizes.iconSizeLg)
        Text(
            item.label, color = if (current) colors.primaryText else colors.textPrimary,
            fontWeight = if (current) FontWeight.SemiBold else null,
            fontSize = FlareSizes.fontSizeLg, textAlign = TextAlign.Center,
            maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = FlareSizes.fontSizeLg * FlareSizes.lineHeightNormal,
            modifier = Modifier.padding(top = FlareSizes.spacingSm),
        )
        settingsRowTag(item)?.let {
            Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}
