package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.DoneAll
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.ExpandLess
import androidx.compose.material.icons.outlined.ExpandMore
import androidx.compose.material.icons.outlined.NotificationsOff
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Locale

// MARK: contract (pure, testable without a Compose runtime)

/** Batch actions a host may expose over a multi-selection of conversations. */
enum class ConversationBatchAction { MarkRead, Mute, Archive, Delete }

/** Host-declared capabilities; a false entry hides the action entirely. */
data class ConversationBatchCapabilities(
    val markRead: Boolean = false,
    val mute: Boolean = false,
    val archive: Boolean = false,
    val delete: Boolean = false,
) {
    fun allows(action: ConversationBatchAction): Boolean = when (action) {
        ConversationBatchAction.MarkRead -> markRead
        ConversationBatchAction.Mute -> mute
        ConversationBatchAction.Archive -> archive
        ConversationBatchAction.Delete -> delete
    }
}

/** One failed item of the previous batch, with a user-facing reason mapped by the host. */
data class ConversationBatchFailure(val id: String, val title: String, val reason: String)

/** Outcome of the previous batch as written by the host. */
data class ConversationBatchResult(
    val succeeded: List<String> = emptyList(),
    val failed: List<ConversationBatchFailure> = emptyList(),
)

data class ConversationBatchSummary(val succeededCount: Int, val failedCount: Int, val retryIds: List<String>)

/** True when the host limit is positive and the selection exceeds it. */
fun batchSelectionExceeded(selectedCount: Int, maxSelection: Int?): Boolean =
    maxSelection != null && maxSelection > 0 && selectedCount > maxSelection

/**
 * Actions the toolbar may offer right now: empty while busy, with nothing selected, or over
 * `maxSelection`; otherwise capability-enabled actions in canonical order.
 */
fun batchActionsAvailable(
    selectedIds: List<String>,
    capabilities: ConversationBatchCapabilities?,
    busy: Boolean,
    maxSelection: Int? = null,
): List<ConversationBatchAction> {
    if (busy || selectedIds.isEmpty() || batchSelectionExceeded(selectedIds.size, maxSelection)) return emptyList()
    if (capabilities == null) return emptyList()
    return ConversationBatchAction.entries.filter(capabilities::allows)
}

/** Counts of the previous batch and the deduplicated IDs a retry should target. */
fun summarizeBatchResult(result: ConversationBatchResult?): ConversationBatchSummary {
    if (result == null) return ConversationBatchSummary(0, 0, emptyList())
    val retryIds = LinkedHashSet<String>()
    for (f in result.failed) if (f.id.isNotEmpty()) retryIds.add(f.id)
    return ConversationBatchSummary(result.succeeded.size, result.failed.size, retryIds.toList())
}

// Explicit toolbar templates take {n} per the component contract. Kit templates name each argument.
internal fun ConversationBatchSummary.succeededText(strings: FlareStrings, hostTemplate: String?): String =
    hostTemplate?.replace("{n}", succeededCount.toString())
        ?: strings.conversationBatchToolbarSucceededSummary.replace("{count}", succeededCount.toString())

internal fun ConversationBatchSummary.failedText(strings: FlareStrings, hostTemplate: String?): String =
    hostTemplate?.replace("{n}", failedCount.toString())
        ?: strings.conversationBatchToolbarFailedSummary.replace("{count}", failedCount.toString())

internal fun batchMaxSelectionText(max: Int, strings: FlareStrings, locale: Locale, hostTemplate: String?): String {
    if (hostTemplate != null) return hostTemplate.replace("{n}", max.toString())
    return flarePluralForm(
        max.toLong(), strings.conversationBatchToolbarMaxSelectionOne, strings.conversationBatchToolbarMaxSelection, locale,
    ).replace("{max}", max.toString())
}

private object RetryPending

/**
 * Batch toolbar for the conversation list in multi-select mode. Same bar / count / actions /
 * cancel visual as [MessageBatchToolbar], plus a partial-failure strip with per-item reasons and a
 * retry-failed entry. Emits intents only; the host owns `busy`, `result` and the DangerConfirm
 * step for Delete. Spec: Conversation/ConversationBatchToolbar.
 */
@Suppress("NAME_SHADOWING")
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ConversationBatchToolbar(
    selectedIds: List<String>,
    capabilities: ConversationBatchCapabilities,
    busy: Boolean = false,
    result: ConversationBatchResult? = null,
    maxSelection: Int? = null,
    onAction: ((ConversationBatchAction, List<String>) -> Unit)? = null,
    onRetryFailed: ((List<String>) -> Unit)? = null,
    onClearSelection: (() -> Unit)? = null,
    onDismissResult: (() -> Unit)? = null,
    selectedText: String? = null,
    emptyText: String? = null,
    markReadText: String? = null,
    muteText: String? = null,
    archiveText: String? = null,
    deleteText: String? = null,
    cancelText: String? = null,
    busyText: String? = null,
    succeededSummaryText: String? = null,
    failedSummaryText: String? = null,
    retryFailedText: String? = null,
    dismissText: String? = null,
    expandText: String? = null,
    collapseText: String? = null,
    maxSelectionText: String? = null,
) {
    val strings = flareStrings()
    val selectedText = selectedText ?: strings.selectedSuffix
    val emptyText = emptyText ?: strings.conversationBatchToolbarEmpty
    val markReadText = markReadText ?: strings.conversationBatchToolbarMarkRead
    val muteText = muteText ?: strings.conversationBatchToolbarMute
    val archiveText = archiveText ?: strings.conversationBatchToolbarArchive
    val deleteText = deleteText ?: strings.delete
    val cancelText = cancelText ?: strings.conversationBatchToolbarCancel
    val busyText = busyText ?: strings.conversationBatchToolbarBusy
    val retryFailedText = retryFailedText ?: strings.conversationBatchToolbarRetryFailed
    val dismissText = dismissText ?: strings.conversationBatchToolbarDismiss
    val expandText = expandText ?: strings.conversationBatchToolbarExpand
    val collapseText = collapseText ?: strings.collapse
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusLg)
    var pending by remember { mutableStateOf<Any?>(null) }
    var expanded by remember { mutableStateOf(false) }
    LaunchedEffect(busy) { if (!busy) pending = null }
    LaunchedEffect(result) { expanded = false }

    val count = selectedIds.size
    val exceeded = batchSelectionExceeded(count, maxSelection)
    val available = batchActionsAvailable(selectedIds, capabilities, busy, maxSelection)
    val summary = summarizeBatchResult(result)
    val hasResult = summary.failedCount > 0 || summary.succeededCount > 0
    val hint = when {
        busy -> busyText
        count == 0 -> emptyText
        exceeded && maxSelection != null -> batchMaxSelectionText(maxSelection, strings, flareLocale(), maxSelectionText)
        else -> null
    }
    val visible = ConversationBatchAction.entries.filter(capabilities::allows)

    Column(
        Modifier.fillMaxWidth()
            .shadow(8.dp, shape, clip = false)
            .clip(shape)
            .background(colors.bgPrimary)
            .border(1.dp, colors.borderPrimary, shape),
    ) {
        FlowRow(
            Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacing2sm),
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd, Alignment.Start),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.defaultMinSize(minHeight = FlareSizes.touchTarget)) {
                    Text("$count", color = colors.primaryText, fontWeight = FontWeight.Bold, fontSize = FlareSizes.fontSize2xl.value.sp)
                    Text(" $selectedText", color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd.value.sp)
                }
                if (hint != null) {
                    val tint = if (exceeded && !busy) colors.warningText else colors.textTertiary
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs),
                        modifier = Modifier.defaultMinSize(minHeight = FlareSizes.touchTarget)
                            .semantics { liveRegion = LiveRegionMode.Polite },
                    ) {
                        if (busy) BusySpinner(FlareSizes.iconSizeSm, tint, flareStrings().loading)
                        else if (exceeded) Icon(Icons.Outlined.ErrorOutline, contentDescription = null, tint = tint, modifier = Modifier.size(FlareSizes.spacing2md))
                        Text(hint, color = tint, fontSize = FlareSizes.fontSizeSm.value.sp)
                    }
                }
            }
            if (onAction != null || onClearSelection != null) {
                FlowRow(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
                    if (onAction != null) {
                        for (action in visible) {
                            BatchButton(
                                colors,
                                icon = action.icon(),
                                label = action.label(markReadText, muteText, archiveText, deleteText),
                                enabled = action in available,
                                pending = busy && pending == action,
                                busyText = busyText,
                                tint = if (action == ConversationBatchAction.Delete) colors.errorText else null,
                            ) {
                                pending = action
                                onAction(action, selectedIds.toList())
                            }
                        }
                    }
                    if (onClearSelection != null) {
                        BatchIconButton(colors, Icons.Outlined.Close, cancelText, enabled = !busy, onTap = onClearSelection)
                    }
                }
            }
        }

        if (hasResult) {
            val failed = summary.failedCount > 0
            Column(
                Modifier.fillMaxWidth().background(colors.bgSecondary).padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacingSm),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                FlowRow(
                    Modifier.fillMaxWidth().semantics { liveRegion = LiveRegionMode.Polite },
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                    verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                        modifier = Modifier.defaultMinSize(minHeight = FlareSizes.touchTarget),
                    ) {
                        Icon(
                            if (failed) Icons.Outlined.ErrorOutline else Icons.Outlined.CheckCircle,
                            contentDescription = null,
                            tint = if (failed) colors.errorText else colors.successText,
                            modifier = Modifier.size(16.dp),
                        )
                        Row {
                            if (failed) {
                                Text(
                                    summary.failedText(strings, failedSummaryText),
                                    color = colors.errorText, fontWeight = FontWeight.SemiBold, fontSize = FlareSizes.fontSizeMd.value.sp,
                                )
                            }
                            if (failed && summary.succeededCount > 0) Text(" · ", color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd.value.sp)
                            if (summary.succeededCount > 0 || !failed) {
                                Text(
                                    summary.succeededText(strings, succeededSummaryText),
                                    color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd.value.sp,
                                )
                            }
                        }
                    }
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
                        if (failed) {
                            BatchButton(
                                colors,
                                icon = if (expanded) Icons.Outlined.ExpandLess else Icons.Outlined.ExpandMore,
                                label = if (expanded) collapseText else expandText,
                                enabled = true, pending = false, busyText = busyText, ghost = true,
                            ) { expanded = !expanded }
                        }
                        if (summary.retryIds.isNotEmpty() && onRetryFailed != null) {
                            BatchButton(
                                colors,
                                icon = Icons.Outlined.Refresh,
                                label = "$retryFailedText (${summary.retryIds.size})",
                                enabled = !busy, pending = busy && pending === RetryPending, busyText = busyText, primary = true,
                            ) {
                                pending = RetryPending
                                onRetryFailed(summary.retryIds.toList())
                            }
                        }
                        if (onDismissResult != null) {
                            BatchIconButton(colors, Icons.Outlined.Close, dismissText, enabled = !busy) {
                                expanded = false
                                onDismissResult()
                            }
                        }
                    }
                }
                if (expanded && result != null && result.failed.isNotEmpty()) {
                    LazyColumn(Modifier.fillMaxWidth().heightIn(max = 200.dp), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                        itemsIndexed(result.failed, key = { i, f -> "${f.id}-$i" }) { _, item ->
                            FlowRow(
                                Modifier.fillMaxWidth()
                                    .clip(RoundedCornerShape(FlareSizes.radiusSm))
                                    .background(colors.bgPrimary)
                                    .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacing2xs)
                                    .semantics(mergeDescendants = true) { contentDescription = "${item.title} ${item.reason}" },
                                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                            ) {
                                Text(
                                    item.title, color = colors.textPrimary, fontWeight = FontWeight.Medium,
                                    fontSize = FlareSizes.fontSizeSm.value.sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
                                )
                                Text(item.reason, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm.value.sp)
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun ConversationBatchAction.icon(): ImageVector = when (this) {
    ConversationBatchAction.MarkRead -> Icons.Outlined.DoneAll
    ConversationBatchAction.Mute -> Icons.Outlined.NotificationsOff
    ConversationBatchAction.Archive -> Icons.Outlined.Archive
    ConversationBatchAction.Delete -> Icons.Outlined.DeleteOutline
}

private fun ConversationBatchAction.label(markRead: String, mute: String, archive: String, delete: String): String = when (this) {
    ConversationBatchAction.MarkRead -> markRead
    ConversationBatchAction.Mute -> mute
    ConversationBatchAction.Archive -> archive
    ConversationBatchAction.Delete -> delete
}

@Composable
private fun BatchButton(
    colors: FlareColors,
    icon: ImageVector,
    label: String,
    enabled: Boolean,
    pending: Boolean,
    busyText: String,
    tint: Color? = null,
    ghost: Boolean = false,
    primary: Boolean = false,
    onTap: () -> Unit,
) {
    val fg = when {
        primary -> Color.White
        enabled || pending -> tint ?: if (ghost) colors.textSecondary else colors.textPrimary
        else -> colors.textTertiary
    }
    val bg = when {
        primary -> colors.primary
        ghost -> Color.Transparent
        else -> colors.bgSecondary
    }
    val description = if (pending) "$label · $busyText" else label
    Row(
        Modifier.defaultMinSize(minHeight = FlareSizes.touchTarget, minWidth = FlareSizes.touchTarget)
            .clip(RoundedCornerShape(FlareSizes.radiusMd))
            .background(bg)
            .then(if (enabled) Modifier.clickable(onClick = onTap) else Modifier)
            .flareDimmed(if (enabled) 1f else if (pending) 0.85f else 0.45f)
            .padding(horizontal = FlareSizes.spacing2sm)
            .semantics(mergeDescendants = true) { contentDescription = description },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs),
    ) {
        if (pending) BusySpinner(FlareSizes.iconSizeSm, fg, flareStrings().loading)
        else Icon(icon, contentDescription = null, tint = fg,
            modifier = Modifier.size(controlIconSize(flareCompactOverlays(), FlareSizes.iconSizeSm)))
        Text(label, color = fg, fontWeight = FontWeight.Medium, fontSize = FlareSizes.fontSizeMd.value.sp, maxLines = 1)
    }
}

@Composable
private fun BatchIconButton(colors: FlareColors, icon: ImageVector, label: String, enabled: Boolean, onTap: () -> Unit) {
    Row(
        Modifier.size(FlareSizes.touchTarget)
            .clip(RoundedCornerShape(FlareSizes.radiusMd))
            .background(colors.bgSecondary)
            .then(if (enabled) Modifier.clickable(onClick = onTap) else Modifier)
            .flareDimmed(if (enabled) 1f else 0.45f),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center,
    ) {
        Icon(icon, contentDescription = label, tint = colors.textSecondary,
            modifier = Modifier.size(controlIconSize(flareCompactOverlays(), FlareSizes.iconSizeSm)))
    }
}
