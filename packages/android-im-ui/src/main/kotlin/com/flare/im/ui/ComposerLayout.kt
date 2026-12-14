package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.constrainHeight

/** All three widths are pixels. The current line count and the editor's allocated width never enter this test. */
internal fun composerNeedsTwoRows(
    intrinsicWidth: Float,
    containerWidth: Int,
    buttonWidth: Int,
    hasLineBreak: Boolean,
): Boolean = hasLineBreak || intrinsicWidth > containerWidth - buttonWidth

internal enum class ComposerFocus { None, Pointer, Keyboard }

internal class ComposerEditorMetrics {
    var intrinsicWidth by mutableFloatStateOf(0f)
    var focus by mutableStateOf(ComposerFocus.None)
}

internal data class ComposerEdge(val color: Color, val width: Dp)

internal fun composerEdge(focus: ComposerFocus, colors: FlareColors): ComposerEdge {
    val hairline = FlareSizes.componentFocusRingWidth / 2
    return when (focus) {
        ComposerFocus.None -> ComposerEdge(colors.borderPrimary, hairline)
        ComposerFocus.Pointer -> ComposerEdge(colors.borderHover, hairline)
        ComposerFocus.Keyboard -> ComposerEdge(colors.primary, FlareSizes.componentFocusRingWidth)
    }
}

/**
 * Compose the editor in one fixed slot. Only its constraints and the positions of the two children
 * change when a draft grows, the window resizes, or an optional tool appears. Phones keep expand
 * beside the editor and distribute the other keys across a second row.
 */
@Composable
internal fun ComposerInputLayout(
    compact: Boolean,
    metrics: ComposerEditorMetrics,
    hasLineBreak: Boolean,
    editor: @Composable () -> Unit,
    expand: @Composable () -> Unit,
    tools: @Composable () -> Unit,
) {
    val inset = FlareSizes.spacingMd
    val gap = FlareSizes.spacingLg
    val padding = if (compact) {
        Modifier.padding(start = FlareSizes.spacing2xs, end = FlareSizes.spacing2xs, top = FlareSizes.spacingXs)
    } else {
        Modifier.padding(start = inset + gap, end = inset, top = FlareSizes.spacingSm, bottom = FlareSizes.spacingSm)
    }
    Layout(
        modifier = Modifier.fillMaxWidth().then(padding),
        content = {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier.weight(1f).then(if (compact) Modifier.padding(start = 9.dp, top = 10.dp, bottom = 10.dp) else Modifier),
                ) { editor() }
                if (compact) Box(Modifier.align(Alignment.Top)) { expand() }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                if (!compact) expand()
                tools()
            }
        },
    ) { children, constraints ->
        val width = constraints.maxWidth
        val keys = children.last().measure(constraints.copy(minWidth = 0, minHeight = 0))
        val space = if (compact) 0 else gap.roundToPx()
        val stacked = compact || composerNeedsTwoRows(metrics.intrinsicWidth, width, keys.width + space, hasLineBreak)
        val editorWidth = (width - space - if (stacked) 0 else keys.width).coerceAtLeast(0)
        val reserved = if (stacked) keys.height else 0
        val available = (constraints.maxHeight - reserved).coerceAtLeast(0)
        val field = children.first().measure(
            constraints.copy(minWidth = editorWidth, maxWidth = editorWidth, minHeight = 0, maxHeight = available),
        )
        val minimum = FlareSizes.touchTargetMin.roundToPx()
        val rowHeight = maxOf(field.height, minimum, if (stacked) 0 else keys.height).coerceAtMost(available)
        val height = constraints.constrainHeight(rowHeight + reserved)
        layout(width, height) {
            field.placeRelative(0, (rowHeight - field.height) / 2)
            val keyY = if (stacked) rowHeight else (rowHeight - keys.height) / 2
            keys.placeRelative(width - keys.width, keyY)
        }
    }
}
