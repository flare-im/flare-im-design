package com.flare.im.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign

/** Empty-state tone — `normal` (default look) or `error` (danger-colored icon; the title keeps the body color, as in Vue). */
enum class FlareEmptyStateTone { Normal, Error }

/**
 * Empty-state placeholder — icon + title + description + optional action, for
 * empty conversations / search / contacts. Spec: General/EmptyState
 * (`EmptyState`). [compact] is the in-block empty state of a plugin page (R8 of docs/plugin-experience.md): icon 32,
 * title 14/600, description 13, less padding.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun EmptyState(
    title: String,
    description: String? = null,
    actionText: String? = null,
    /** A semantic icon name from the registry (`docs/ICON-LIBRARY.md`), not a platform glyph. */
    icon: String = "folder",
    onAction: (() -> Unit)? = null,
    loading: Boolean = false,
    onTap: (() -> Unit)? = null,
    iconContent: (@Composable () -> Unit)? = null,
    tone: FlareEmptyStateTone = FlareEmptyStateTone.Normal,
    /**
     * Host controls under the text — what to do about the screen being empty. The kit owns the row
     * (centred, wrapping, one gap); the host owns the controls. [actionText] stays the one-button
     * shorthand, and both may be given.
     */
    actions: (@Composable () -> Unit)? = null,
    compact: Boolean = false,
    /** Give a newly entered error page a heading before its actions. Leave off for inline states. */
    focusTitle: Boolean = false,
) {
    val colors = flareColors()
    val iconSize = if (compact) FlareSizes.iconSizeXl else FlareSizes.componentEmptyStateIconSize
    val isError = tone == FlareEmptyStateTone.Error
    val accentColor = if (isError) colors.error else colors.primary
    Column(
        Modifier.widthIn(max = FlareSizes.componentSheetWidth).fillMaxWidth()
            .then(if (onTap != null) Modifier.clickable { onTap() } else Modifier)
            .padding(horizontal = if (compact) FlareSizes.spacingLg else FlareSizes.spacingXl,
                vertical = if (compact) FlareSizes.spacingLg else FlareSizes.spacing2xl),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Box(if (focusTitle) Modifier.clearAndSetSemantics {} else Modifier) {
            when {
                loading -> BusySpinner(iconSize, accentColor, flareStrings().loading)
                iconContent != null -> iconContent()
                else -> FlareIcon(name = icon, size = iconSize, tint = accentColor)
            }
        }
        Spacer(Modifier.height(if (compact) FlareSizes.spacingSm else FlareSizes.spacingMd))
        val heading = if (focusTitle) {
            val focus = remember { FocusRequester() }
            LaunchedEffect(Unit) { focus.requestFocus() }
            Modifier.focusRequester(focus).focusable().semantics {
                heading()
                liveRegion = LiveRegionMode.Assertive
            }
        } else Modifier
        Text(title, modifier = heading, color = colors.textPrimary,
            fontSize = if (compact) FlareSizes.fontSizeLg else FlareTextRoles.StateTitle.fontSize,
            lineHeight = if (compact) FlareSizes.fontSizeLg * 1.48f else FlareTextRoles.StateTitle.fontSize * FlareTextRoles.StateTitle.lineHeight,
            fontWeight = if (compact) androidx.compose.ui.text.font.FontWeight.SemiBold else FlareTextRoles.StateTitle.fontWeight, textAlign = TextAlign.Center)
        if (description != null) {
            Spacer(Modifier.height(FlareSizes.spacingSm))
            val font = if (compact) FlareSizes.fontSizeMd else FlareSizes.fontSizeLg
            Text(description, color = colors.textSecondary, fontSize = font, lineHeight = font * 1.65f, textAlign = TextAlign.Center)
        }
        if (actionText != null) {
            Spacer(Modifier.height(if (compact) FlareSizes.spacingMd else FlareSizes.spacingLg))
            if (compact) Button(
                label = actionText, variant = FlareButtonVariant.Ghost, size = FlareControlSize.Sm,
                maintainTouchTarget = true, onClick = onAction,
            ) else EmptyStateAction(actionText, onAction)
        }
        if (actions != null) {
            Spacer(Modifier.height(if (compact) FlareSizes.spacingMd else FlareSizes.spacingLg))
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm, Alignment.CenterHorizontally),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) { actions() }
        }
    }
}
