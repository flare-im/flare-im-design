package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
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
    val app = LocalFlareAppStrings.current
    when {
        services.heading -> {
            val stacked = stackMeServices(with(LocalDensity.current) { FlareSizes.fontSizeLg.toDp() })
            MeServicesHeader(services.all, stacked, onEntry)
            if (stacked) {
                services.items.forEach { SettingsRow(it.withServiceTile(), onSelect = onEntry, current = it.key == current) }
            } else ServiceTiles(services.items, current, onEntry)
        }
        services.all || services.catalog.isEmpty() -> {
            val entry = if (services.all) SettingsItem(FlareMePage.ALL_SERVICES, app.meAllServices, "plugin")
                else SettingsItem(FlareMePage.MANAGE_SERVICES, app.meManageHiddenServices, "plugin")
            SettingsRow(entry, onSelect = onEntry, current = entry.key == current)
        }
        else -> Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            val item = services.catalog.single()
            Column(Modifier.weight(1f)) {
                SettingsRow(item.withServiceTile(), onSelect = onEntry, current = item.key == current)
            }
            if (onEntry != null) {
                FlareIconControl(
                    label = app.meManageServices, modifier = Modifier.navigationFocusRing(),
                    onClick = { onEntry(SettingsItem(FlareMePage.MANAGE_SERVICES, app.meManageServices)) },
                ) { FlareIcon("more", tint = flareColors().textPrimary) }
            }
        }
    }
}

internal fun SettingsItem.withServiceTile(): SettingsItem {
    val name = icon ?: FLARE_ICON_FALLBACK
    return copy(icon = name, tile = tile ?: flareTileTone(name))
}

@Composable
internal fun ServiceTiles(items: List<SettingsItem>, current: String?, onEntry: ((SettingsItem) -> Unit)?) {
    Row(Modifier.widthIn(max = FlareSizes.componentFormColumnWidth).fillMaxWidth().padding(bottom = FlareSizes.spacingSm)) {
        val shown = items.take(FlareMeServices.MAX_TILES)
        shown.forEach { item -> MeServiceTile(item, item.key == current, onEntry, Modifier.weight(1f)) }
        repeat(FlareMeServices.MAX_TILES - shown.size) { Spacer(Modifier.weight(1f)) }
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
        modifier.heightIn(min = FlareSizes.touchTargetMin).then(active).navigationFocusRing()
            .clickable(enabled = onEntry != null, role = Role.Button) { onEntry?.invoke(item) }
            .padding(vertical = FlareSizes.spacing2xs, horizontal = FlareSizes.spacingXs),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        FlareIconTile(item.icon ?: FLARE_ICON_FALLBACK, size = FlareSizes.componentQuickTileSize, glyphSize = FlareSizes.iconSizeLg)
        Text(
            item.label, color = if (current) colors.primaryText else colors.textPrimary,
            fontWeight = if (current) FontWeight.SemiBold else null,
            fontSize = FlareSizes.fontSizeLg, textAlign = TextAlign.Center,
            maxLines = 1, overflow = TextOverflow.Ellipsis, lineHeight = FlareSizes.fontSizeLg * FlareSizes.lineHeightNormal,
            modifier = Modifier.padding(top = FlareSizes.spacingSm),
        )
        settingsRowTag(item)?.let {
            Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}
