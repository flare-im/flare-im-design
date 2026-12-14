package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp

/** Every placement uses the same guarded action runner as a choice in the card. */
@Composable
internal fun PluginViewKeys(
    actions: List<PluginViewAction>,
    layout: PluginViewActionLayout,
    embedded: Boolean,
    cardFooter: Boolean,
    phone: Boolean,
    busyActionId: String?,
    disabled: Boolean,
    listLead: (@Composable () -> Unit)?,
    detail: (@Composable () -> Unit)?,
    onRun: (PluginViewAction) -> Unit,
) {
    when (layout) {
        PluginViewActionLayout.Quick -> PluginQuickKeys(actions, phone, busyActionId, disabled, null, onRun)
        PluginViewActionLayout.Groups -> PluginGroupedKeys(actions, disabled, busyActionId, listLead, onRun)
        else -> Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
            val colors = flareColors()
            val list = layout == PluginViewActionLayout.List
            val compact = layout == PluginViewActionLayout.Compact || cardFooter
            if (!embedded) Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderSecondary))
            val keys: @Composable () -> Unit = {
                actions.forEachIndexed { index, action ->
                    if (list && index > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderSecondary))
                    Button(
                        label = action.label, variant = PluginViewFormat.variant(action),
                        loading = busyActionId == action.id,
                        disabled = (disabled && busyActionId != action.id) || action.disabledReason != null,
                        size = if (list) FlareControlSize.Md else FlareControlSize.Sm,
                        block = list,
                        appearance = if (compact) FlareButtonAppearance.Standard else FlareButtonAppearance.Text,
                        maintainTouchTarget = true,
                        onClick = { onRun(action) },
                        content = if (list) ({ PluginListKey(action) }) else null,
                    )
                }
                detail?.invoke()
            }
            if (list) Column(Modifier.fillMaxWidth()) { keys() }
            else PluginActionFooter(trailingDetail = detail != null, compact = compact) { keys() }
            actions.mapNotNull { it.disabledReason }.distinct().forEach { PluginCaption(it) }
        }
    }
}

@Composable
private fun PluginListKey(action: PluginViewAction) {
    val colors = flareColors()
    val tint = when (action.style) {
        PluginActionStyle.Danger -> colors.errorText
        PluginActionStyle.Primary -> colors.primaryText
        else -> colors.textSecondary
    }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(action.label, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold,
            color = tint, modifier = Modifier.weight(1f))
        FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = tint)
    }
}

@Composable
private fun PluginGroupedKeys(
    actions: List<PluginViewAction>,
    disabled: Boolean,
    busyActionId: String?,
    listLead: (@Composable () -> Unit)?,
    onRun: (PluginViewAction) -> Unit,
) {
    val strings = flareStrings()
    val (danger, regular) = actions.partition { pluginActionRole(it) == PluginActionRole.Danger }
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xl)) {
        val groups = pluginActionLists(regular)
        val leadsFirst = groups.firstOrNull()?.let { pluginActionListTitle(it.group, strings) == null } == true
        if (listLead != null && !leadsFirst) PluginActionListCard(null, emptyList(), disabled, onRun, lead = listLead)
        groups.forEachIndexed { index, group ->
            PluginActionListCard(pluginActionListTitle(group.group, strings), group.actions, disabled, onRun, busyActionId,
                lead = listLead.takeIf { index == 0 && leadsFirst })
        }
        PluginDangerCard(danger, disabled, onRun)
    }
}
