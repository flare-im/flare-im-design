package com.flare.im.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow

enum class FlareServiceAction { Pin, Unpin, MoveUp, MoveDown, Hide, Restore }

/** Emit edit intents. The rows change only when the host publishes a new SDK projection. */
@Composable
fun ServiceManagement(
    services: FlareMeServices,
    onAction: (FlareServiceAction, String) -> Unit,
    busy: Boolean = false,
    error: String? = null,
) {
    val copy = LocalFlareAppStrings.current
    val count = services.items.size
    var limitId by remember(services) { mutableStateOf<String?>(null) }
    fun send(action: FlareServiceAction, id: String) {
        if (busy) return
        if (action == FlareServiceAction.Pin && count >= FlareMeServices.MAX_TILES) {
            limitId = id
            return
        }
        limitId = null
        onAction(action, id)
    }
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState())) {
        SettingsNotice(copy.meServiceManageHint)
        if (error != null) ServiceNotice(error)
        SettingsHeading(copy.meServicePinnedCount(count), Modifier.clearAndSetSemantics {
            heading()
            contentDescription = copy.meServicePinnedCountLabel(count)
        })
        val reduced = flareReducedMotion()
        services.items.forEachIndexed { index, item ->
            key(item.key) {
                val position by animateFloatAsState(
                    targetValue = index.toFloat(),
                    animationSpec = tween(if (reduced) 0 else FlareMotion.fast, easing = FlareMotion.fastEasing),
                    label = "service-position",
                )
                Box(Modifier.graphicsLayer { translationY = if (reduced) 0f else (position - index) * size.height }) {
                    ServiceRow(item, services, busy, ::send, index = index)
                }
            }
        }
        SettingsBand()
        SettingsHeading(copy.meServiceOthers)
        services.others.forEach { item ->
            ServiceRow(item, services, busy, ::send)
            if (limitId == item.key) ServiceNotice(copy.meServicePinLimit)
        }
        if (services.hidden.isNotEmpty()) {
            SettingsBand()
            SettingsHeading(copy.meServiceHidden)
            services.hidden.forEach { ServiceRow(it, services, busy, ::send, hidden = true) }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ServiceNotice(text: String) {
    val requester = remember { BringIntoViewRequester() }
    LaunchedEffect(text) {
        withFrameNanos { }
        requester.bringIntoView()
    }
    Box(Modifier.bringIntoViewRequester(requester).semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }) {
        SettingsNotice(text)
    }
}

/** Arrow order also determines keyboard traversal and the fallback focus at either end. */
internal fun serviceMoves(index: Int?, count: Int) = buildList {
    if (index != null && index > 0) add(FlareServiceAction.MoveUp)
    if (index != null && index < count - 1) add(FlareServiceAction.MoveDown)
}

@Composable
private fun ServiceRow(
    item: SettingsItem,
    services: FlareMeServices,
    busy: Boolean,
    send: (FlareServiceAction, String) -> Unit,
    index: Int? = null,
    hidden: Boolean = false,
) {
    val copy = LocalFlareAppStrings.current
    val colors = flareColors()
    val moves = serviceMoves(index, services.items.size)
    val up = remember { FocusRequester() }
    val down = remember { FocusRequester() }
    var moving by remember { mutableStateOf<FlareServiceAction?>(null) }
    fun focus(action: FlareServiceAction) = if (action == FlareServiceAction.MoveUp) up else down
    fun move(action: FlareServiceAction) {
        moving = action
        send(action, item.key)
    }
    LaunchedEffect(index, busy) {
        if (busy || moving == null) return@LaunchedEffect
        val target = moving?.takeIf { it in moves } ?: moves.firstOrNull()
        moving = null
        if (target != null) focus(target).requestFocus()
    }
    Row(
        Modifier.fillMaxWidth().heightIn(min = FlareSizes.componentListRowMinHeight)
            .padding(start = if (hidden) pageInset else FlareSizes.spacingXs, end = FlareSizes.spacingSm)
            .padding(vertical = FlareSizes.spacingXs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (!hidden) PinControl(item, index != null, busy, send)
        Column(Modifier.weight(1f).semantics(mergeDescendants = true) {
            if (!busy) customActions = moves.map { action ->
                val label = if (action == FlareServiceAction.MoveUp) copy.meServiceMoveUp else copy.meServiceMoveDown
                CustomAccessibilityAction(label) { move(action); true }
            }
        }) {
            Text(item.label, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(services.groupFor(item).label(copy), color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        moves.forEach { action ->
            key(action) {
                val upwards = action == FlareServiceAction.MoveUp
                FlareIconControl(
                    label = if (upwards) copy.meServiceMoveUpLabel(item.label) else copy.meServiceMoveDownLabel(item.label),
                    modifier = Modifier.focusRequester(focus(action)).navigationFocusRing(),
                    onClick = { move(action) }, enabled = !busy, minSize = FlareSizes.touchTargetMin,
                ) {
                    Box(Modifier.rotate(if (upwards) 180f else 0f)) { FlareIcon("arrow-down", tint = colors.textSecondary) }
                }
            }
        }
        VisibilityButton(item, hidden, busy, send)
    }
}

@Composable
private fun PinControl(item: SettingsItem, pinned: Boolean, busy: Boolean, send: (FlareServiceAction, String) -> Unit) {
    val copy = LocalFlareAppStrings.current
    FlareIconControl(
        label = if (pinned) copy.meServiceUnpin(item.label) else copy.meServicePin(item.label),
        modifier = Modifier.navigationFocusRing().semantics { selected = pinned },
        enabled = !busy, minSize = FlareSizes.touchTargetMin,
        onClick = { send(if (pinned) FlareServiceAction.Unpin else FlareServiceAction.Pin, item.key) },
    ) {
        if (pinned) Icon(Icons.Filled.Star, contentDescription = null, tint = flareColors().primaryText,
            modifier = Modifier.size(FlareSizes.iconSizeMd))
        else FlareIcon("star", size = FlareSizes.iconSizeMd, tint = flareColors().textSecondary)
    }
}

@Composable
private fun VisibilityButton(item: SettingsItem, hidden: Boolean, busy: Boolean, send: (FlareServiceAction, String) -> Unit) {
    val copy = LocalFlareAppStrings.current
    Button(
        variant = FlareButtonVariant.Text, appearance = FlareButtonAppearance.Text,
        maintainTouchTarget = true, disabled = busy,
        onClick = { send(if (hidden) FlareServiceAction.Restore else FlareServiceAction.Hide, item.key) },
    ) {
        Text(
            if (hidden) copy.meServiceRestore else copy.meServiceHide,
            color = flareColors().primaryText, fontSize = FlareSizes.fontSizeLg,
            modifier = Modifier.padding(horizontal = FlareSizes.spacingXs).clearAndSetSemantics {
                contentDescription = if (hidden) copy.meServiceRestoreLabel(item.label) else copy.meServiceHideLabel(item.label)
            },
        )
    }
}
