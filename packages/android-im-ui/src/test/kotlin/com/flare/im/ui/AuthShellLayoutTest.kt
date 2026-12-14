package com.flare.im.ui

import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.autofill.AutofillType
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AuthShellLayoutTest {
    @Test fun eachBrandSupportsAuthColorOverridesWithoutChangingTheSourcePalette() {
        for (brand in FlareBrandTheme.entries) for (dark in listOf(false, true)) {
            val palette = FlareColors.resolve(brand, dark)
            val original = palette.authOutline
            val custom = palette.applying(mapOf("authOutline" to palette.primaryText, "textPrimary" to palette.infoText))
            assertEquals(palette.primaryText, custom.authOutline)
            assertEquals(palette.auth.copy(outline = palette.primaryText), custom.auth)
            assertEquals(palette.infoText, custom.textPrimary)
            assertEquals(original, palette.authOutline)
        }
    }

    @Test fun theBrandStoryNeverCompetesWithAPhoneForm() {
        assertFalse(authShellUsesSplitLayout(320f))
        assertFalse(authShellUsesSplitLayout(899f))
        assertTrue(authShellUsesSplitLayout(900f))
    }

    @Test fun largeTextKeepsTheFormInOneColumnUntilThereIsRoom() {
        assertFalse(authShellUsesSplitLayout(1024f, 1.4f))
        assertTrue(authShellUsesSplitLayout(1440f, 1.4f))
        assertFalse(authShellUsesSplitLayout(1024f, 2f))
    }

    @Test fun compactSpacingLeavesRoomForConditionalRows() {
        val phone = AuthLayout(390.dp, 844.dp, 1f, registering = false)
        assertFalse(phone.wide)
        assertFalse(phone.centered)
        assertEquals(58.dp, phone.logoGap)
        assertEquals(30.dp, phone.formGap)
        assertEquals(20.dp, phone.fieldGap)
        assertEquals(26.dp, phone.submitGap)
        assertFalse(phone.stackCodeAction)
        val registration = AuthLayout(390.dp, 844.dp, 1f, registering = true)
        assertEquals(14.dp, registration.fieldGap)
        assertEquals(22.dp, registration.submitGap)
        val narrow = AuthLayout(320.dp, 360.dp, 2f, registering = true)
        assertEquals(16.dp, narrow.side)
        assertEquals(18.dp, narrow.logoGap)
        assertTrue(narrow.stackCodeAction)
        assertTrue(AuthLayout(320.dp, 844.dp, 1f, registering = true).stackCodeAction)
    }

    @Test fun shortWideWindowDropsArtBeforeTheStoryAndLargeTextReflows() {
        val normal = AuthLayout(1440.dp, 900.dp, 1f, registering = true)
        assertTrue(normal.wide && normal.story && normal.artwork && normal.centered)
        val short = AuthLayout(1024.dp, 560.dp, 1f, registering = true)
        assertTrue(short.wide && short.story && !short.artwork)
        assertEquals(11.dp, short.fieldGap)
        val compact = AuthLayout(1024.dp, 336.dp, 1f, registering = false)
        assertTrue(compact.wide && !compact.artwork && !compact.story)
        val largeType = AuthLayout(1440.dp, 900.dp, 2f, registering = true)
        assertFalse(largeType.wide)
        assertTrue(largeType.stackCodeAction)
    }

    @Test fun authControlsAreScopedAndKeepTheirTouchTargets() {
        assertEquals(50.dp, AuthLayout.controlHeight)
        assertEquals(50.dp, authSubmitLayout.minHeight)
        assertEquals(17.sp, authSubmitLayout.font)
        assertEquals(48.dp, authLinkLayout(inField = true).minHeight)
        assertEquals(90.dp, authLinkLayout(inField = true).minWidth)
        assertEquals(48.dp, authLinkLayout(inField = false).minWidth)
        assertEquals(FlareSizes.controlHeightMd,
            buttonLayout(FlareControlSize.Md, FlareButtonAppearance.Standard, phone = true).minHeight)
    }

    @OptIn(ExperimentalComposeUiApi::class)
    @Test fun keyboardIntentAndAutofillAreIndependentOfRevealingThePassword() {
        val password = inputKeyboardOptions(FlareInputMode.Text, true, 1, false, true)
        assertEquals(ImeAction.Done, password.imeAction)
        assertEquals(KeyboardType.Password, password.keyboardType)
        val next = inputKeyboardOptions(FlareInputMode.Text, true, 1, true, true)
        assertEquals(ImeAction.Next, next.imeAction)
        assertEquals(KeyboardType.Password, next.keyboardType)
        assertEquals(AutofillType.Username, FlareInputAutofill.Username.platformType())
        assertEquals(AutofillType.Password, FlareInputAutofill.Password.platformType())
        assertEquals(AutofillType.NewPassword, FlareInputAutofill.NewPassword.platformType())
        assertEquals(AutofillType.SmsOtpCode, FlareInputAutofill.OneTimeCode.platformType())
    }
}
