package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

// ── blocks ──────────────────────────────────────────────────────────────────

/** The semantic colour of a tone as text (`*Text` tokens; neutral is the secondary text). */
@Composable
internal fun pluginToneText(tone: PluginTone?): Color {
    val colors = flareColors()
    return when (tone ?: PluginTone.Neutral) {
        PluginTone.Neutral -> colors.textSecondary
        PluginTone.Info -> colors.infoText
        PluginTone.Success -> colors.successText
        PluginTone.Warning -> colors.warningText
        PluginTone.Danger -> colors.errorText
    }
}

/** The ground a tone tints (the fill of the pair, faint). */
@Composable
internal fun pluginToneGround(tone: PluginTone?): Color {
    val colors = flareColors()
    return when (tone ?: PluginTone.Neutral) {
        PluginTone.Neutral -> colors.bgTertiary
        PluginTone.Info -> colors.info.copy(alpha = 0.12f)
        PluginTone.Success -> colors.success.copy(alpha = 0.12f)
        PluginTone.Warning -> colors.warning.copy(alpha = 0.12f)
        PluginTone.Danger -> colors.error.copy(alpha = 0.12f)
    }
}

// The kit tag's mix (Vue FlareTag): the tone at 6% over the primary surface, and an edge of its ink at 18%.
private const val BADGE_TINT = 0.06f
private const val BADGE_EDGE = 0.18f

/**
 * A badge as the kit tag (spec rules.badge): the tone's `*Text` ink on a faint tint of the tone over the primary surface
 * (neutral: secondary text on the tertiary background), caption size, one line. It is words, never a control.
 */
@Composable
internal fun PluginBadgeTag(given: PluginBadge, modifier: Modifier = Modifier) {
    val colors = flareColors()
    // R3: a value outside the plugin's values reads as the unknown status, neutral, never the raw text.
    val badge = if (given.unmapped) PluginBadge(flareStrings().pluginViewUnknownStatus, PluginTone.Neutral) else given
    val ink = pluginToneText(badge.tone)
    val surface = when (badge.tone) {
        PluginTone.Neutral -> colors.bgTertiary
        PluginTone.Info -> colors.info.copy(alpha = BADGE_TINT).compositeOver(colors.bgPrimary)
        PluginTone.Success -> colors.success.copy(alpha = BADGE_TINT).compositeOver(colors.bgPrimary)
        PluginTone.Warning -> colors.warning.copy(alpha = BADGE_TINT).compositeOver(colors.bgPrimary)
        PluginTone.Danger -> colors.error.copy(alpha = BADGE_TINT).compositeOver(colors.bgPrimary)
    }
    val shape = RoundedCornerShape(FlareSizes.radiusSm)
    Text(
        badge.text, color = ink, fontSize = FlareTextRoles.Caption.fontSize, fontWeight = FontWeight.Medium,
        lineHeight = FlareTextRoles.Caption.fontSize * FlareTextRoles.Caption.lineHeight, maxLines = 1, overflow = TextOverflow.Ellipsis,
        modifier = modifier.clip(shape).background(surface).border(1.dp, ink.copy(alpha = BADGE_EDGE), shape)
            .padding(horizontal = FlareSizes.spacing2xs),
    )
}

/** Label/value rows; a value with a `count` or `duration` format is written in the viewer's words. */
@Composable
private fun PluginFieldRows(fields: List<PluginViewField>) {
    val colors = flareColors()
    val strings = flareStrings()
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
        fields.forEach { field ->
            Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
                Text(field.label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg, modifier = Modifier.widthIn(min = 56.dp))
                Text(PluginFormatRules.text(field.value, field.format, strings), color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, modifier = Modifier.weight(1f))
            }
        }
    }
}

@Composable
internal fun PluginTextBlockView(block: PluginTextBlock) {
    val colors = flareColors()
    val strings = flareStrings()
    var expanded by remember(block) { mutableStateOf(false) }
    var overflows by remember(block) { mutableStateOf(false) }
    val (size, weight) = when (block.style) {
        PluginTextStyle.Title -> FlareSizes.fontSize2xl to FontWeight.SemiBold
        PluginTextStyle.Body -> FlareSizes.fontSizeLg to FontWeight.Normal
        PluginTextStyle.Secondary -> FlareSizes.fontSizeMd to FontWeight.Normal
    }
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
        Text(
            block.text,
            color = if (block.style == PluginTextStyle.Secondary) colors.textSecondary else colors.textPrimary,
            fontSize = size, fontWeight = weight,
            maxLines = if (expanded) Int.MAX_VALUE else block.maxLines ?: Int.MAX_VALUE,
            overflow = TextOverflow.Ellipsis,
            onTextLayout = { if (!expanded) overflows = it.hasVisualOverflow },
        )
        if (block.maxLines != null && (overflows || expanded)) {
            Text(
                if (expanded) strings.collapse else strings.expand,
                color = colors.primaryText, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium,
                modifier = Modifier.clickable(role = Role.Button) { expanded = !expanded }.padding(vertical = FlareSizes.spacing3xs),
            )
        }
    }
}

@Composable
internal fun PluginChoicesBlockView(
    index: Int,
    block: PluginChoicesBlock,
    choices: MutableState<PluginChoicesInteraction>,
    locked: Boolean,
    offline: Boolean,
    busyActionId: String?,
    summarize: Boolean = false,
    replyDeadline: Long? = null,
    onSubmit: (PluginViewAction, List<Int>) -> Unit,
) {
    var state by choices
    val colors = flareColors()
    val strings = flareStrings()
    val action = block.action
    var expanded by remember(block) { mutableStateOf(false) }
    val summary = summarize && !expanded && block.options.size > 3
    var ended by remember(replyDeadline) { mutableStateOf(replyDeadline != null && FlareServerClock.nowMs() >= replyDeadline) }
    LaunchedEffect(replyDeadline) {
        if (replyDeadline == null) return@LaunchedEffect
        while (!ended) {
            val wait = replyDeadline - FlareServerClock.nowMs()
            if (wait > 0) delay(wait) else ended = true
        }
    }
    val interactive = state.isInteractive(block, index, locked || offline || ended)
    val chosen = state.shown(block, index).toSet()
    val disconnected = offline && action != null && !block.closed
    val boxes = block.multiple && (interactive || disconnected)
    val submitEnabled = state.submitEnabled(block, index)
    val submitting = state.pending?.takeIf { it.block == index }
    val loading = submitting != null && submitting.actionId == busyActionId
    fun pick(option: Int) {
        if (action == null || replyDeadline != null && FlareServerClock.nowMs() >= replyDeadline) return
        val (next, selection) = state.tap(block, index, option, locked || offline)
        state = next
        if (selection != null) onSubmit(action, selection)
    }
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        val options = if (summary) block.preview(chosen) else block.options
        options.forEach { option ->
            val selected = option.index in chosen
            val waiting = disconnected || (interactive && state.capped(block, index, option.index))
            val percent = PluginViewFormat.percentText(option, block.showResults)
            val votes = PluginViewFormat.votesText(option, block.showResults, strings, flareLocale())
            val shape = RoundedCornerShape(FlareSizes.radiusMd)
            Box(
                Modifier.fillMaxWidth().heightIn(min = FlareSizes.touchTargetMin)
                    // A held option keeps its layer and only changes its alpha (no layer dropped when it frees up).
                    .flareDimmed(if (waiting) FlareOpacity.disabled else 1f)
                    .clip(shape)
                    .background(colors.bgSecondary)
                    .border(1.dp, if (selected) colors.borderSelected else colors.borderPrimary, shape)
                    .clickable(enabled = interactive && !waiting, role = if (boxes) Role.Checkbox else Role.Button) { pick(option.index) }
                    .semantics(mergeDescendants = true) {
                        this.selected = selected
                        contentDescription = listOfNotNull(option.label, percent, votes).joinToString(", ")
                    },
                contentAlignment = Alignment.CenterStart,
            ) {
                if (block.showResults) {
                    val fraction = ((option.percent ?: 0).coerceIn(0, 100)) / 100f
                    Box(Modifier.matchParentSize()) {
                        Box(Modifier.fillMaxHeight().fillMaxWidth(fraction).background(colors.primary.copy(alpha = if (selected) 0.16f else 0.08f)))
                    }
                }
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingXs),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                ) {
                    if (boxes) PluginCheckBox(selected)
                    Text(option.label, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg,
                        fontWeight = if (selected) FontWeight.Medium else FontWeight.Normal, modifier = Modifier.weight(1f))
                    if (selected && !boxes) FlareIcon("check", size = FlareSizes.iconSizeSm, tint = colors.primaryText)
                    percent?.let { Text(it, color = if (selected) colors.primaryText else colors.textSecondary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold) }
                    votes?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm) }
                }
            }
        }
        if (summary) {
            val label = if (chosen.size > 3) strings.pluginViewSeeAllSelected else strings.pluginViewSeeAll
            Button(label = label.replace("{count}", block.options.size.toString()).replace("{selected}", chosen.size.toString()),
                appearance = FlareButtonAppearance.Text, block = true, onClick = { expanded = true })
        }
        val controls = if (block.multiple) boxes else action?.id != "rsvp" && (submitEnabled || loading)
        if (action != null && !block.closed && controls) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                if (!block.multiple) Box(Modifier.weight(1f)) {
                    Button(label = strings.cancel, variant = FlareButtonVariant.Secondary, block = true,
                        maintainTouchTarget = true, disabled = locked || submitting != null, onClick = { state = state.cancel(index) })
                }
                Box(Modifier.weight(1f)) {
                    Button(
                        label = if (block.multiple) action.label else strings.confirmAction,
                        variant = if (action.style == PluginActionStyle.Danger) FlareButtonVariant.Danger else FlareButtonVariant.Primary,
                        loading = loading, disabled = !interactive || !submitEnabled, block = true, maintainTouchTarget = true,
                        onClick = { state.submission(block, index, locked || offline)?.let { onSubmit(action, it) } },
                    )
                }
            }
        }
        if (disconnected) PluginCaption(strings.pluginViewAvailableOnline)
        PluginViewFormat.choicesFooter(block, strings)?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm) }
    }
}

/** The square a multiple choice draws while it can still be changed. */
@Composable
private fun PluginCheckBox(on: Boolean) {
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusXs)
    Box(
        Modifier.size(18.dp).clip(shape).background(if (on) colors.primary else colors.bgPrimary)
            .border(1.5.dp, if (on) colors.primary else colors.borderHover, shape),
        contentAlignment = Alignment.Center,
    ) {
        if (on) FlareIcon("check", size = 12.dp, tint = Color.White)
    }
}

@Composable
internal fun PluginEntriesBlockView(block: PluginEntriesBlock, users: Map<String, PluginUser>, viewerId: String?, onSeeAll: (() -> Unit)?) {
    val colors = flareColors()
    val strings = flareStrings()
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        if (block.items.isEmpty()) {
            block.emptyText?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd) }
        }
        block.items.forEachIndexed { position, entry ->
            // A grouped block opens each group with its header row.
            PluginViewFormat.entryGroupHeader(block, entry, strings, flareLocale())?.let { header ->
                Text(
                    header, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.fillMaxWidth().padding(top = if (position > 0) FlareSizes.spacingXs else 0.dp).semantics { heading() },
                )
            }
            val name = PluginViewFormat.entryName(entry, users)
            // One reading in drawing order: number, avatar, name, me, badge, text.
            Row(
                Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
                verticalAlignment = Alignment.Top,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                for (part in PluginViewFormat.entryParts(block, entry, users, viewerId)) when (part) {
                    PluginEntryPart.Number -> Text("${PluginViewFormat.entryNumber(block, entry)}.", color = colors.textTertiary,
                        fontSize = FlareSizes.fontSizeMd, modifier = Modifier.widthIn(min = 20.dp))
                    PluginEntryPart.Avatar -> {
                        val userId = entry.userId.orEmpty()
                        Avatar(userId = userId, displayName = name.orEmpty(), size = 20.dp, avatarUrl = users[userId]?.avatarUrl)
                    }
                    PluginEntryPart.Name -> Text(name.orEmpty(), color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
                        fontWeight = FontWeight.SemiBold, maxLines = 1)
                    PluginEntryPart.Me -> Text(
                        strings.pluginViewMe, color = colors.primaryText, fontSize = FlareSizes.fontSizeXs, fontWeight = FontWeight.Medium,
                        modifier = Modifier.clip(RoundedCornerShape(FlareSizes.radiusXs)).background(colors.primary.copy(alpha = FlareOpacity.tintWeak))
                            .padding(horizontal = FlareSizes.spacingXs),
                    )
                    PluginEntryPart.Badge -> entry.badge?.let { PluginBadgeTag(it) }
                    PluginEntryPart.Text -> Text(entry.text, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, modifier = Modifier.weight(1f))
                }
                entry.timeMs?.let { timeMs ->
                    Text(
                        PluginViewFormat.dateTime(timeMs, FlareServerClock.nowMs(), strings, null),
                        color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm, maxLines = 1,
                    )
                }
            }
        }
        if (block.more) {
            Row(
                Modifier.heightIn(min = FlareSizes.touchTargetMin)
                    .clickable(enabled = onSeeAll != null, role = Role.Button) { onSeeAll?.invoke() },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
            ) {
                Text(PluginViewFormat.seeAll(block.total, strings), color = colors.primaryText, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium)
                FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.primaryText)
            }
        }
    }
}

/**
 * One row of a page's list (spec rules.pageRows): the badge and the first cell, under them the other cells, and the
 * row's action keys at its end. The words read as one item; each key is its own control (a row whose only action opens
 * a page is one control instead, rules.rowTap).
 */
@Composable
internal fun PluginRowItem(
    block: PluginRowsBlock,
    row: PluginRow,
    divided: Boolean,
    nowMs: Long,
    spinning: (PluginViewAction) -> Boolean,
    disabled: Boolean,
    labelRows: Boolean = false,
    onRun: (PluginViewAction, PluginRowAction) -> Unit,
) {
    val colors = flareColors()
    val strings = flareStrings()
    // R3: a toned or unmapped cell is a Tag at the row's end (under the amount), not part of the second line.
    val tags = row.cells.withIndex().filter { (i, cell) -> i > 0 && (cell.tone != null || cell.unmapped) }
    val lines = PluginViewFormat.rowLines(block.copy(columns = block.columns.filterIndexed { i, _ -> tags.none { it.index == i } }),
        row.copy(cells = row.cells.filterIndexed { i, _ -> tags.none { it.index == i } }), nowMs, strings, null)
    // R2.3 (rules.rowTap): a row whose only action opens a page is one control ending with a chevron, and draws no key.
    val tap = PluginViewFormat.rowTap(block, row)
    val actions = if (tap != null) emptyList() else PluginViewFormat.rowActions(block, row)
    val reasons = (tap?.let { listOf(it) } ?: actions).mapNotNull { it.first.disabledReason }.distinct()
    val tapModifier = tap?.let { (action, bound) ->
        Modifier.clickable(enabled = !disabled && action.disabledReason == null, role = Role.Button) { onRun(action, bound) }
    } ?: Modifier
    // The words read as one item; a tappable row is that item itself (a nested merge would split its name off).
    val words = if (tap == null) Modifier.semantics(mergeDescendants = true) {} else Modifier
    // Busy as on a key: the row that ran the action spins in place of its chevron.
    val chevron: @Composable () -> Unit = {
        if (tap != null) if (spinning(tap.first)) SettingsRowSpinner()
            else FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.textTertiary)
    }
    // rules.rowsIcon (§12.24): only a block that declares an icon draws its rows as records (5.8 ledger lines) — the
    // circle, who or what first, the signed amount at the end; without one the rows are rules.pageRows items below.
    if (!labelRows && pluginRowsAreRecords(block)) {
        val ledger = pluginLedgerLine(block, row, nowMs, strings)
        val amount = ledger.value
        val kind = pluginLedgerKind(amount)
        Column(Modifier.fillMaxWidth()) {
            if (divided) Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderSecondary))
            Row(
                Modifier.fillMaxWidth().then(tapModifier).heightIn(min = FlareSizes.componentRecordRowHeight).padding(vertical = FlareSizes.spacingSm),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
            ) {
                PluginLedgerIcon(kind, row.icon ?: block.icon)
                Row(Modifier.weight(1f).then(words), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                            Text(ledger.title.ifEmpty { row.badge?.text.orEmpty() }, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl,
                                maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                            if (ledger.title.isNotEmpty()) row.badge?.let { PluginBadgeTag(it) }
                        }
                        ledger.line?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm, maxLines = 1, overflow = TextOverflow.Ellipsis) }
                        reasons.forEach { PluginCaption(it) }
                    }
                    Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
                        Text(pluginSignedAmount(amount), color = if (kind == PluginLedgerKind.Income) colors.successText else colors.textPrimary,
                            fontSize = FlareSizes.fontSize2xl, fontWeight = FontWeight.SemiBold, style = FlareTabularFigures, maxLines = 1)
                        // A completed status stays quiet; any other reads as its Tag under the amount.
                        ledger.tags.forEach { cell ->
                            PluginStatusValue(cell.text, cell.format, cell.tone, cell.unmapped, strings, warnKey = "${block.source}/${row.key}")
                        }
                    }
                }
                actions.forEach { (action, bound) ->
                    Button(label = action.label, variant = PluginViewFormat.variant(action), size = FlareControlSize.Sm,
                        loading = spinning(action), disabled = disabled || action.disabledReason != null, onClick = { onRun(action, bound) })
                }
                chevron()
            }
        }
        return
    }
    Column(Modifier.fillMaxWidth()) {
        if (divided) Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderSecondary))
        Row(
            Modifier.fillMaxWidth().then(tapModifier).heightIn(min = FlareSizes.touchTargetMin).padding(vertical = FlareSizes.spacingSm),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            Column(
                Modifier.weight(1f).then(words),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
            ) {
                if (labelRows) block.columns.firstOrNull()?.label?.takeIf { it.isNotEmpty() }?.let {
                    Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                    row.badge?.let { PluginBadgeTag(it) }
                    Text(lines.primary, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, fontWeight = FontWeight.Medium,
                        maxLines = if (labelRows) Int.MAX_VALUE else 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                }
                if (labelRows) PluginFieldRows(PluginViewFormat.rowFields(block, row, nowMs, strings, null))
                else lines.secondary?.let {
                    Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                reasons.forEach { PluginCaption(it) }
            }
            if (tags.isNotEmpty()) Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs)) {
                tags.forEach { (_, cell) -> PluginStatusValue(cell.text, cell.format, cell.tone, cell.unmapped, strings, warnKey = "${block.source}/${row.key}") }
            }
            actions.forEach { (action, bound) ->
                Button(
                    label = action.label, variant = PluginViewFormat.variant(action), size = FlareControlSize.Sm,
                    loading = spinning(action), disabled = disabled || action.disabledReason != null, onClick = { onRun(action, bound) },
                )
            }
            chevron()
        }
    }
}

@Composable
internal fun PluginPeopleBlockView(block: PluginPeopleBlock, users: Map<String, PluginUser>) {
    val colors = flareColors()
    val side = 24.dp
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        block.groups.forEach { group ->
            val tone = pluginToneText(group.tone)
            Row(
                Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                if (group.userIds.isNotEmpty()) {
                    Box(Modifier.width(side + (side * 2 / 3) * (group.userIds.size - 1)).height(side)) {
                        group.userIds.forEachIndexed { i, userId ->
                            val user = PluginViewFormat.user(userId, users)
                            Box(Modifier.offset(x = (side * 2 / 3) * i).border(1.5.dp, colors.bgPrimary, CircleShape)) {
                                Avatar(userId = userId, displayName = user.name, size = side, avatarUrl = user.avatarUrl)
                            }
                        }
                    }
                }
                Text(group.label, color = tone, fontSize = FlareSizes.fontSizeMd)
                Text(group.count.toString(), color = tone, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.weight(1f))
            }
        }
    }
}

/** A status block (R3): its label and the kit Tag in its tone; a value outside the plugin's values reads unknown. */
@Composable
internal fun PluginStatusBlockView(block: PluginStatusBlock, warnScope: String) {
    val colors = flareColors()
    Row(
        Modifier.semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        block.label?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd) }
        PluginStatusValue(block.text, null, block.tone, block.unmapped, flareStrings(), warnKey = "$warnScope/${block.label.orEmpty()}")
    }
}

@Composable
internal fun PluginProgressBlockView(block: PluginProgressBlock) {
    val colors = flareColors()
    val text = PluginViewFormat.progressText(block)
    val fraction = block.percent.coerceIn(0, 100) / 100f
    Column(
        Modifier.fillMaxWidth().semantics(mergeDescendants = true) {
            progressBarRangeInfo = ProgressBarRangeInfo(fraction, 0f..1f)
            stateDescription = text
        },
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            block.label?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd) }
            Spacer(Modifier.weight(1f))
            Text(text, color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold)
        }
        Box(Modifier.fillMaxWidth().height(FlareSizes.spacing2xs).clip(CircleShape).background(colors.bgTertiary)) {
            Box(Modifier.fillMaxHeight().fillMaxWidth(fraction).clip(CircleShape).background(colors.primary))
        }
    }
}

@Composable
internal fun PluginTimeBlockView(block: PluginTimeBlock) {
    val colors = flareColors()
    val strings = flareStrings()
    // `atMs` is the server's clock, so now is the server's too (spec/server-clock-vectors.json).
    var now by remember(block) { mutableLongStateOf(FlareServerClock.nowMs()) }
    LaunchedEffect(block) {
        if (!block.countdown) return@LaunchedEffect
        while (true) {
            now = FlareServerClock.nowMs()
            val end = block.rangeEnd
            val wait = when {
                end != null && now >= end -> break
                end != null && now >= block.atMs -> end - now
                else -> minOf(block.atMs - now, PluginViewFormat.countdownDelay(block.atMs, now) ?: break)
            }
            delay(wait)
        }
    }
    val text = PluginViewFormat.timeText(block.atMs, block.endMs, now, strings, null)
    val countdown = block.timer(now, strings)
    Row(
        Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        block.label?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd) }
        Text(text, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg)
        Spacer(Modifier.weight(1f))
        countdown?.let {
            Text(it.text, color = if (it.refreshMs == null) colors.textTertiary else colors.warningText, fontSize = FlareSizes.fontSizeSm,
                fontWeight = FontWeight.Medium)
        }
    }
}

@Composable
internal fun PluginNoteBlockView(block: PluginNoteBlock, inSection: Boolean = false) {
    if (inSection && block.tone == PluginTone.Info) {
        Text(block.text, color = flareColors().textSecondary, fontSize = FlareTextRoles.Caption.fontSize, modifier = Modifier.fillMaxWidth())
        return
    }
    Text(
        block.text, color = pluginToneText(block.tone), fontSize = FlareSizes.fontSizeMd,
        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(FlareSizes.radiusSm)).background(pluginToneGround(block.tone))
            .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacingXs),
    )
}
