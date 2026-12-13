package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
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
    FlareGroupedCard {
        if (stacked || !services.heading) {
            services.items.forEachIndexed { index, item ->
                if (index > 0) FlareGroupedCardDivider()
                SettingsRow(item, onSelect = onEntry, current = item.key == current)
            }
        } else {
            Row(Modifier.fillMaxWidth()) {
                services.items.forEach { item ->
                    MeServiceTile(item, item.key == current, onEntry, Modifier.weight(1f))
                }
            }
        }
    }
}

@Composable
private fun MeServicesHeader(all: Boolean, stacked: Boolean, onEntry: ((SettingsItem) -> Unit)?) {
    val app = LocalFlareAppStrings.current
    val colors = flareColors()
    val title: @Composable (Modifier) -> Unit = { modifier ->
        Text(
            app.meServicesHeading, fontWeight = FontWeight.Medium,
            color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd,
            modifier = modifier.semantics { heading() },
        )
    }
    val action: @Composable () -> Unit = {
        if (all) {
            val entry = SettingsItem(FlareMePage.ALL_SERVICES, app.meAllServices)
            Button(
                appearance = FlareButtonAppearance.Text,
                disabled = onEntry == null,
                onClick = { onEntry?.invoke(entry) },
            ) {
                Text(entry.label, color = colors.primaryText, fontSize = FlareSizes.fontSizeMd)
                FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.primaryText)
            }
        }
    }
    val bounds = Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingLg)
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
        modifier.heightIn(min = FlareSizes.touchTarget).then(active).navigationFocusRing()
            .clickable(enabled = onEntry != null, role = Role.Button) { onEntry?.invoke(item) }
            .padding(vertical = FlareSizes.spacingMd, horizontal = FlareSizes.spacingXs),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs, Alignment.CenterVertically),
    ) {
        FlareIcon(item.icon ?: FLARE_ICON_FALLBACK, size = FlareSizes.iconSizeLg, tint = colors.primaryText)
        Text(
            item.label, color = if (current) colors.primaryText else colors.textPrimary,
            fontWeight = if (current) FontWeight.SemiBold else null,
            fontSize = FlareSizes.fontSizeLg, textAlign = TextAlign.Center,
        )
        settingsRowTag(item)?.let { PluginBadgeTag(PluginBadge(it, PluginTone.Warning)) }
    }
}
