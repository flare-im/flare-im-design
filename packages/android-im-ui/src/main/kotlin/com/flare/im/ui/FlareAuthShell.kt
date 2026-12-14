package com.flare.im.ui

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.layout.LastBaseline
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * The host supplies copy, field order and actions. The shell owns the safe area, keyboard scroll,
 * brand panel and the outlined treatment of its fields. Place each FormField directly in [content].
 * [notice] follows the task heading and [feedback] follows the fields, before the [submit] action.
 */
@Composable
fun FlareAuthShell(
    product: String,
    title: String,
    subtitle: String,
    modifier: Modifier = Modifier,
    tagline: String? = null,
    headline: String? = null,
    description: String? = null,
    backLabel: String? = null,
    onBack: (() -> Unit)? = null,
    eyebrow: String? = null,
    footer: String? = null,
    registering: Boolean = false,
    notice: (@Composable () -> Unit)? = null,
    feedback: (@Composable () -> Unit)? = null,
    submit: (@Composable () -> Unit)? = null,
    switchAction: (@Composable () -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    AuthWindow(modifier, registering, product, tagline, headline, description) { layout ->
        if (!layout.wide) {
            BrandLockup(product, tagline, wide = false)
            Spacer(Modifier.height(layout.logoGap))
        }
        if (backLabel != null && onBack != null) {
            Button(backLabel, icon = "back", appearance = FlareButtonAppearance.Text, onClick = onBack)
        }
        AuthHeading(eyebrow, title, subtitle)
        if (notice != null) {
            Spacer(Modifier.height(18.dp))
            Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) { notice() }
        }
        Spacer(Modifier.height(layout.formGap))
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(layout.fieldGap), content = content)
        if (feedback != null) AuthFeedback(feedback)
        if (submit != null) {
            Spacer(Modifier.height(layout.submitGap))
            submit()
        }
        if (switchAction != null || footer != null) Spacer(Modifier.height(layout.footerGap))
        switchAction?.invoke()
        if (footer != null) {
            Text(footer, color = flareColors().textSecondary, fontSize = FlareSizes.fontSizeXl,
                modifier = Modifier.align(Alignment.CenterHorizontally))
        }
    }
}

@Composable
private fun AuthWindow(
    modifier: Modifier,
    registering: Boolean,
    product: String,
    tagline: String?,
    headline: String?,
    description: String?,
    form: @Composable ColumnScope.(AuthLayout) -> Unit,
) {
    // FlareScreen consumes safeDrawing, including the IME. Keep the form at one call site
    // while the optional brand column appears and disappears, so resize preserves focus.
    FlareScreen(scroll = false) {
        BoxWithConstraints(modifier.fillMaxSize()) {
            val scale = LocalDensity.current.fontScale
            val layout = remember(maxWidth, maxHeight, scale, registering) {
                AuthLayout(maxWidth, maxHeight, scale, registering)
            }
            CompositionLocalProvider(LocalAuthLayout provides layout) {
                Row(Modifier.fillMaxSize()) {
                    if (layout.wide) {
                        BrandPanel(product, tagline, headline, description, layout, Modifier.weight(.44f).fillMaxHeight())
                    }
                    FormPanel(layout, Modifier.weight(.56f).fillMaxHeight()) {
                        form(layout)
                    }
                }
            }
        }
    }
}

@Composable
private fun FormPanel(layout: AuthLayout, modifier: Modifier, content: @Composable ColumnScope.() -> Unit) {
    val scroll = rememberScrollState()
    LaunchedEffect(layout.registering) { scroll.scrollTo(0) }
    Box(
        modifier.verticalScroll(scroll).heightIn(min = layout.height)
            .padding(start = layout.side, top = layout.top, end = layout.side, bottom = layout.bottom),
        contentAlignment = if (layout.centered) Alignment.Center else Alignment.TopCenter,
    ) {
        Column(Modifier.widthIn(max = FlareSizes.authFormMaxWidth).fillMaxWidth(), content = content)
    }
}

@Composable
private fun AuthHeading(eyebrow: String?, title: String, subtitle: String) {
    val colors = flareColors()
    val titleLine = 35.sp
    if (!eyebrow.isNullOrBlank()) Text(eyebrow, color = colors.primaryText, fontSize = FlareSizes.fontSizeSm)
    Text(
        title, modifier = Modifier.headingHeight(titleLine).semantics { heading() }, color = colors.textPrimary,
        fontSize = FlareSizes.fontSizeAuthTitle, lineHeight = titleLine, fontWeight = FontWeight.Bold, letterSpacing = (-.98).sp,
    )
    Text(
        subtitle, modifier = Modifier.padding(top = FlareSizes.spacingSm), color = colors.textSecondary,
        fontSize = FlareSizes.fontSize2xl, lineHeight = 24.sp, letterSpacing = 0.sp,
    )
}

// Compose leaves the first and last line at the fallback font's natural height. Center
// their extra leading without clipping glyphs or limiting the number of wrapped lines.
private fun Modifier.headingHeight(lineHeight: TextUnit) = layout { measurable, constraints ->
    val text = measurable.measure(constraints)
    val wrapped = text[LastBaseline] - text[FirstBaseline]
    val height = constraints.constrainHeight(wrapped + lineHeight.roundToPx())
    layout(text.width, height) { text.placeRelative(0, (height - text.height) / 2) }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun AuthFeedback(content: @Composable () -> Unit) {
    val requester = remember { BringIntoViewRequester() }
    Spacer(Modifier.height(FlareSizes.spacingLg))
    Box(Modifier.bringIntoViewRequester(requester)) { content() }
    LaunchedEffect(requester) {
        withFrameNanos { }
        requester.bringIntoView()
    }
}

/** The switch between tasks wraps to a second line at large font sizes without shrinking the action. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun AuthFooter(prompt: String, action: String, disabled: Boolean = false, onClick: () -> Unit) {
    FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
        Text(prompt, modifier = Modifier.align(Alignment.CenterVertically), color = flareColors().textSecondary,
            fontSize = FlareSizes.fontSizeXl, letterSpacing = 0.sp)
        Button(action, variant = FlareButtonVariant.Text, appearance = FlareButtonAppearance.Text,
            disabled = disabled, onClick = onClick)
    }
}

@Composable
private fun BrandPanel(
    product: String, tagline: String?, headline: String?, description: String?, layout: AuthLayout, modifier: Modifier,
) {
    val side = (layout.width * .04f).coerceIn(28.dp, 80.dp)
    val top = (layout.height * .052f).coerceIn(24.dp, 60.dp)
    val bottom = if (layout.artwork) top else 0.dp
    Column(
        modifier.background(flareColors().authHero).clipToBounds().verticalScroll(rememberScrollState())
            .padding(start = side, top = top, end = side, bottom = bottom),
    ) {
        BrandLockup(product, tagline, wide = true)
        if (layout.story) {
            val remaining = layout.height - top - bottom - FlareSizes.authBrandLogoSize
            Box(Modifier.fillMaxWidth().heightIn(min = remaining.coerceAtLeast(0.dp)), contentAlignment = Alignment.Center) {
                BrandStory(headline, description, layout)
            }
        }
    }
}

@Composable
private fun BrandStory(headline: String?, description: String?, layout: AuthLayout) {
    val colors = flareColors()
    Column(Modifier.widthIn(max = 480.dp).fillMaxWidth()) {
        if (!headline.isNullOrBlank()) {
            val lines = headline.split('\n', limit = 2)
            val headlineLine = 47.sp
            Text(
                buildAnnotatedString {
                    append(lines.first())
                    if (lines.size > 1) withStyle(SpanStyle(color = colors.primaryText)) { append("\n" + lines.last()) }
                },
                color = colors.textPrimary, fontSize = FlareSizes.fontSizeAuthHeadline, fontWeight = FontWeight.Bold,
                modifier = Modifier.headingHeight(headlineLine), lineHeight = headlineLine, letterSpacing = (-1.44).sp,
            )
        }
        if (!description.isNullOrBlank()) {
            Text(
                description, modifier = Modifier.padding(top = FlareSizes.spacing2md).widthIn(max = 340.dp * layout.scale),
                color = colors.textSecondary, fontSize = AuthLayout.inputSize, lineHeight = 28.sp, letterSpacing = 0.sp,
            )
        }
        if (layout.artwork) {
            Spacer(Modifier.height((layout.height * .06f).coerceIn(20.dp, 68.dp)))
            AuthConnectionArt(Modifier.align(Alignment.CenterHorizontally)
                .widthIn(max = minOf(FlareSizes.authArtworkWidth, layout.height * .54f)).fillMaxWidth())
        }
    }
}

@Composable
private fun BrandLockup(product: String, tagline: String?, wide: Boolean) {
    val colors = flareColors()
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm)) {
        Box(Modifier.clearAndSetSemantics {}) {
            FlareBrandLogo(size = if (wide) FlareSizes.authBrandLogoSize else FlareSizes.authMobileLogoSize)
        }
        Column {
            Text(product, color = colors.textPrimary, fontSize = if (wide) 22.sp else FlareSizes.fontSize4xl,
                fontWeight = FontWeight.Bold, letterSpacing = (-.8).sp)
            if (!tagline.isNullOrBlank()) Text(tagline, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
        }
    }
}
