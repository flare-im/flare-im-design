package com.flare.im.ui

import androidx.compose.ui.unit.Dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class ConversationSkeletonTest {
    @Test fun onlyTheVisibleRowsIncludingAPartialLastRowAreBuilt() {
        val row = FlareSizes.conversationRowMobileHeight
        assertEquals(0, conversationSkeletonRows(row - row))
        assertEquals(1, conversationSkeletonRows(row))
        assertEquals(2, conversationSkeletonRows(row + row / 2))
        assertEquals(2, conversationSkeletonRows(row + row))
        assertNull(conversationSkeletonRows(Dp.Infinity))
    }
}
