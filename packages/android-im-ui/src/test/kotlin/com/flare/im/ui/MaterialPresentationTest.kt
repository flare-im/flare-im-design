package com.flare.im.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.test.Test
import kotlin.test.assertEquals

class MaterialPresentationTest {
    @Test fun controlsAndSheetUseTheSharedMetrics() {
        assertEquals(44.dp, FlareControlSize.Lg.visualHeight())
        assertEquals(36.dp, FlareControlSize.Md.visualHeight())
        assertEquals(22.dp, FlareSizes.radiusSheet)
        assertEquals(Color(0x66151220), FlareColors.Light.scrim)
        assertEquals(Color(0x520C0E16), FlareColors.Light.messageSheetScrim)
    }

    @Test fun materialColorsFollowEveryBrandAndAppearance() {
        for (brand in FlareBrandTheme.entries) for (dark in listOf(false, true)) {
            val colors = FlareColors.resolve(brand, dark)
            val material = flareMaterialColorScheme(colors, dark)
            assertEquals(colors.primary, material.primary)
            assertEquals(colors.bgPrimary, material.surface)
            assertEquals(colors.textPrimary, material.onSurface)
            assertEquals(colors.bgTertiary, material.surfaceContainerHigh)
            assertEquals(colors.borderPrimary, material.outline)
            // Any M3 surface that still draws a scrim uses the overlay family's token.
            assertEquals(colors.scrim, material.scrim)
        }
        val custom = FlareColors.Light.copy(primary = FlareColors.ForestLight.primary)
        assertEquals(custom.primary, flareMaterialColorScheme(custom, false).primary)
    }

    @Test fun materialTypographyUsesTokenSizesAndNoTracking() {
        val type = flareMaterialTypography()
        assertEquals(FlareSizes.fontSize4xl, type.headlineLarge.fontSize)
        assertEquals(FlareSizes.fontSize3xl, type.titleLarge.fontSize)
        assertEquals(FlareSizes.fontSizeXl, type.bodyLarge.fontSize)
        assertEquals(FlareSizes.fontSizeSm, type.bodySmall.fontSize)
        assertEquals(type.bodyLarge.fontSize * FlareSizes.lineHeightNormal, type.bodyLarge.lineHeight)
        for (style in listOf(type.displayLarge, type.displayMedium, type.displaySmall,
            type.headlineLarge, type.headlineMedium, type.headlineSmall,
            type.titleLarge, type.titleMedium, type.titleSmall, type.bodyLarge,
            type.bodyMedium, type.bodySmall, type.labelLarge, type.labelMedium, type.labelSmall)) {
            assertEquals(0.sp, style.letterSpacing)
        }
    }
}
