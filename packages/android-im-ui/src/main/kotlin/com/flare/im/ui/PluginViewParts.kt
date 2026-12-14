package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.constrainWidth
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * A plugin page's lazy list around an embedded view: the page's own items before ([header]) and after ([footer]) the
 * view, which draws its parts on one primary panel between them.
 */
internal class PluginViewList(
    val page: PluginPageRef,
    val data: Map<String, Any?>?,
    val state: LazyListState,
    val contentPadding: PaddingValues,
    val header: LazyListScope.() -> Unit,
    val footer: LazyListScope.() -> Unit,
)

/**
 * Where a [PluginView] sits — the padding it gives itself, in every state: [None] leaves it to the host's surface;
 * [Sheet] is the kit bottom sheet's insets — spacing md on top, lg at the sides and xl at the bottom ([PluginForm]'s);
 * [SheetTop] is the top of a sheet with more under it (a preface above [PluginForm]) — md on top, lg at the sides and no
 * bottom inset, so the next part's own top inset is the gap.
 */
enum class PluginViewInset { None, Sheet, SheetTop }

/** The padding of [inset] (spec rules.inset), around whatever the view draws — the card shell included. */
internal fun pluginViewInsetPadding(inset: PluginViewInset): PaddingValues = when (inset) {
    PluginViewInset.None -> PaddingValues(0.dp)
    PluginViewInset.Sheet ->
        PaddingValues(start = FlareSizes.spacingLg, end = FlareSizes.spacingLg, top = FlareSizes.spacingMd, bottom = FlareSizes.spacingXl)
    PluginViewInset.SheetTop ->
        PaddingValues(start = FlareSizes.spacingLg, end = FlareSizes.spacingLg, top = FlareSizes.spacingMd, bottom = 0.dp)
}

/** An action on its way out: confirmation and form come first; [block] marks a choices submit. */
internal data class PluginActionRun(val action: PluginViewAction, val payload: PluginActionPayload, val block: Int?) {
    /** The first step: the confirmation when the action asks one or is a danger action (R2: always), else what follows. */
    fun start(): PluginActionStep =
        if (!action.confirm.isNullOrEmpty() || action.style == PluginActionStyle.Danger) PluginActionStep.Confirm(this) else confirmed()

    /** Past the confirmation: the form when the action collects one, else out as it is. */
    fun confirmed(): PluginActionStep =
        if (!action.form.isNullOrEmpty()) PluginActionStep.Form(this) else PluginActionStep.Emit(this, payload)

    /** The form was submitted: out with its values beside what the action already carries (a row, a selection). */
    fun submitted(values: Map<String, Any?>): PluginActionStep = PluginActionStep.Emit(this, payload.copy(formValues = values))
}

/** Where an action run stands: asking, collecting its form, or handed over with its payload. */
internal sealed interface PluginActionStep {
    data class Confirm(val run: PluginActionRun) : PluginActionStep
    data class Form(val run: PluginActionRun) : PluginActionStep
    data class Emit(val run: PluginActionRun, val payload: PluginActionPayload) : PluginActionStep
}

/** One thing a view draws, in order, with a key that is unique within the view (rows are drawn once per key). */
internal sealed interface PluginViewPart {
    val key: String
    data object InlineForm : PluginViewPart { override val key = "inline-form" }

    data object Quote : PluginViewPart { override val key: String get() = "quote" }
    data object TitleRow : PluginViewPart { override val key: String get() = "title" }

    /** A line of words: the unavailable title or reason (secondary), or a read-only copy's closing line ([quiet]). */
    data class Line(override val key: String, val text: String, val quiet: Boolean) : PluginViewPart

    data class Fields(val fields: List<PluginViewField>) : PluginViewPart { override val key: String get() = "fields" }

    data class Block(val index: Int, val block: PluginBlock) : PluginViewPart { override val key: String get() = "b$index" }

    /** One row of the rows block at [index]; [first] draws no divider above it. */
    data class Row(val index: Int, val rows: PluginRowsBlock, val row: PluginRow, val first: Boolean) : PluginViewPart {
        override val key: String get() = "r$index:${row.key}"
    }

    data class RowsEmpty(val index: Int, val text: String) : PluginViewPart { override val key: String get() = "e$index" }

    /** The day heading before the row at [position] of the rows block at [index] (rules.rowsGroupByDay). */
    data class RowDay(val index: Int, val position: Int, val text: String) : PluginViewPart {
        override val key: String get() = "d$index:$position"
    }

    data class Keys(val actions: List<PluginViewAction>) : PluginViewPart { override val key: String get() = "keys" }

    /** An overview's quick keys, closing the card that holds its hero or stats (R2.1). */
    data object Quick : PluginViewPart { override val key: String get() = "quick" }

    data class DetailKey(val enabled: Boolean) : PluginViewPart { override val key: String get() = "detail" }

    data class Error(val text: String) : PluginViewPart { override val key: String get() = "error" }

    /** The upgrade notice of a view this build cannot draw ([FlarePluginUpgradeNotice], card). */
    data object Upgrade : PluginViewPart { override val key: String get() = "upgrade" }
}

/** The position a section's child keys its local state by: apart from every top-level position. */
internal fun pluginSectionChildIndex(section: Int, child: Int): Int = 1000 + section * 10 + child

/**
 * What a view draws, in order: on a card the quote and the title row; an unavailable view's title and reason; then the
 * fields, the blocks (a rows block as one part per row, each key once, or its empty line), the action [keys] and the
 * [detailKey]; a read-only copy's closing line; the failure.
 */
internal fun pluginViewParts(
    view: PluginViewModel,
    embedded: Boolean,
    quote: Boolean,
    reasonLine: String?,
    keys: List<PluginViewAction>,
    detailKey: Boolean?,
    failure: String?,
    strings: FlareStrings,
    nowMs: Long = FlareServerClock.nowMs(),
): List<PluginViewPart> = buildList {
    if (!embedded && quote) add(PluginViewPart.Quote)
    if (!embedded) add(PluginViewPart.TitleRow)
    // No title row: an unavailable embedded view still says what it was.
    PluginViewFormat.unavailableLine(view, embedded)?.let { add(PluginViewPart.Line("unavailable", it, quiet = false)) }
    // Why it is unavailable, under the title; a view this build cannot draw says how to get one that can.
    if (view.upgradeRequired) add(PluginViewPart.Upgrade)
    else if (!view.available && reasonLine != null) add(PluginViewPart.Line("reason", reasonLine, quiet = false))
    if (view.available) {
        if (view.fields.isNotEmpty()) add(PluginViewPart.Fields(view.fields))
        view.blocks.forEachIndexed { index, block ->
            if (block is PluginRowsBlock) {
                val rows = PluginViewFormat.rowsOnce(block.rows)
                if (rows.isEmpty()) PluginViewFormat.rowsEmpty(block, strings)?.let { add(PluginViewPart.RowsEmpty(index, it)) }
                val days = PluginViewFormat.rowDayHeadings(block.copy(rows = rows), nowMs, strings, null)
                rows.forEachIndexed { position, row ->
                    val day = days[position]
                    if (day != null) add(PluginViewPart.RowDay(index, position, day))
                    add(PluginViewPart.Row(index, block, row, first = position == 0 || day != null))
                }
            } else {
                add(PluginViewPart.Block(index, block))
            }
        }
        if (keys.isNotEmpty()) add(PluginViewPart.Keys(keys))
        if (detailKey != null) add(PluginViewPart.DetailKey(detailKey))
    }
    // A read-only copy closes with why nothing on it acts.
    if (view.available && reasonLine != null) add(PluginViewPart.Line("readonly", reasonLine, quiet = true))
    if (failure != null) add(PluginViewPart.Error(failure))
}

/** Wrapping text actions; the optional final details key stays at the trailing edge of its row. */
@Composable
internal fun PluginActionFooter(trailingDetail: Boolean, compact: Boolean = false, content: @Composable () -> Unit) {
    Layout(content = content, modifier = if (compact) Modifier else Modifier.fillMaxWidth()) { measurables, constraints ->
        val gap = (if (compact) FlareSizes.spacingSm else FlareSizes.spacingMd).roundToPx()
        val lineGap = FlareSizes.spacingSm.roundToPx()
        val items = measurables.map { it.measure(constraints.copy(minWidth = 0, minHeight = 0)) }
        val ideal = items.sumOf { it.width } + gap * (items.size - 1).coerceAtLeast(0)
        val width = constraints.constrainWidth(if (constraints.hasBoundedWidth && !compact) constraints.maxWidth else ideal)
        val positions = mutableListOf<Pair<Int, Int>>()
        var x = 0
        var y = 0
        var rowHeight = 0
        items.forEachIndexed { index, item ->
            if (x > 0 && x + item.width > width) {
                x = 0
                y += rowHeight + lineGap
                rowHeight = 0
            }
            val itemX = if (trailingDetail && index == items.lastIndex) maxOf(x, width - item.width) else x
            positions += itemX to y
            x += item.width + gap
            rowHeight = maxOf(rowHeight, item.height)
        }
        layout(width, constraints.constrainHeight(y + rowHeight)) {
            items.forEachIndexed { index, item -> item.placeRelative(positions[index].first, positions[index].second) }
        }
    }
}

/**
 * The space above a part (R1 on a page): none for the first, none between the rows of one block (a hairline divides them), 2xl
 * on either side of a section (between groups), lg between other blocks.
 */
internal fun pluginPartGap(previous: PluginViewPart?, part: PluginViewPart, page: Boolean = true): Dp = when {
    previous == null -> 0.dp
    previous is PluginViewPart.RowDay -> FlareSizes.spacingXs
    part is PluginViewPart.Row && !part.first -> 0.dp
    // A message card keeps its tighter rhythm; R1 is the page's.
    !page -> FlareSizes.spacingMd
    pluginPartIsSection(previous) || pluginPartIsSection(part) -> FlareSizes.spacing2xl
    else -> FlareSizes.spacingLg
}

private fun pluginPartIsSection(part: PluginViewPart): Boolean = part is PluginViewPart.Block && part.block is PluginSectionBlock

/**
 * One segment of the primary panel a page draws its view on: the first rounds the top and pads md above, the last rounds
 * the bottom and pads md below, the ones between keep [gap] above, so the segments read as one card.
 */
internal fun Modifier.pluginPanel(surface: Color, first: Boolean, last: Boolean, gap: Dp): Modifier {
    val top = if (first) FlareSizes.radiusLg else 0.dp
    val bottom = if (last) FlareSizes.radiusLg else 0.dp
    return background(surface, RoundedCornerShape(topStart = top, topEnd = top, bottomStart = bottom, bottomEnd = bottom))
        .padding(
            start = FlareSizes.spacingMd, end = FlareSizes.spacingMd,
            top = if (first) FlareSizes.spacingMd else gap, bottom = if (last) FlareSizes.spacingMd else 0.dp,
        )
}

/** The host's answers for the ids not known yet; an id it cannot answer keeps the fallback. */
internal suspend fun pluginResolvedUsers(
    ids: List<String>,
    known: Map<String, PluginUser>,
    resolveUser: suspend (String) -> PluginUser?,
): Map<String, PluginUser> {
    val found = LinkedHashMap<String, PluginUser>()
    for (id in ids) {
        if (id in known || id in found) continue
        val user = runCatching { resolveUser(id) }.getOrNull() ?: continue
        found[id] = user
    }
    return found
}

/** Runs [onChange] after a composition in which [value] differs from the last one seen (not on the first). */
@Composable
internal fun <T> PluginOnChange(value: T, onChange: (old: T, new: T) -> Unit) {
    val seen = remember { arrayOf<Any?>(value) }
    val action by rememberUpdatedState(onChange)
    LaunchedEffect(value) {
        @Suppress("UNCHECKED_CAST")
        val old = seen[0] as T
        if (old != value) {
            seen[0] = value
            action(old, value)
        }
    }
}
