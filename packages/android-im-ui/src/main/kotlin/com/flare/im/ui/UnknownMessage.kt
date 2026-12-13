package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.sp

/** What to show for a message this client cannot render. Spec: Message/UnknownMessage. */
data class FlareUnknownMessagePresentation(
    /** Human title: the host's label, else the generic "unsupported type" wording. */
    val title: String,
    /** Human body: the sender's fallback text, else the generic hint. */
    val body: String,
    /** Raw content type for the diagnostic row; empty means render no diagnostic. */
    val diagnostic: String,
    /** True when [body] is the sender's real fallback rather than the generic hint. */
    val hasSummary: Boolean,
)

/**
 * Deterministic and side-effect free, so the four platforms cannot drift on
 * which string wins. The raw type token is never promoted to the body: a reader
 * who sees only `[plugin.poll.v2]` learns nothing and it reads as a rendering bug.
 */
fun unknownMessagePresentation(
    contentType: String? = null,
    label: String? = null,
    summary: String? = null,
    hint: String,
    unsupportedText: String,
): FlareUnknownMessagePresentation {
    val cleanLabel = label.orEmpty().trim()
    val cleanSummary = summary.orEmpty().trim()
    return FlareUnknownMessagePresentation(
        title = cleanLabel.ifEmpty { unsupportedText.trim() },
        body = cleanSummary.ifEmpty { hint.trim() },
        diagnostic = contentType.orEmpty().trim(),
        hasSummary = cleanSummary.isNotEmpty(),
    )
}

/** Only offer a labelled action that the host can handle. */
internal fun unknownMessageAction(actionText: String, onAction: (() -> Unit)?): (() -> Unit)? =
    onAction?.takeIf { actionText.isNotBlank() }

/** Body for a message whose content type this client cannot render. */
@Suppress("NAME_SHADOWING")
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun UnknownMessage(
    contentType: String? = null,
    label: String? = null,
    summary: String? = null,
    isSelf: Boolean = false,
    actionText: String = "",
    onAction: (() -> Unit)? = null,
    hint: String? = null,
    unsupportedText: String? = null,
    diagnosticLabel: String? = null,
) {
    val strings = flareStrings()
    val hint = hint ?: strings.unknownMessageHint
    val unsupportedText = unsupportedText ?: strings.unknownMessageUnsupported
    val diagnosticLabel = diagnosticLabel ?: strings.unknownMessageDiagnostic
    val colors = flareColors()
    val p = unknownMessagePresentation(contentType, label, summary, hint, unsupportedText)
    val secondary = if (isSelf) Color.Unspecified else colors.textSecondary
    val tertiary = if (isSelf) Color.Unspecified else colors.textTertiary

    Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs),
        ) {
            FlareIcon("info", size = FlareSizes.iconSizeSm, tint = secondary.takeIf { it != Color.Unspecified })
            Text(
                p.title,
                color = secondary,
                fontSize = FlareSizes.fontSizeMd.value.sp,
                fontWeight = FontWeight.SemiBold,
            )
        }
        Text(
            p.body,
            color = if (isSelf) Color.Unspecified else colors.textPrimary,
            fontSize = FlareSizes.fontSizeLg.value.sp,
        )
        if (p.diagnostic.isNotEmpty()) {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
                Text(diagnosticLabel, color = tertiary, fontSize = FlareSizes.fontSizeSm.value.sp)
                Text(
                    p.diagnostic,
                    color = tertiary,
                    style = TextStyle(
                        fontSize = FlareSizes.fontSizeSm.value.sp,
                        fontFamily = FontFamily.Monospace,
                        textDirection = TextDirection.Ltr,
                    ),
                )
            }
        }
        unknownMessageAction(actionText, onAction)?.let { action ->
            Box(Modifier.padding(top = FlareSizes.spacing3xs)) {
                Button(
                    label = actionText,
                    variant = FlareButtonVariant.Secondary,
                    size = FlareControlSize.Sm,
                    maintainTouchTarget = true,
                    onClick = action,
                )
            }
        }
    }
}
