package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertHeightIsEqualTo
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class ConversationRowLayoutInteractionTest {
    @get:Rule val compose = createComposeRule()

    @Test fun phoneAndDesktopUseDifferentRowHeightsAtTheSamePaneWidth() {
        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density, fontScale = 1f)) {
                Column(Modifier.width(320.dp)) {
                    CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Mobile) {
                        ConversationRow(ConversationRowData("1", "Phone", preview = "Hello"), onSelect = {})
                    }
                    CompositionLocalProvider(LocalFlareShellResponsiveMode provides FlareApplicationResponsiveMode.Desktop) {
                        ConversationRow(ConversationRowData("2", "Desktop", preview = "Hello"), active = true, onSelect = {})
                    }
                }
            }
        }
        compose.onNodeWithContentDescription("Phone", substring = true).assertHeightIsEqualTo(74.dp)
        compose.onNodeWithContentDescription("Desktop", substring = true).assertHeightIsEqualTo(69.dp)
    }

    @Test fun offlineNoticeKeepsCachedRowsAndCentersTheRetryLabel() {
        var retried = false
        compose.setContent {
            ConversationListContainer(
                state = FlareApplicationViewState(status = FlareApplicationViewStatus.Offline, stale = true, error = "Offline"),
                onRetry = { retried = true }, retryLabel = "Retry",
            ) {
                ConversationRow(ConversationRowData("cached", "Cached chat"), onSelect = {})
            }
        }
        compose.onNodeWithContentDescription("Cached chat").assertIsDisplayed()
        val notice = compose.onNodeWithText("Offline").getUnclippedBoundsInRoot()
        val retry = compose.onNodeWithText("Retry", useUnmergedTree = true).getUnclippedBoundsInRoot()
        assertTrue("labels line up", kotlin.math.abs((retry.top - notice.top).value) < 1f)
        compose.onNodeWithText("Retry").assertHeightIsAtLeast(44.dp).performClick()
        compose.runOnIdle { assertTrue(retried) }
    }

    @Test fun scaledConversationMetadataSitsBelowThePreviewAndUnreadTextGrows() {
        val item = ConversationRowData(
            id = "project",
            title = "项目交付协调与进度评审",
            preview = "下周再看一遍最新的设计稿和支持文档",
            timestampLabel = "Yesterday at 21:48",
            unreadCount = 123,
            mentioned = true,
        )
        compose.setContent {
            val density = LocalDensity.current
            CompositionLocalProvider(LocalDensity provides Density(density.density, fontScale = 2f)) {
                Box(Modifier.width(320.dp)) { ConversationRow(item, onSelect = {}) }
            }
        }

        compose.onNodeWithContentDescription(item.title, substring = true).assertIsDisplayed()
        val preview = compose.onNodeWithText(item.preview, substring = true, useUnmergedTree = true).getUnclippedBoundsInRoot()
        val time = compose.onNodeWithText(item.timestampLabel, useUnmergedTree = true).getUnclippedBoundsInRoot()
        val unread = compose.onNodeWithText(item.unreadLabel, useUnmergedTree = true).getUnclippedBoundsInRoot()
        assertTrue("timestamp follows the preview", time.top >= preview.bottom)
        assertTrue("the unread number grows beyond the original 18 dp clamp", unread.bottom - unread.top > 18.dp)
        assertTrue("unread number stays inside the 320 dp row", unread.right <= 320.dp)
    }
}
