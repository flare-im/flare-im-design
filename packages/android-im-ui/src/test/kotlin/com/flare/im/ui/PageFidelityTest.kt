package com.flare.im.ui

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PageFidelityTest {
    @Test fun pageHairlinesAndSyncRingUseSharedMetricsAcrossBrands() {
        for (brand in FlareBrandTheme.entries) {
            assertEquals(Color(0xFFE8E9ED), FlareColors.resolve(brand, dark = false).borderPrimary)
            assertEquals(Color(0x1AFFFFFF), FlareColors.resolve(brand, dark = true).borderPrimary)
        }
        assertEquals(14.dp, FlareSizes.iconSizeXs)
    }

    @Test fun pageKeysAndComposeLinksFitTheirHeaderOnBothWidths() {
        assertEquals(DpSize(48.dp, 48.dp), pageIconSize(phone = true))
        assertEquals(DpSize(38.dp, 36.dp), pageIconSize(phone = false))
        for (phone in listOf(true, false)) {
            val link = headerLinkLayout(phone)
            assertEquals(if (phone) 76.dp else 50.dp, link.minWidth)
            assertEquals(pageIconSize(phone).height, link.minHeight)
            assertEquals(RoundedCornerShape(8.dp), link.shape)
            assertEquals(15.sp, link.font)
            assertEquals(if (phone) 24.dp else 20.dp, link.iconSize)
            assertEquals(FontWeight.Medium, link.weight)
            assertEquals(link.minWidth, link.hPad * 2 + link.iconSize + link.gap + 30.dp)
        }
    }

    @Test fun pageAndDetailTypographyFollowsTheWindow() {
        assertEquals(FlareTextRole(24.sp, 1.48f, 600), screenTitleRole(phone = true, subPage = false))
        assertEquals(FlareTextRole(17.sp, 1.48f, 600), screenTitleRole(phone = true, subPage = true))
        for (subPage in listOf(true, false)) {
            assertEquals(FlareTextRole(19.sp, 1.48f, 600), screenTitleRole(phone = false, subPage = subPage))
        }
        assertEquals(FlareTextRole(16.sp, 1.48f, 400), FlareTextRoles.ListRowMobile)
        assertEquals(FlareTextRole(15.sp, 1.48f, 400), FlareTextRoles.ListRow)
        assertEquals(18.dp, pageInset)
        assertEquals(48.dp, pageInset + FlareSizes.iconSizeMd + chatDetailIconGap(phone = true))
        assertEquals(52.dp, pageInset + FlareSizes.iconSizeMd + chatDetailIconGap(phone = false))
        assertEquals(57.dp, FlareSizes.componentListRowMinHeight)
        assertEquals(740.dp, FlareSizes.readableWidth)
    }

    @Test fun iconTilePairsUseSemanticTokensInBothThemes() {
        val tones = mapOf(
            "wallet" to FlareTileTone.Green, "people" to FlareTileTone.Green, "image" to FlareTileTone.Green,
            "person-add" to FlareTileTone.Blue, "task" to FlareTileTone.Blue, "chart" to FlareTileTone.Blue,
            "folder" to FlareTileTone.Amber, "calendar" to FlareTileTone.Orange, "location" to FlareTileTone.Red,
            "red-packet" to FlareTileTone.Red, "mic" to FlareTileTone.Violet, "other" to FlareTileTone.Violet,
        )
        for ((icon, tone) in tones) assertEquals(tone, flareTileTone(icon), icon)
        val task = FlareComposerAction("task", icon = "check")
        assertEquals(FlareTileTone.Blue, flareTileTone(task.resolvedIcon))
        for (colors in listOf(FlareColors.Light, FlareColors.Dark)) {
            assertEquals(colors.tileBlueBackground to colors.tileBlueForeground, colors.tileColors(FlareTileTone.Blue))
            assertEquals(colors.tileRedBackground to colors.tileRedForeground, colors.tileColors(FlareTileTone.Red))
            assertEquals(colors.tileVioletBackground to colors.tileVioletForeground, colors.tileColors(FlareTileTone.Violet))
        }
    }

    @Test fun newMenuSharesAFixedLeadingColumnAndSmallChevron() {
        val sheet = ActionMenuLayout.Sheet
        assertEquals(0.dp, sheet.inset)
        assertEquals(18.dp, sheet.padding)
        assertEquals(20.dp, sheet.glyph)
        assertEquals(9.dp, sheet.gap)
        assertEquals(16.dp, FlareSizes.iconSizeSm)
    }

    @Test fun pickerCheckboxAndDirectoryAvatarAlignWithTheLetterHeadingInsideTheList() {
        assertEquals(18.dp, pageInset)
        assertEquals(34.dp, FlareSizes.spacingLg + pageInset)
        assertEquals(20.dp, FlareSizes.iconSizeMd)
        assertEquals(35.dp, FlareSizes.componentListAvatarSize)
    }

    @Test fun directoryHintShowsOnlyTheFirstTagAndNeverAPrivateRemark() {
        val contact = Contact("u", "Lin", remark = "Owner", tags = listOf(" Design ", "Second"))
        assertEquals("Design", contactRowHint(contact))
        assertNull(contactRowHint(contact.copy(tags = listOf(" ", "Second"))))
        assertNull(contactRowHint(contact.copy(tags = emptyList())))
    }

    @Test fun permissionRowsSeparateTheServiceCapabilityAndRevokeAction() {
        val strings = FlareStrings()
        val item = serviceConsentItem("key", "Map", "locationOnce", null, "Revoke", strings)
        assertEquals("Map", item.label)
        assertEquals("location", item.icon)
        assertEquals(FlareTileTone.Red, item.tile)
        assertEquals(FlareCapabilityRules.label(strings, "locationOnce", null), item.description)
        assertEquals("Revoke", item.detail)
        assertTrue(settingsRowHasChevron(item.kind))
    }

    @Test fun moreContainsOnlyAvailablePostOptions() {
        val strings = flareStringsEnglish()
        assertTrue(momentOptions(strings, share = false, delete = false, report = false).isEmpty())
        val remove = momentOptions(strings, share = false, delete = true, report = false).single()
        assertEquals("delete", remove.id)
        assertTrue(remove.danger)
        val flag = momentOptions(strings, share = false, delete = false, report = true).single()
        assertEquals("report", flag.id)
        assertEquals("flag", flag.icon)
    }

    @Test fun shareComesFirstAndOnlyDeleteIsSeparatedAndDestructive() {
        for (strings in listOf(FlareStrings(), flareStringsEnglish())) {
            for (mine in listOf(true, false)) {
                val rows = actionMenuRows(momentOptions(strings, share = true, delete = mine, report = !mine))
                assertEquals(listOf("share", if (mine) "delete" else "report"), rows.map { it.item.id })
                assertEquals(listOf(false, mine), rows.map { it.separatorBefore })
                assertEquals(listOf(false, mine), rows.map { it.item.danger })
                assertEquals(strings.momentShare, rows.first().item.label)
                assertEquals(if (mine) strings.delete else strings.report, rows.last().item.label)
            }
            assertEquals(listOf("share"), momentOptions(strings, true, false, false).map { it.id })
            assertEquals(listOf("share", "delete"), momentOptions(strings, true, true, true).map { it.id })
        }
    }
}
