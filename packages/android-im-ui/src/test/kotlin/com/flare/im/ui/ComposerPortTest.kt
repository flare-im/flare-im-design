package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ComposerPortTest {
    @Test fun picksSurviveUnrelatedEditsButNotRetypingTheSameName() {
        val editor = FlareComposerController("@Everyone ")
        assertFalse(editor.mentionsEveryone)
        editor.pickedEveryone("@Everyone ", 10)
        editor.change("Hi @Everyone ")
        editor.change("Hi @Everyone")
        assertTrue(editor.mentionsEveryone)
        editor.change("Hi @EveryoneX")
        editor.change("Hi @Everyone ")
        assertFalse(editor.mentionsEveryone)
        editor.pickedEveryone("@Everyone ", 13)
        editor.change("Hi @Eve ")
        assertFalse(editor.mentionsEveryone)
    }

    @Test fun restoresReversedSelectionOnlyAgainstExactText() {
        val saved = FlareDraftSelection("test", 3, 1)
        assertEquals(saved, FlareComposerController("test", saved).selection)
        assertEquals(4, FlareComposerController("else", saved).selection.start)
        assertEquals(4, FlareComposerController("test", saved.copy(end = -1)).selection.end)
        assertEquals(4, FlareComposerController("test", saved.copy(start = 5)).selection.start)
    }

    @Test fun categoriesKeepOrderAndUnknownsReturnAfterRevocation() {
        val image = FlareComposerAction("image", icon = "image", group = "attachments")
        val poll = FlareComposerAction("poll", icon = "poll", group = "interactions")
        val unknown = FlareComposerAction("other", icon = "plugin")
        val actions = listOf(image, unknown, poll, image.copy(id = "file"))
        assertTrue(composerHasFilters(actions))
        assertEquals(actions, composerFilteredActions(actions, "all"))
        assertEquals(listOf(image, actions.last()), composerFilteredActions(actions, "attachments"))
        assertEquals(listOf(poll), composerFilteredActions(actions, "interactions"))
        assertFalse(composerHasFilters(actions - poll))
        assertEquals(actions - poll, composerFilteredActions(actions - poll, "interactions"))
    }

    @Test fun peakBucketsFollowPcmTimeAcrossReadBoundariesAndFreezeTheWholeClip() {
        val pcm = ByteArray(33 * 3200)
        pcm[3199] = -128
        assertEquals(0.0, voiceLevels(pcm, 3199, false).last())
        assertEquals(1.0, voiceLevels(pcm, 3200, false).last())
        assertEquals(1.0, voiceLevels(pcm, 3202, false)[30])
        assertEquals(listOf(1.0, 0.0), voiceLevels(pcm, 3202, true))
        assertTrue(voiceLevels(pcm, pcm.size, false).all { it == 0.0 })
        assertEquals(1.0, voiceLevels(pcm, pcm.size, true).first())
    }

    @Test fun previewUsesTenthsAndClampsBothEnds() {
        assertEquals("1:01.7", voicePreviewClock(61_712))
        assertEquals(0.6, voiceStep(0.5, true, 1000))
        assertEquals(0.0, voiceStep(0.02, false, 1000))
        assertEquals(1.0, voiceStep(0.96, true, 1000))
    }

    @Test fun retainedAtLimitClipCannotResumeButCanRetry() {
        val recording = VoiceRecording()
        assertTrue(recording.begin())
        assertTrue(recording.completed(VOICE_LIMIT_MS, autoSendAtLimit = true, blocked = false))
        recording.sendFailed("retry")
        assertTrue(recording.atLimit)
        assertFalse(recording.begin())
        assertTrue(recording.claimSend(false))
    }
}
