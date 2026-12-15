package com.flare.im.ui

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.height
import androidx.compose.material.icons.outlined.*
import androidx.compose.material.icons.automirrored.outlined.FormatListBulleted
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@Composable
internal fun ComposerFormatting(
    compact: Boolean,
    disabled: Boolean,
    text: String,
    selection: Pair<Int, Int>,
    maxLength: Int?,
    offerImage: Boolean,
    onImage: (() -> Unit)?,
    disabledReason: String?,
    onEdit: (String, Int, Int) -> Unit,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val keyHeight = if (compact) FlareSizes.touchTargetMin else FlareSizes.controlHeightSm
    val keyWidth = if (compact) FlareSizes.touchTargetMin else FlareSizes.controlHeightSm + FlareSizes.spacingXs
    val inset = if (compact) FlareSizes.spacing2xs else 0.dp
    var headingOpen by remember { mutableStateOf(false) }
    val imageBlocked by rememberUpdatedState(disabled || disabledReason != null || !offerImage)
    Row(
        Modifier.fillMaxWidth().height(keyHeight).horizontalScroll(rememberScrollState()).padding(horizontal = inset)
            .semantics { contentDescription = strings.composerFormatToolbar },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val (start, end) = selection
        fun applyEdit(edit: ComposerMarkdownEdit) {
            val next = composerTextWithinLimit(edit.text, maxLength)
            onEdit(next, edit.selectionStart.coerceAtMost(next.length), edit.selectionEnd.coerceAtMost(next.length))
        }
        fun wrap(before: String, after: String, sample: String) = applyEdit(composerWrapSelection(text, start, end, before, after, sample))
        fun prefix(marker: String) = applyEdit(composerPrefixLine(text, start, end, marker))
        @Composable fun key(icon: ImageVector, label: String, active: Boolean = false, reason: String? = null, onClick: () -> Unit) {
            val enabled = !disabled && reason == null
            IconButton(onClick = onClick, enabled = enabled, modifier = Modifier.size(keyWidth, keyHeight).composerDisabledReason(reason)) {
                val tint = when {
                    !enabled -> colors.textDisabled
                    active -> colors.primaryText
                    else -> colors.textSecondary
                }
                Icon(icon, label, Modifier.size(controlIconSize(compact, FlareSizes.iconSizeXs)), tint = tint)
            }
        }
        // 文本样式: on touch the levels open in place as keys of their own (Vue coarse pointer); 正文 changes nothing.
        key(Icons.Outlined.Title, strings.composerFormatTextStyle, active = headingOpen) { headingOpen = !headingOpen }
        if (headingOpen) (0..6).forEach { level ->
            val name = if (level == 0) strings.composerFormatParagraph else strings.composerFormatHeadingNumbered.replace("{level}", "$level")
            TextButton(
                onClick = { headingOpen = false; if (level > 0) prefix("#".repeat(level) + " ") },
                enabled = !disabled,
                modifier = Modifier.height(keyHeight).semantics { contentDescription = name },
            ) { Text(if (level == 0) "P" else "H$level", color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm) }
        } else {
            key(Icons.Outlined.FormatBold, strings.composerFormatBold) { wrap("**", "**", strings.composerSampleBold) }
            key(Icons.Outlined.FormatStrikethrough, strings.composerFormatStrike) { wrap("~~", "~~", strings.composerSampleStrike) }
            key(Icons.Outlined.FormatItalic, strings.composerFormatItalic) { wrap("*", "*", strings.composerSampleItalic) }
            key(Icons.Outlined.FormatUnderlined, strings.composerFormatUnderline) { wrap("<u>", "</u>", strings.composerSampleUnderline) }
            key(Icons.Outlined.FormatListNumbered, strings.composerFormatOrdered) { prefix("1. ") }
            key(Icons.AutoMirrored.Outlined.FormatListBulleted, strings.composerFormatBullet) { prefix("- ") }
            key(Icons.Outlined.FormatQuote, strings.composerFormatQuote) { prefix("> ") }
            key(Icons.Outlined.Link, strings.composerFormatLink) { wrap("[", "](https://)", strings.composerSampleLink) }
            if (offerImage) key(
                flareIconVector("image"), strings.composerFormatImage, reason = disabledReason.takeIf { onImage != null },
            ) {
                if (onImage == null) wrap("![", "](https://)", strings.composerSampleImage)
                else if (!imageBlocked) onImage()
            }
            key(Icons.Outlined.Code, strings.composerFormatInlineCode) { wrap("`", "`", strings.composerSampleCode) }
            key(Icons.Outlined.DataObject, strings.composerFormatCodeBlock) { wrap("```\n", "\n```", strings.composerSampleCode) }
            key(Icons.Outlined.HorizontalRule, strings.composerFormatDivider) { applyEdit(composerInsertAtSelection(text, start, end, "\n---\n")) }
        }
    }
    HorizontalDivider(color = colors.borderPrimary)
}
