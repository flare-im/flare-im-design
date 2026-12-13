package com.flare.im.ui

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.FormatBold
import androidx.compose.material.icons.rounded.FormatItalic
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics

private val markdownDefaults = FlareStrings()

data class FlareRichMarkdownLabels(
    val bold: String = markdownDefaults.composerFormatBold,
    val italic: String = markdownDefaults.composerFormatItalic,
    val code: String = markdownDefaults.composerFormatCode,
    val list: String = markdownDefaults.composerFormatBullet,
    val link: String = markdownDefaults.composerFormatLink,
)

internal fun richMarkdownLabels(strings: FlareStrings) = FlareRichMarkdownLabels(
    bold = strings.composerFormatBold, italic = strings.composerFormatItalic, code = strings.composerFormatCode,
    list = strings.composerFormatBullet, link = strings.composerFormatLink,
)

/**
 * The rich (RichDoc/Markdown) text field with a formatting bar, optional live
 * preview, and length limit. Spec: Composer/RichMarkdownInput
 * (`RichMarkdownInput`). Used inside [Composer].
 */
@Composable
fun RichMarkdownInput(
    value: String,
    onValueChange: (String) -> Unit,
    disabled: Boolean = false,
    formattingPreview: Boolean = false,
    showFormatBar: Boolean = true,
    maxLength: Int? = null,
    placeholder: String = "",
    labels: FlareRichMarkdownLabels = richMarkdownLabels(flareStrings()),
) {
    val colors = flareColors()
    Column(Modifier.fillMaxWidth()) {
        if (showFormatBar && !disabled) {
            val title = flareStrings().composerFormatToolbar
            Row(Modifier.horizontalScroll(rememberScrollState()).semantics { contentDescription = title }) {
                CompositionLocalProvider(LocalContentColor provides colors.textSecondary) {
                    MarkdownTool(Icons.Rounded.FormatBold, labels.bold, markdownEdit(value, "**", "**", maxLength), onValueChange)
                    MarkdownTool(Icons.Rounded.FormatItalic, labels.italic, markdownEdit(value, "*", "*", maxLength), onValueChange)
                    MarkdownTool(Icons.Rounded.Code, labels.code, markdownEdit(value, "`", "`", maxLength), onValueChange)
                    MarkdownTool(Icons.AutoMirrored.Rounded.FormatListBulleted, labels.list, markdownEdit(value, "", "\n- ", maxLength), onValueChange)
                    MarkdownTool(Icons.Rounded.Link, labels.link, markdownEdit(value, "[", "](url)", maxLength), onValueChange)
                }
            }
        }
        Input(
            value = value, onValueChange = onValueChange, disabled = disabled,
            placeholder = placeholder, multiline = true, maxLength = maxLength,
        )
        if (formattingPreview && value.isNotBlank()) {
            HorizontalDivider(color = colors.borderSecondary)
            MarkdownPreview(content = value)
        }
    }
}

@Composable
private fun MarkdownTool(icon: ImageVector, label: String, edit: String?, onChange: (String) -> Unit) {
    FlareIconControl(label = label, enabled = edit != null, onClick = { edit?.let(onChange) }) {
        // The control already announces the label.
        Box(Modifier.clearAndSetSemantics {}) { Icon(icon, label) }
    }
}

/** Formatting must fit as a whole. Truncating a wrapper can delete the end of the existing draft. */
internal fun markdownEdit(value: String, before: String, after: String, maxLength: Int?): String? =
    if (maxLength != null && value.length + before.length + after.length > maxLength) null else before + value + after
