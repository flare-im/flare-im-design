package com.flare.im.ui

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.test.Test
import kotlin.test.assertEquals

class InboxActionLayoutTest {
    @Test fun emptyAndFailureActionsKeepTheSameSizeOnBothWidths() {
        val action = emptyStateActionLayout
        assertEquals(120.dp, action.minWidth)
        assertEquals(44.dp, action.minHeight)
        assertEquals(28.dp, action.hPad)
        assertEquals(0.dp, action.vPad)
        assertEquals(RoundedCornerShape(8.dp), action.shape)
        assertEquals(16.sp, action.font)
        assertEquals(FontWeight.Medium, action.weight)
        for (phone in listOf(true, false)) {
            val large = buttonLayout(FlareControlSize.Lg, FlareButtonAppearance.Standard, phone)
            assertEquals(24.dp, large.hPad)
            assertEquals(6.dp, large.vPad)
            assertEquals(RoundedCornerShape(10.dp), large.shape)
            assertEquals(15.sp, large.font)
            assertEquals(FontWeight.SemiBold, large.weight)
            val page = buttonLayout(FlareControlSize.Md, FlareButtonAppearance.PageAction, phone)
            assertEquals(RoundedCornerShape(8.dp), page.shape)
            assertEquals(if (phone) 44.dp else 36.dp, page.minHeight)
            assertEquals(if (phone) 16.sp else 15.sp, page.font)
        }
    }

    @Test fun aNeutralStripReservesTheReconnectTargetBeforeAddingItsInsets() {
        for (phone in listOf(true, false)) {
            val layout = StatusStripLayout(phone)
            assertEquals(48.dp, layout.actionMinWidth)
            assertEquals(if (phone) 44.dp else 36.dp, layout.actionMinHeight)
            assertEquals(16.dp, layout.horizontalInset)
            assertEquals(9.dp, layout.verticalInset)
            assertEquals(if (phone) 62.dp else 54.dp, layout.actionMinHeight + layout.verticalInset * 2)
        }
    }
}
