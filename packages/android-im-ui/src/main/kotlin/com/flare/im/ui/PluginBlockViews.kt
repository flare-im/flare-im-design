package com.flare.im.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.CollectionInfo
import androidx.compose.ui.semantics.CollectionItemInfo
import androidx.compose.ui.semantics.collectionInfo
import androidx.compose.ui.semantics.collectionItemInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.SubcomposeAsyncImage
import kotlinx.coroutines.delay
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/** A section: its label as a collapsible header ([PluginSectionBlock.collapsed] is how it starts) and its blocks. */
@Composable
internal fun PluginSectionBlockView(block: PluginSectionBlock, child: @Composable (Int, PluginBlock) -> Unit) {
    val colors = flareColors()
    val strings = flareStrings()
    val label = block.label?.takeIf { it.isNotEmpty() }
    var expanded by remember(block.label, block.collapsed) { mutableStateOf(!block.collapsed) }
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd)) {
        if (label != null) {
            Row(
                Modifier.fillMaxWidth().heightIn(min = FlareSizes.touchTargetMin)
                    .clickable(role = Role.Button) { expanded = !expanded }
                    .semantics(mergeDescendants = true) {
                        heading()
                        stateDescription = if (expanded) strings.collapse else strings.expand
                    },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
            ) {
                Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.weight(1f))
                FlareIcon(if (expanded) "chevron-up" else "chevron-down", size = FlareSizes.iconSizeSm, tint = colors.textTertiary)
            }
        }
        if (expanded || label == null) block.blocks.forEachIndexed { index, item -> child(index, item) }
    }
}

/** The colour of a stat's value: its tone's ink, else the primary text. */
@Composable
internal fun pluginStatColor(tone: PluginTone?): Color =
    if (tone == null || tone == PluginTone.Neutral) flareColors().textPrimary else pluginToneText(tone)

/** Columns of a stats grid: three for three or six figures, else two. */
internal fun pluginStatsColumns(count: Int): Int = if (count == 3 || count == 6) 3 else 2

/** 2 to 6 figures in a grid of [pluginStatsColumns] columns. */
@Composable
internal fun PluginStatsBlockView(block: PluginStatsBlock) {
    val colors = flareColors()
    val strings = flareStrings()
    val locale = flareLocale()
    val columns = pluginStatsColumns(block.items.size)
    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        block.items.chunked(columns).forEach { line ->
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                line.forEach { item ->
                    Column(
                        Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(FlareSizes.radiusMd)).background(colors.bgSecondary)
                            .padding(FlareSizes.spacingSm).semantics(mergeDescendants = true) {},
                        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
                    ) {
                        Text(item.label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        // R10: a card's secondary figure is fontSize.3xl 18/600 in tabular digits; an amount reads its currency.
                        val text = PluginFormatRules.text(item.value, item.format, strings)
                        Text(text, color = pluginStatColor(item.tone),
                            fontSize = FlareSizes.fontSize3xl, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                            style = FlareTabularFigures,
                            // A description replaces the merged words, so it carries the label too.
                            modifier = Modifier.semantics { contentDescription = "${item.label} ${FlareCurrencyFormat.spokenAmount(text, locale)}" })
                        item.trend?.takeIf { it.text.isNotEmpty() }?.let { PluginTrendView(it) }
                    }
                }
                // A short last line keeps the grid's column width.
                repeat(columns - line.size) { Box(Modifier.weight(1f)) }
            }
        }
    }
}

/** The words of a trend's direction, said with its text. */
internal fun pluginTrendWords(direction: PluginTrendDirection, strings: FlareStrings): String = when (direction) {
    PluginTrendDirection.Up -> strings.pluginViewTrendUp
    PluginTrendDirection.Down -> strings.pluginViewTrendDown
    PluginTrendDirection.Flat -> strings.pluginViewTrendFlat
}

/** A trend: an arrow (none when flat) and the text, success up, error down, secondary flat; the direction is said. */
@Composable
internal fun PluginTrendView(trend: PluginTrend) {
    val colors = flareColors()
    val strings = flareStrings()
    val ink = when (trend.direction) {
        PluginTrendDirection.Up -> colors.successText
        PluginTrendDirection.Down -> colors.errorText
        PluginTrendDirection.Flat -> colors.textSecondary
    }
    Row(
        Modifier.semantics(mergeDescendants = true) { contentDescription = "${pluginTrendWords(trend.direction, strings)} ${trend.text}" },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
    ) {
        if (trend.direction != PluginTrendDirection.Flat) {
            Box(Modifier.rotate(if (trend.direction == PluginTrendDirection.Up) 180f else 0f)) {
                FlareIcon("arrow-down", size = 12.dp, tint = ink)
            }
        }
        Text(trend.text, color = ink, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.Medium)
    }
}

/** The colours of a chart's series (and a donut's slices, in turn): the chart tokens `colors.chart.series1..6`, in order, never the status colours. */
@Composable
internal fun pluginChartPalette(): List<Color> {
    val colors = flareColors()
    return listOf(colors.chartSeries1, colors.chartSeries2, colors.chartSeries3, colors.chartSeries4, colors.chartSeries5, colors.chartSeries6)
}

/**
 * A bar, line or donut chart over resolved points, drawn on a [Canvas] with kit tokens; the empty text when no series has
 * a point. Several series name their colours in a legend; a donut names its points.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun PluginChartBlockView(block: PluginChartBlock) {
    val colors = flareColors()
    val strings = flareStrings()
    val palette = pluginChartPalette()
    if (!block.hasPoints) {
        Text(block.emptyText?.takeIf { it.isNotEmpty() } ?: strings.pluginViewEmpty, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd)
        return
    }
    Column(
        Modifier.fillMaxWidth().semantics(mergeDescendants = true) { contentDescription = PluginChartRules.summary(block) },
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        if (block.chartKind == PluginChartKind.Donut) {
            val slices = PluginChartRules.donutSlices(block.series.firstOrNull()?.points.orEmpty())
            val track = colors.bgTertiary
            Canvas(Modifier.fillMaxWidth().height(140.dp)) {
                val side = min(size.width, size.height)
                val ring = side * 0.18f
                val diameter = side - ring
                val topLeft = Offset((size.width - diameter) / 2, (size.height - diameter) / 2)
                drawArc(track, 0f, 360f, false, topLeft, Size(diameter, diameter), style = Stroke(ring))
                slices.forEach { slice ->
                    drawArc(palette[slice.index % palette.size], (slice.start * 360 - 90).toFloat(), (slice.sweep * 360).toFloat(), false,
                        topLeft, Size(diameter, diameter), style = Stroke(ring))
                }
            }
        } else {
            val series = block.series.filter { it.points.isNotEmpty() }
            val (low, high) = PluginChartRules.range(series)
            val labels = PluginChartRules.labels(series)
            val axis = colors.borderSecondary
            val line = block.chartKind == PluginChartKind.Line
            Canvas(Modifier.fillMaxWidth().height(120.dp)) {
                fun y(value: Double): Float = size.height - ((value - low) / (high - low)).toFloat() * size.height
                drawLine(axis, Offset(0f, y(0.0)), Offset(size.width, y(0.0)), strokeWidth = 1.dp.toPx())
                val slot = size.width / max(labels.size, 1)
                series.forEachIndexed { s, item ->
                    val color = palette[s % palette.size]
                    if (line) {
                        val path = Path()
                        item.points.forEachIndexed { i, point ->
                            val x = slot * (i + 0.5f)
                            if (i == 0) path.moveTo(x, y(point.value)) else path.lineTo(x, y(point.value))
                        }
                        drawPath(path, color, style = Stroke(2.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
                        if (item.points.size == 1) drawCircle(color, 3.dp.toPx(), Offset(slot * 0.5f, y(item.points[0].value)))
                    } else {
                        val group = slot * 0.7f
                        val width = group / series.size
                        item.points.forEachIndexed { i, point ->
                            val x = slot * i + (slot - group) / 2 + width * s
                            val top = min(y(point.value), y(0.0))
                            drawRoundRect(color, Offset(x + 1f, top), Size(max(width - 2f, 1f), abs(y(point.value) - y(0.0))),
                                CornerRadius(min(FlareSizes.radiusXs.toPx(), width / 2)))
                        }
                    }
                }
            }
            if (labels.isNotEmpty()) Row(Modifier.fillMaxWidth()) {
                labels.forEachIndexed { index, label ->
                    // Long series keep every fourth label so the axis stays legible.
                    Text(if (labels.size > 12 && index % 4 != 0) "" else label, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs,
                        maxLines = 1, textAlign = TextAlign.Center, modifier = Modifier.weight(1f))
                }
            }
        }
        val legend: List<Pair<String, String?>> = when {
            block.chartKind == PluginChartKind.Donut -> block.series.firstOrNull()?.points.orEmpty().map { it.label to it.text }
            block.series.size > 1 -> block.series.map { (it.label ?: "") to null }
            else -> emptyList()
        }
        if (legend.isNotEmpty()) FlowRow(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            legend.forEachIndexed { index, (label, text) ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
                    Box(Modifier.size(8.dp).clip(CircleShape).background(palette[index % palette.size]))
                    Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
                    text?.let { Text(it, color = colors.textPrimary, fontSize = FlareSizes.fontSizeSm) }
                }
            }
        }
    }
}

/**
 * The address of a resolved image the kit draws: what the host fetched or keeps on the device (https:, file:, content:,
 * an absolute path, data:image), never a page, a script or plain http; anything else reads as unavailable.
 */
internal fun pluginImageAddress(url: String): String? {
    val lower = url.trim().lowercase()
    val allowed = listOf("https://", "file://", "content://", "data:image/").any { lower.startsWith(it) } ||
        (lower.startsWith("/") && !lower.startsWith("//"))
    return url.trim().takeIf { allowed }
}

/** Loading and unavailable images retain their aspect ratio and accessible name. */
@Composable
internal fun PluginImageBlockView(block: PluginImageBlock, resolveImage: (suspend (PluginImageSource) -> String?)?) {
    val colors = flareColors()
    val strings = flareStrings()
    var url by remember(block.source) { mutableStateOf<String?>(null) }
    var failed by remember(block.source) { mutableStateOf(false) }
    LaunchedEffect(block.source, resolveImage) {
        val resolve = resolveImage ?: return@LaunchedEffect
        url = runCatching { resolve(block.source) }.getOrNull()?.let(::pluginImageAddress)
        failed = url == null
    }
    val shape = RoundedCornerShape(FlareSizes.radiusMd)
    val unavailable: @Composable () -> Unit = {
        Column(Modifier.fillMaxSize().padding(FlareSizes.spacingSm), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs, Alignment.CenterVertically)) {
            FlareIcon("image", size = FlareSizes.iconSizeMd, tint = colors.textTertiary)
            Text(strings.pluginViewImageUnavailable, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm, textAlign = TextAlign.Center)
        }
    }
    val spinner: @Composable () -> Unit = {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            BusySpinner(FlareSizes.iconSizeMd, colors.primaryText, flareStrings().loading)
        }
    }
    Box(
        Modifier.fillMaxWidth().aspectRatio(block.aspect.ratio).clip(shape).background(colors.bgSecondary)
            .semantics(mergeDescendants = true) { contentDescription = block.alt; role = Role.Image },
    ) {
        val shown = url
        when {
            shown != null -> SubcomposeAsyncImage(model = shown, contentDescription = null, contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(), loading = { spinner() }, error = { unavailable() })
            failed || resolveImage == null -> unavailable()
            else -> spinner()
        }
    }
}

/**
 * A QR code in the kit frame (dark on light whatever the theme), its label above and caption below. Once its expiry has
 * come the code is covered and says so, and a block with a refresh then offers the refresh key, which hands the host the
 * query to run ([onRefresh]). It redraws at the expiry.
 */
@Composable
internal fun PluginQrBlockView(block: PluginQrBlock, onRefresh: ((PluginQrRefresh) -> Unit)?, disabled: Boolean) {
    val colors = flareColors()
    val strings = flareStrings()
    // `expiresAtMs` is the server's clock, so now is the server's too (spec/server-clock-vectors.json).
    var now by remember(block) { mutableLongStateOf(FlareServerClock.nowMs()) }
    LaunchedEffect(block) {
        val wait = block.refreshDelay(FlareServerClock.nowMs()) ?: return@LaunchedEffect
        delay(wait)
        now = FlareServerClock.nowMs()
    }
    val symbol = remember(block.value) { block.value.takeIf { it.isNotEmpty() }?.let(QrEncoder::encodeText) }
    val expired = block.expired(now)
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
        block.label?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.SemiBold) }
        Box(Modifier.widthIn(max = 200.dp)) {
            FlareQrFrame(symbol = symbol, label = block.label ?: strings.qrCode)
            if (expired) Box(
                Modifier.matchParentSize().clip(RoundedCornerShape(FlareSizes.radiusLg)).background(colors.bgPrimary.copy(alpha = 0.92f))
                    .padding(FlareSizes.spacingSm),
                contentAlignment = Alignment.Center,
            ) {
                Text(strings.pluginViewQrExpired, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium,
                    textAlign = TextAlign.Center)
            }
        }
        block.caption?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm, textAlign = TextAlign.Center) }
        // Refresh is offered once the code has expired, as in every kit.
        val refresh = block.refresh
        if (expired && refresh != null && onRefresh != null) {
            Button(label = strings.pluginViewQrRefresh, variant = FlareButtonVariant.Primary,
                size = FlareControlSize.Sm, disabled = disabled, icon = "refresh", onClick = { onRefresh(refresh) })
        }
    }
}

/** The ink of a hero's value. */
@Composable
internal fun pluginHeroColor(tone: PluginHeroTone): Color {
    val colors = flareColors()
    return when (tone) {
        PluginHeroTone.Neutral -> colors.textPrimary
        PluginHeroTone.Positive -> colors.successText
        PluginHeroTone.Warning -> colors.warningText
        // R10: the lead amount is never brand purple.
        PluginHeroTone.Brand -> colors.textPrimary
    }
}

/** The test tag of a maskable hero's eye toggle (rules.heroMask). */
internal const val PLUGIN_HERO_MASK_TAG = "flare-plugin-hero-mask"

/** The lead figure of a page: the label, the value large, the subtitle and up to 3 keys it owns, the first primary. */
@Composable
internal fun PluginHeroBlockView(block: PluginHeroBlock, busyActionId: String?, disabled: Boolean, onAction: ((PluginViewAction) -> Unit)?) {
    val colors = flareColors()
    val strings = flareStrings()
    val locale = flareLocale()
    // A maskable hero starts shown; the eye hides it for this view only.
    var hidden by remember(block) { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
        if (!block.label.isNullOrEmpty() || block.maskable) Row(verticalAlignment = Alignment.CenterVertically) {
            block.label?.takeIf { it.isNotEmpty() }?.let {
                Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, modifier = Modifier.weight(1f, fill = false))
            }
            if (block.maskable) {
                // R10: the eye is a toggle (pressed while the balance is hidden), as the account view's.
                Box(Modifier.testTag(PLUGIN_HERO_MASK_TAG)) {
                    FlareIconControl(label = if (hidden) strings.accountShowBalance else strings.accountHideBalance, onClick = { hidden = !hidden }, checked = hidden) {
                        FlareIcon(if (hidden) "eye-off" else "eye", size = FlareSizes.iconSizeMd, tint = colors.textSecondary)
                    }
                }
            }
        }
        val shown = PluginFormatRules.text(block.value, block.format, strings)
        Text(
            if (block.maskable && hidden) PluginViewFormat.MASKED_VALUE else shown,
            color = pluginHeroColor(block.tone),
            // R10: component.amountHeroFontSize 32/700, tabular for an amount; hidden reads "balance hidden".
            fontSize = FlareSizes.componentAmountHeroFontSize.value.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.semantics {
                // R11: an amount reads its currency's name, never the bare symbol.
                contentDescription = if (block.maskable && hidden) strings.accountBalanceHidden
                else listOfNotNull(block.label, if (block.amount) FlareCurrencyFormat.spokenAmount(shown, locale) else shown).joinToString(" ")
            },
            style = if (block.amount) androidx.compose.ui.text.TextStyle(fontFeatureSettings = "tnum") else androidx.compose.ui.text.TextStyle.Default,
        )
        block.subtitle?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm) }
        if (block.actions.isNotEmpty()) Row(Modifier.fillMaxWidth().padding(top = FlareSizes.spacingXs), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
            block.actions.forEachIndexed { index, action ->
                Box(Modifier.weight(1f)) {
                    Button(
                        label = action.label,
                        variant = when {
                            action.style == PluginActionStyle.Danger -> FlareButtonVariant.Danger
                            index == 0 -> FlareButtonVariant.Primary
                            else -> FlareButtonVariant.Secondary
                        },
                        size = FlareControlSize.Sm, loading = busyActionId == action.id,
                        disabled = (disabled && busyActionId != action.id) || onAction == null, block = true,
                        onClick = { onAction?.invoke(action) },
                    )
                }
            }
        }
    }
}

/** The words of a step's state, said with its label. */
internal fun pluginStepWords(state: PluginStepState, strings: FlareStrings): String = when (state) {
    PluginStepState.Pending -> strings.pluginViewStepPending
    PluginStepState.Current -> strings.pluginViewStepCurrent
    PluginStepState.Done -> strings.pluginViewStepDone
    PluginStepState.Failed -> strings.pluginViewStepFailed
}

/** §12.5: what a step reads — "第 N 步，共 M 步", then its label and state. */
internal fun pluginStepSpoken(step: PluginStep, index: Int, count: Int, strings: FlareStrings): String =
    strings.pluginViewStepPosition.replace("{index}", (index + 1).toString()).replace("{count}", count.toString()) +
        ", ${step.label}, ${pluginStepWords(step.state, strings)}"

/**
 * Steps in a row: a 20 marker per step (done: a check, failed: a cross, current: the brand ring round its number,
 * pending: an outline round its number — §12.5, Vue) joined by a line, the label under each; each says its state.
 */
@Composable
internal fun PluginStepsBlockView(block: PluginStepsBlock) {
    val colors = flareColors()
    val strings = flareStrings()
    // §12.5: each step reads its place in the row ("step N of M" through the platform's collection words) and its state.
    Row(
        Modifier.fillMaxWidth().semantics { collectionInfo = CollectionInfo(rowCount = 1, columnCount = block.items.size) },
        verticalAlignment = Alignment.Top,
    ) {
        block.items.forEachIndexed { index, step ->
            Column(
                Modifier.weight(1f).semantics(mergeDescendants = true) {
                    contentDescription = pluginStepSpoken(step, index, block.items.size, strings)
                    collectionItemInfo = CollectionItemInfo(rowIndex = 0, rowSpan = 1, columnIndex = index, columnSpan = 1)
                },
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
            ) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    val before = if (index > 0) block.items[index - 1].state == PluginStepState.Done else null
                    val after = if (index < block.items.lastIndex) step.state == PluginStepState.Done else null
                    Box(Modifier.weight(1f).height(2.dp).background(when (before) { null -> Color.Transparent; true -> colors.primary; false -> colors.borderSecondary }))
                    PluginStepMarker(step.state, index + 1)
                    Box(Modifier.weight(1f).height(2.dp).background(when (after) { null -> Color.Transparent; true -> colors.primary; false -> colors.borderSecondary }))
                }
                Text(
                    step.label, fontSize = FlareSizes.fontSizeSm, textAlign = TextAlign.Center,
                    fontWeight = if (step.state == PluginStepState.Current) FontWeight.Medium else FontWeight.Normal,
                    color = when (step.state) {
                        PluginStepState.Current -> colors.textPrimary
                        PluginStepState.Failed -> colors.errorText
                        else -> colors.textSecondary
                    },
                )
            }
        }
    }
}

@Composable
private fun PluginStepMarker(state: PluginStepState, number: Int) {
    val colors = flareColors()
    val side = 20.dp
    when (state) {
        PluginStepState.Done -> Box(Modifier.size(side).clip(CircleShape).background(colors.primary), contentAlignment = Alignment.Center) {
            FlareIcon("check", size = 12.dp, tint = Color.White)
        }
        PluginStepState.Current -> PluginStepNumber(number, colors.primary, colors.primaryText)
        PluginStepState.Failed -> Box(Modifier.size(side).clip(CircleShape).background(colors.error), contentAlignment = Alignment.Center) {
            FlareIcon("close", size = 11.dp, tint = Color.White)
        }
        PluginStepState.Pending -> PluginStepNumber(number, colors.borderSecondary, colors.textTertiary)
    }
}

/** A step's number in a 2-wide ring on the page colour (Vue `.flare-plugin-steps__marker`). */
@Composable
private fun PluginStepNumber(number: Int, ring: Color, ink: Color) {
    Box(Modifier.size(20.dp).clip(CircleShape).background(flareColors().bgPrimary).border(2.dp, ring, CircleShape), contentAlignment = Alignment.Center) {
        Text(number.toString(), color = ink, fontSize = FlareSizes.fontSizeXs)
    }
}

/** A banner: the kit status banner in its tone, with the action it owns as the banner's key. */
@Composable
internal fun PluginBannerBlockView(block: PluginBannerBlock, disabled: Boolean, onAction: ((PluginViewAction) -> Unit)?) {
    val action = block.action?.takeIf { onAction != null && !disabled }
    StatusBanner(text = block.text, tone = block.tone.status, actionText = action?.label,
        onAction = action?.let { owned -> { onAction?.invoke(owned); Unit } })
}

/**
 * A timeline: a dot and a line per item, its time (as the time blocks write it), title, detail and status badge; the
 * empty text when it has no item.
 */
@Composable
internal fun PluginTimelineBlockView(block: PluginTimelineBlock) {
    val colors = flareColors()
    val strings = flareStrings()
    if (block.items.isEmpty()) {
        // R8: an empty data block is the compact empty state.
        EmptyState(title = block.emptyText?.takeIf { it.isNotEmpty() } ?: strings.pluginViewEmpty, icon = "clock", compact = true)
        return
    }
    // The server's clock, like every other plugin time (spec/server-clock-vectors.json).
    val now = remember(block) { FlareServerClock.nowMs() }
    Column(Modifier.fillMaxWidth()) {
        block.items.forEachIndexed { index, item ->
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                Column(Modifier.width(8.dp).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally) {
                    Box(Modifier.padding(top = 6.dp).size(8.dp).clip(CircleShape).background(if (index == 0) colors.primary else colors.borderHover))
                    if (index < block.items.lastIndex) Box(Modifier.width(1.dp).weight(1f).background(colors.borderSecondary))
                }
                Column(
                    Modifier.weight(1f).padding(bottom = if (index < block.items.lastIndex) FlareSizes.spacingMd else 0.dp)
                        .semantics(mergeDescendants = true) {},
                    verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                        Text(item.title, color = colors.textPrimary, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
                        item.status?.let { PluginBadgeTag(it) }
                    }
                    item.detail?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm) }
                    Text(PluginViewFormat.dateTime(item.atMs, now, strings, null), color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs)
                }
            }
        }
    }
}
