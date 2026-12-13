package com.flare.im.ui

import androidx.compose.ui.input.key.Key
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class CommentComposerTest {
    @Test fun sendingOrRefreshingLocksTheSameDraftAndBlocksSubmission() {
        for (busy in listOf(false, true)) for (disabled in listOf(false, true)) {
            val state = CommentComposerState("draft", busy, disabled, error = null, maxLength = 5)
            var submits = 0
            state.submit { submits++ }
            assertEquals(busy || disabled, state.locked)
            assertEquals(!busy && !disabled, state.canSubmit)
            assertEquals(if (busy || disabled) 0 else 1, submits)
        }
    }

    @Test fun retryKeepsTheDraftAndTheCounterStartsAtEightyPercent() {
        fun state(value: String, failure: String?) =
            CommentComposerState(value, busy = false, disabled = false, error = failure, maxLength = 6)
        val failed = state("draft", "failed")
        assertEquals("failed", failed.failure)
        assertTrue(failed.showCount)
        var attempts = 0
        failed.submit { attempts++ }
        assertEquals(1, attempts)
        assertFalse(state("abcd", "").showCount)
        assertNull(state("abcd", "").failure)
        assertFalse(state("   ", null).canSubmit)
        assertFalse(state("1234567", null).canSubmit)
    }

    @Test fun enterInsertsALineAndModifiedEnterRespectsTheIme() {
        for (key in listOf(Key.Enter, Key.NumPadEnter)) {
            assertFalse(textareaSubmitKey(key, ctrl = false, meta = false, composing = false))
            assertTrue(textareaSubmitKey(key, ctrl = true, meta = false, composing = false))
            assertTrue(textareaSubmitKey(key, ctrl = false, meta = true, composing = false))
            assertFalse(textareaSubmitKey(key, ctrl = true, meta = false, composing = true))
            assertFalse(textareaSubmitKey(key, ctrl = false, meta = true, composing = true))
        }
        assertFalse(textareaSubmitKey(Key.Tab, ctrl = true, meta = false, composing = false))
    }
}
