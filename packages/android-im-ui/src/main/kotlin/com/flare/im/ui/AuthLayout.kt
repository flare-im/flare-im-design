package com.flare.im.ui

import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Metrics of the window left after safe areas and keyboard insets, shared with the auth form. */
internal class AuthLayout(val width: Dp, val height: Dp, textScale: Float, val registering: Boolean) {
    val scale = textScale.coerceAtLeast(1f)
    val wide = authShellUsesSplitLayout(width.value, scale)
    val centered = width >= 520.dp
    val artwork = height > 560.dp * scale
    val story = height > 336.dp * scale
    val stackCodeAction = width <= 320.dp * scale || scale > 1.4f
    private val short = height <= 576.dp * scale
    private val smallForm = registering && width <= 520.dp * scale && height <= 800.dp * scale
    private val wideForm = registering && wide && height <= 736.dp * scale
    val logoGap = when {
        short || smallForm -> 18.dp
        registering -> (height * .032f).coerceIn(16.dp, 30.dp)
        centered -> 34.dp
        else -> (height * .07f).coerceIn(28.dp, 58.dp)
    }
    val formGap = when {
        wideForm -> 17.dp
        short || smallForm -> 18.dp
        registering -> 22.dp
        else -> 30.dp
    }
    val labelGap = if (smallForm || wideForm) 5.dp else 7.dp
    val fieldGap = when {
        wideForm -> 11.dp
        short || smallForm -> FlareSizes.spacingMd
        registering -> FlareSizes.spacing2md
        else -> FlareSizes.spacingXl
    }
    val submitGap = when {
        wideForm || (smallForm && !short) -> 18.dp
        short -> FlareSizes.spacingLg
        registering -> 22.dp
        else -> 26.dp
    }
    val footerGap = if (short || smallForm || wideForm) FlareSizes.spacing2xs else 13.dp
    val side = when {
        wide -> 36.dp
        width <= 320.dp * scale -> FlareSizes.spacingLg
        else -> (width * .062f).coerceIn(20.dp, 36.dp)
    }
    val top = when {
        wide -> if (height <= 736.dp * scale) FlareSizes.spacingXl else 32.dp
        short -> FlareSizes.spacing2md
        else -> (width * .05f).coerceIn(18.dp, 36.dp)
    }
    val bottom = when {
        wide -> top
        short -> FlareSizes.spacing2md
        else -> FlareSizes.spacingXl
    }

    companion object {
        val controlHeight = 50.dp
        val inputSize = 17.sp
    }
}

internal fun authShellUsesSplitLayout(width: Float, textScale: Float = 1f): Boolean =
    width >= FlareSizes.appShellCompactMinWidth.value * textScale.coerceAtLeast(1f)

internal val LocalAuthLayout = compositionLocalOf<AuthLayout?> { null }
internal val LocalAuthInputAction = compositionLocalOf { false }
