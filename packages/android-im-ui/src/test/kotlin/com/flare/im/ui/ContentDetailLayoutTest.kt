package com.flare.im.ui

import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals

class ContentDetailLayoutTest {
    @Test fun twoRegionsShareTheWorkspaceFromTheRailBreakpoint() {
        fun presentation(width: Int) = contentDetailPresentation(resolveApplicationResponsiveMode(width.dp))
        assertEquals(FlareWorkspacePaneMode.SinglePane, presentation(599).paneMode)
        assertEquals(FlareWorkspaceDetailPresentation.Route, presentation(599).detail)
        for (width in listOf(600, 751, 752, 900, 1500)) {
            assertEquals(FlareWorkspacePaneMode.DualPane, presentation(width).paneMode)
            assertEquals(FlareWorkspaceDetailPresentation.Inline, presentation(width).detail)
        }
    }

    @Test fun theListLeavesAtLeastHalfForDetailAndStopsGrowingAtThePreferredWidth() {
        val preferred = FlareSizes.primaryPaneDefaultWidth
        assertEquals(264.dp, contentColumnWidth(600.dp - FlareSizes.navigationRailWidth, preferred))
        assertEquals(preferred, contentColumnWidth(900.dp - FlareSizes.navigationRailWidth, preferred))
    }
}
