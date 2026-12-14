package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ProfileAndMomentsParityTest {
    @Test fun signatureBelongsToPhoneIdentityButNotToTheWideSidebar() {
        assertEquals("Hi", profileSignatureLine(false, "Hi", "Empty"))
        assertEquals("Empty", profileSignatureLine(false, " ", "Empty"))
        assertEquals("Empty", profileSignatureLine(false, null, "Empty"))
        assertNull(profileSignatureLine(false, "", " "))
        assertNull(profileSignatureLine(true, "Hi", "Empty"))
    }

    @Test fun momentsFoldByExplicitLinesOrLengthWithoutTruncatingText() {
        assertFalse(momentTextFolds("x".repeat(280)))
        assertTrue(momentTextFolds("x".repeat(279) + "😀"))
        assertFalse(momentTextFolds("x\n".repeat(5) + "x"))
        assertTrue(momentTextFolds("x\n".repeat(6) + "x"))
    }

    @Test fun singleChoiceRowsShowTheSelectionWithoutNavigationOrAStackedValue() {
        val item = SettingsItem("1", "3 days", kind = FlareSettingKind.Select, value = true, detail = "x".repeat(20))
        assertFalse(settingsRowHasChevron(item.kind))
        assertFalse(settingsRowStacked(item))
    }

    @Test fun audienceAndPrivacyDirectionsFollowTheSelectedPack() {
        for (strings in listOf(FlareStrings(), flareStringsEnglish())) {
            val audience = FlareMomentAudienceLabels.from(strings)
            assertEquals(strings.pickVisibility, audience.title)
            assertEquals(strings.momentAudienceSheetIncludeHint, audience.includeHint)
            assertEquals(strings.momentAudienceSheetExcludeHint, audience.excludeHint)
            assertEquals(strings.momentAudienceSheetSelected(3), audience.selected(3))
            assertEquals(strings.momentAudienceSheetDone, audience.done)
            val rules = FlareMomentsVisibilityLabels.from(strings)
            assertEquals(strings.momentsVisibilityRuleListHideFromHint, rules.hideFromHint)
            assertEquals(strings.momentsVisibilityRuleListMuteHint, rules.muteHint)
            assertEquals(strings.momentsVisibilityRuleListRemove, rules.remove)
        }
    }
}
