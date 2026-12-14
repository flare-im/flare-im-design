package com.flare.im.ui

import androidx.compose.ui.unit.Dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ConversationSkeletonTest {
    @Test fun onlyTheVisibleRowsIncludingAPartialLastRowAreBuilt() {
        for (phone in listOf(true, false)) {
            val row = if (phone) FlareSizes.conversationRowMobileHeight else FlareSizes.conversationRowDesktopHeight
            assertEquals(0, conversationSkeletonRows(row - row, phone))
            assertEquals(1, conversationSkeletonRows(row, phone))
            assertEquals(2, conversationSkeletonRows(row + row / 2, phone))
            assertEquals(2, conversationSkeletonRows(row + row, phone))
            assertNull(conversationSkeletonRows(Dp.Infinity, phone))
        }
    }
}
