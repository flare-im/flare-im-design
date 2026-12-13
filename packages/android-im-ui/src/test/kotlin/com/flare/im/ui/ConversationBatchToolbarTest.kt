package com.flare.im.ui

import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ConversationBatchToolbarTest {
    private val caps = ConversationBatchCapabilities(markRead = true, mute = true, delete = true)

    @Test fun availableActionsFollowCapabilitiesInCanonicalOrder() {
        assertEquals(
            listOf(ConversationBatchAction.MarkRead, ConversationBatchAction.Mute, ConversationBatchAction.Delete),
            batchActionsAvailable(listOf("a", "b"), caps, busy = false),
        )
        assertEquals(
            listOf(ConversationBatchAction.Archive, ConversationBatchAction.Delete),
            batchActionsAvailable(listOf("a"), ConversationBatchCapabilities(delete = true, archive = true), busy = false),
        )
    }

    @Test fun availableActionsEmptyWhenIdleBusyUncapableOrOverLimit() {
        assertEquals(emptyList(), batchActionsAvailable(emptyList(), caps, busy = false))
        assertEquals(emptyList(), batchActionsAvailable(listOf("a"), caps, busy = true))
        assertEquals(emptyList(), batchActionsAvailable(listOf("a"), ConversationBatchCapabilities(), busy = false))
        assertEquals(emptyList(), batchActionsAvailable(listOf("a"), null, busy = false))
        assertEquals(emptyList(), batchActionsAvailable(listOf("a", "b", "c"), caps, busy = false, maxSelection = 2))
        assertEquals(3, batchActionsAvailable(listOf("a", "b"), caps, busy = false, maxSelection = 2).size)
        assertEquals(3, batchActionsAvailable(listOf("a", "b", "c"), caps, busy = false, maxSelection = 0).size)
        assertTrue(batchSelectionExceeded(3, 2))
        assertFalse(batchSelectionExceeded(2, 2))
        assertFalse(batchSelectionExceeded(3, null))
    }

    @Test fun kitTemplatesUseNamedCountsAndLocalizedLimits() {
        val zh = FlareStrings()
        val en = flareStringsEnglish()
        val summary = ConversationBatchSummary(3, 2, emptyList())
        assertEquals("成功 3 项", summary.succeededText(zh, null))
        assertEquals("2 项失败", summary.failedText(zh, null))
        assertEquals("3 succeeded", summary.succeededText(en, null))
        assertEquals("2 failed", summary.failedText(en, null))
        assertEquals("最多可选 1 项", batchMaxSelectionText(1, zh, Locale.CHINA, null))
        assertEquals("最多可选 50 项", batchMaxSelectionText(50, zh, Locale.CHINA, null))
        assertEquals("Select up to 1 item", batchMaxSelectionText(1, en, Locale.US, null))
        assertEquals("Select up to 50 items", batchMaxSelectionText(50, en, Locale.US, null))
    }

    @Test fun explicitToolbarTemplatesUseTheComponentContract() {
        val strings = flareStringsEnglish()
        val summary = ConversationBatchSummary(3, 2, emptyList())
        assertEquals("Done (3)", summary.succeededText(strings, "Done ({n})"))
        assertEquals("Retry 2", summary.failedText(strings, "Retry {n}"))
        assertEquals("Limit 1", batchMaxSelectionText(1, strings, Locale.US, "Limit {n}"))
        assertEquals("Selection full", batchMaxSelectionText(50, strings, Locale.US, "Selection full"))
    }

    @Test fun summaryKeepsSuccessesAndDeduplicatesRetryIds() {
        val result = ConversationBatchResult(
            succeeded = listOf("a", "b"),
            failed = listOf(
                ConversationBatchFailure("d", "设计群", "无权限"),
                ConversationBatchFailure("d", "设计群", "再次失败"),
                ConversationBatchFailure("", "未知", "无 ID"),
                ConversationBatchFailure("e", "客服", "网络中断"),
            ),
        )
        assertEquals(ConversationBatchSummary(2, 4, listOf("d", "e")), summarizeBatchResult(result))
        assertEquals(ConversationBatchSummary(0, 0, emptyList()), summarizeBatchResult(null))
    }
}
