package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.dp

/** The trailing edge if the meta fits after the measured text, or null for its own row. */
internal fun inlineMetaEnd(lineEnd: Int, gap: Int, metaWidth: Int, maxWidth: Int): Int? =
    (lineEnd + gap + metaWidth).takeIf { lineEnd >= 0 && it <= maxWidth }

/**
 * A text bubble's body with its meta after the last line (spec/message-meta-placement-vectors.json `rules.inline`): when
 * the last line leaves room for the meta beside it, the meta sits at the bubble's bottom trailing corner on that line and
 * the bubble widens to hold both; otherwise — a full last line, right-to-left text, or a body that reports no line — it
 * takes its own trailing row under the body (bubbleFooter).
 */
@Composable
internal fun InlineMetaLayout(body: @Composable () -> Unit, meta: @Composable () -> Unit, alignEnd: Boolean) {
    val probe = remember { FlareTextLastLineProbe() }
    val gap = FlareSizes.spacingSm
    val footerGap = 3.dp
    CompositionLocalProvider(LocalFlareTextLastLine provides probe) {
        Layout(contents = listOf(body, meta)) { (bodyMeasurables, metaMeasurables), constraints ->
            val loose = constraints.copy(minWidth = 0, minHeight = 0)
            val bodies = bodyMeasurables.map { it.measure(loose) }
            val metas = metaMeasurables.map { it.measure(loose) }
            val bodyWidth = bodies.maxOfOrNull { it.width } ?: 0
            val bodyHeight = bodies.sumOf { it.height }
            val metaWidth = metas.maxOfOrNull { it.width } ?: 0
            val metaHeight = metas.sumOf { it.height }
            val gapPx = gap.roundToPx()
            // Where the last line ends inside the bubble: the text sits at the body's end in an outgoing bubble whose
            // quote is wider than it, at its start otherwise.
            val lineEnd = if (probe.lastLineEnd < 0) -1 else (if (alignEnd) bodyWidth - probe.textWidth else 0) + probe.lastLineEnd
            val inlineEnd = inlineMetaEnd(lineEnd, gapPx, metaWidth, constraints.maxWidth)
            if (inlineEnd != null) {
                val width = maxOf(bodyWidth, inlineEnd).coerceIn(constraints.minWidth, constraints.maxWidth)
                val height = maxOf(bodyHeight, metaHeight)
                layout(width, height) {
                    var y = 0
                    bodies.forEach { it.placeRelative(0, y); y += it.height }
                    metas.forEach { it.placeRelative(width - it.width, height - metaHeight) }
                }
            } else {
                val width = maxOf(bodyWidth, metaWidth).coerceIn(constraints.minWidth, constraints.maxWidth)
                val spacing = footerGap.roundToPx()
                layout(width, bodyHeight + spacing + metaHeight) {
                    var y = 0
                    bodies.forEach { it.placeRelative(if (alignEnd) width - it.width else 0, y); y += it.height }
                    y += spacing
                    metas.forEach { it.placeRelative(width - it.width, y) }
                }
            }
        }
    }
}

/**
 * The quote above the bubble body. The quote spans at least the body's width (the body keeps
 * its own), measured without intrinsics so every content renderer can sit under a quote.
 */
@Composable
internal fun QuotedBody(quote: @Composable () -> Unit, body: @Composable () -> Unit) {
    val gap = FlareSizes.spacingSm
    Layout(contents = listOf(quote, body)) { (quoteMeasurables, bodyMeasurables), constraints ->
        val loose = constraints.copy(minWidth = 0, minHeight = 0)
        val bodies = bodyMeasurables.map { it.measure(loose) }
        val bodyWidth = bodies.maxOfOrNull { it.width } ?: 0
        val quotes = quoteMeasurables.map { it.measure(loose.copy(minWidth = bodyWidth)) }
        val width = maxOf(bodyWidth, quotes.maxOfOrNull { it.width } ?: 0)
        val spacing = gap.roundToPx()
        layout(width, quotes.sumOf { it.height } + spacing + bodies.sumOf { it.height }) {
            var y = 0
            quotes.forEach { it.placeRelative(0, y); y += it.height }
            y += spacing
            // The reply starts under the quote, as on Vue — the bubble's side is not the text's.
            bodies.forEach { it.placeRelative(0, y); y += it.height }
        }
    }
}
