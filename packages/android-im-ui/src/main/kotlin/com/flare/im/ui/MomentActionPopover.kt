package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue

/** Posting options never duplicate Like or Comment. Only a destructive action starts a second group. */
internal fun momentOptions(
    strings: FlareStrings, share: Boolean, delete: Boolean, report: Boolean,
): List<FlareActionItem> = buildList {
    if (share) add(FlareActionItem("share", strings.momentShare, icon = "share"))
    if (delete) add(FlareActionItem("delete", strings.delete, icon = "delete", group = "danger", danger = true))
    else if (report) add(FlareActionItem("report", strings.report, icon = "flag"))
}

/**
 * The ellipsis is the only in-flow element. The menu opens in the phone action sheet or in the
 * anchored menu's popup window, so the body, pictures and comments never move. The host confirms deletion.
 */
@Composable
fun MomentActionPopover(
    onShare: (() -> Unit)? = null,
    onDelete: (() -> Unit)? = null,
    onReport: (() -> Unit)? = null,
) {
    val strings = flareStrings()
    val items = momentOptions(strings, onShare != null, onDelete != null, onReport != null)
    if (items.isEmpty()) return
    val compact = flareCompactOverlays()
    var expanded by remember(items, compact) { mutableStateOf(false) }
    val dismiss = { expanded = false }
    val select: (String) -> Unit = { id ->
        when (id) {
            "share" -> onShare?.invoke()
            "delete" -> onDelete?.invoke()
            "report" -> onReport?.invoke()
            else -> Unit
        }
    }
    Box {
        IconButton(
            "more", strings.momentActions, customSize = FlareSizes.touchTargetMin,
            tint = if (expanded) flareColors().primaryText else flareColors().textPrimary,
            onClick = { expanded = true },
        )
        if (compact) {
            if (expanded) ActionMenuSheet(items, strings.momentOptionsTitle, onDismiss = dismiss, onSelect = select)
        } else {
            ActionMenu(expanded, items, onDismiss = dismiss, onSelect = select, label = strings.momentOptionsTitle)
        }
    }
}
