package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusProperties
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow

enum class FlareCallDeviceKind { Microphone, Speaker, Camera }

data class FlareCallDevice(val id: String, val label: String, val disabled: Boolean = false)

data class FlareCallDeviceGroup(
    val kind: FlareCallDeviceKind,
    val label: String,
    val selectedId: String? = null,
    val devices: List<FlareCallDevice>,
    val busy: Boolean = false,
) {
    val uniqueDevices get() = devices.filter { it.id.isNotEmpty() }.distinctBy { it.id }
}

internal class CallDeviceChoice(
    val device: FlareCallDevice,
    val selected: Boolean,
    val choose: (() -> Unit)?,
)

/** Only an anchored menu takes keyboard focus. Standalone pickers keep their host's focus. */
internal val LocalCallDeviceKeyboard = compositionLocalOf { false }

/** Only the host's confirmed selection draws a check. A null id follows the system default device. */
internal fun callDeviceChoices(
    group: FlareCallDeviceGroup,
    permission: FlareCapabilityState,
    onSelect: ((FlareCallDeviceKind, String) -> Unit)?,
): List<CallDeviceChoice> = group.uniqueDevices.map { device ->
    val enabled = permission == FlareCapabilityState.Available && !group.busy && !device.disabled
    CallDeviceChoice(
        device = device,
        selected = device.id == (group.selectedId ?: "default"),
        choose = if (enabled && onSelect != null) ({ onSelect(group.kind, device.id) }) else null,
    )
}

/**
 * Single-choice groups for the anchored [CallControls] devices slot. The host supplies the list
 * for the triggering key and closes it on selection. No second picker covers the call menu.
 */
@Composable
fun CallDevicePicker(
    groups: List<FlareCallDeviceGroup>,
    permission: FlareCapabilityState,
    permissionText: String,
    actionText: String? = null,
    placeholder: String? = null,
    onSelect: ((FlareCallDeviceKind, String) -> Unit)? = null,
    onPermissionAction: (() -> Unit)? = null,
) {
    val hint = placeholder ?: flareStrings().selectDevice
    val choices = groups.map { callDeviceChoices(it, permission, onSelect) }
    val focusGroup = if (LocalCallDeviceKeyboard.current) choices.indexOfFirst { rows ->
        rows.any { it.choose != null }
    } else -1
    Column(
        Modifier.widthIn(max = FlareSizes.componentCallDevicePanelWidth),
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingLg),
    ) {
        if (permission != FlareCapabilityState.Available) {
            CapabilityBoundary(permission, permissionText, actionText, onPermissionAction) {}
        }
        groups.forEachIndexed { index, group ->
            key(group.kind) {
                CallDeviceRows(group, choices[index], hint, focusGroup == index)
            }
        }
    }
}

@OptIn(androidx.compose.ui.ExperimentalComposeUiApi::class)
@Composable
private fun CallDeviceRows(group: FlareCallDeviceGroup, rows: List<CallDeviceChoice>, hint: String, autofocus: Boolean) {
    val secondary = flareColors().callOnStageSecondary
    val keyboard = LocalCallDeviceKeyboard.current
    val focus = remember { FocusRequester() }
    val first = rows.firstOrNull { it.choose != null }
    val last = rows.lastOrNull { it.choose != null }
    val target = if (autofocus) rows.firstOrNull { it.selected && it.choose != null } ?: first else null
    Column(Modifier.selectableGroup().semantics { contentDescription = group.label }) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
        ) {
            Text(group.label, Modifier.weight(1f, fill = false), color = secondary, fontSize = FlareSizes.fontSizeSm)
            if (group.busy) BusySpinner(FlareSizes.iconSizeSm, secondary, flareStrings().loading)
        }
        if (rows.none { it.selected }) Text(hint, color = secondary, fontSize = FlareSizes.fontSizeSm)
        Spacer(Modifier.height(FlareSizes.spacingSm))
        rows.forEach { row ->
            key(row.device.id) {
                // Up/Down stop at the group's boundaries. Tab can continue to another group.
                val modifier = if (target == row) Modifier.focusRequester(focus) else Modifier
                CallDeviceRow(row, modifier.focusProperties {
                    if (keyboard) canFocus = row.choose != null
                    if (row == first) up = FocusRequester.Cancel
                    if (row == last) down = FocusRequester.Cancel
                })
            }
        }
    }
    LaunchedEffect(target?.device?.id) { if (target != null) focus.requestFocus() }
}

@Composable
private fun CallDeviceRow(row: CallDeviceChoice, modifier: Modifier) {
    val color = flareColors().callOnStage
    Row(
        modifier.fillMaxWidth().heightIn(min = FlareSizes.touchTargetMin).navigationFocusRing()
            .flareDimmed(if (row.choose == null) FlareOpacity.disabled else 1f)
            .selectable(row.selected, enabled = row.choose != null, role = Role.RadioButton) { row.choose?.invoke() }
            .padding(horizontal = FlareSizes.spacingSm),
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            row.device.label, Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis,
            fontSize = FlareSizes.fontSizeLg, color = color,
        )
        if (row.selected) FlareIcon("check", size = FlareSizes.iconSizeSm, tint = color)
    }
}
