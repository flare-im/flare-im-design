package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PluginPortTest {
    private val title = PluginInput("title", PluginInputKind.Text, "Title", required = true)
    private val options = PluginInput("answers", PluginInputKind.Options, "Answers", required = true)
    private val inputs = listOf(title, options)

    @Test fun strictPollPreservesEmptyRowsBeforeSubmission() {
        val initial = PluginFormState.initial(inputs, mapOf("answers" to listOf("one", " ", "two")))
        val (checked, submission) = initial.submit(inputs, distinctOptions = true)
        assertNull(submission)
        assertNotNull(checked.errorText(title, emptyList(), FlareStrings()))
        val draft = checked.set("title", "Question")
        assertEquals(PluginOptionError(1, PluginFormIssue.Required), draft.optionError(options))
        assertNull(draft.submit(inputs, true).second)
        assertEquals(listOf("one", "two"), draft.submit(inputs).second?.get("answers"))
        assertEquals(listOf("one", " ", "two"), draft.savedDraft(inputs)["answers"])
    }

    @Test fun firstDuplicateAfterTrimIsEditableAndInternalSpacesRemainSignificant() {
        val initial = PluginFormState.initial(inputs, mapOf("title" to "T", "answers" to listOf("a b", "a  b", " a b ")))
        assertEquals(PluginOptionError(2, PluginFormIssue.DuplicateItem), initial.optionError(options))
        assertNull(initial.submit(inputs, true).second)
        val fixed = initial.setRow(options, 2, " c ")
        assertEquals(listOf("a b", "a  b", "c"), fixed.submit(inputs, true).second?.get("answers"))
    }

    @Test fun aDraftPreservesOrdinaryFieldsAndExcludesSecrets() {
        val fields = inputs + PluginInput("password", PluginInputKind.Password, "Password")
        val initial = PluginFormState.initial(fields, mapOf("title" to " title ", "password" to "example"))
        val saved = initial.savedDraft(fields)
        assertEquals(" title ", saved["title"])
        assertFalse("password" in saved)
    }

    @Test fun editsMustBeNonEmptyAndDifferentAfterTrimming() {
        val edit = PluginTextEdit("text", " Jay ")
        assertTrue(edit.unchanged(mapOf("text" to "Jay")))
        assertTrue(edit.unchanged(mapOf("text" to " ")))
        assertFalse(edit.unchanged(mapOf("text" to "Jay G")))
    }

    @Test fun fullSinglePageChainRetainsDetailWhenNoEntryOffersPaging() {
        val view = PluginViewModel(true, "Seats", detail = true, blocks = listOf(
            PluginStatusBlock(text = "Full"), PluginEntriesBlock(listOf(PluginEntry(1, "West")), more = false),
        ))
        assertEquals(true, PluginViewFormat.detailKey(view, false, true, false, null))
        assertEquals(false, PluginViewFormat.detailKey(view, false, true, false, "join"))
    }

    @Test fun choicesReserveSpaceForMineAndPreserveOriginalOrderAndIndices() {
        val block = PluginChoicesBlock(List(7) { PluginChoice(it, "Row $it", selected = it == 6) })
        assertEquals(listOf(0, 1, 6), block.preview(block.selection.toSet()).map { it.index })
        assertEquals(listOf(1, 3, 5), block.preview(setOf(5, 3, 1, 6)).map { it.index })
        assertTrue(block.preview(emptySet()).none { it.count != null })
    }

    @Test fun intervalStartsInclusivelyAndEndsExclusivelyWhileSingleDeadlineIsUnchanged() {
        val strings = FlareStrings()
        val time = PluginTimeBlock(atMs = 1_000, endMs = 3_000, countdown = true)
        val screen = PluginViewModel(true, "", blocks = listOf(time))
        assertEquals(strings.pluginViewStartsIn.replace("{time}", "00:01"), time.timer(0, strings)?.text)
        assertEquals(strings.pluginViewStepCurrent, time.timer(1000, strings)?.text)
        assertEquals(1, time.timer(2999, strings)?.refreshMs)
        assertEquals(strings.pluginViewEnded, time.timer(3000, strings)?.text)
        assertEquals(3_000L, screen.replyDeadline())
        assertEquals(strings.pluginViewDeadlinePassed, time.copy(endMs = null).timer(1000, strings)?.text)
        val rsvp = PluginChoicesBlock(listOf(PluginChoice(1, "Yes")), action = PluginViewAction("rsvp", "Reply"))
        assertNull(PluginChoicesInteraction().tap(rsvp, 0, 1, locked = true).second)
        assertEquals(listOf(1), PluginChoicesInteraction().tap(rsvp, 0, 1, locked = false).second)
    }
}
