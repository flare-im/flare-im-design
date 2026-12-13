package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ProgressPresentationTest {
    @Test fun aMeasuredUploadStartsAtZeroButADownloadWaitsForTheFirstReport() {
        assertNull(transferFraction(null))
        assertNull(transferFraction(0, downloading = true))
        assertNull(transferFraction(-1, downloading = true))
        assertEquals(0.0, transferFraction(0))
        assertEquals(0.25, transferFraction(25, downloading = true))
        assertEquals(1.0, transferFraction(200))
        assertEquals(0f, progressArc(transferFraction(0)))
        assertEquals(90f, progressArc(transferFraction(25)))
        assertEquals(360f, progressArc(transferFraction(100, downloading = true)))
    }

    @Test fun ringAndBarUseTheSameBoundsAndHaveNoMeasuredValueForUnknownProgress() {
        val cases = SpecTables.table("update-prompt-vectors.json").items("progressBar")
        assertTrue(cases.isNotEmpty())
        for (case in cases) {
            val value = (case["value"] as? Number)?.toDouble()?.takeUnless { case.bool("indeterminate") == true }
            assertEquals((case["shown"] as? Number)?.let { (it.toDouble() * 360).toFloat() }, progressArc(value))
        }
        assertNull(progressArc(Double.NaN))
        assertNull(progressArc(Double.POSITIVE_INFINITY))
    }

    @Test fun transferStateKeepsActualProgressAndOnlyCompletionForcesAFullBar() {
        assertNull(FlareTransferState.Idle.normalizedProgress(0.5f))
        assertNull(FlareTransferState.Transferring.normalizedProgress(Float.NaN))
        assertEquals(0.45f, FlareTransferState.Paused.normalizedProgress(0.45f))
        assertEquals(1f, FlareTransferState.Completed.normalizedProgress(null))
    }
}
