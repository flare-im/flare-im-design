package com.flare.im.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertHeightIsEqualTo
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class SearchAndRowLayoutTest {
    @get:Rule val compose = createComposeRule()

    @Test fun searchRowsLeaveTheRemainingHeightToTheList() {
        var activations = 0
        compose.setContent { MaterialTheme {
            Column(Modifier.fillMaxSize()) {
                Box(Modifier.testTag("entry")) {
                    SearchBar("", {}, readOnly = true, onActivate = { activations++ })
                }
                Box(Modifier.testTag("edit")) { SearchBar("query", {}) }
                Box(Modifier.testTag("quiet")) { SearchBar("", {}, quiet = true) }
                Box(Modifier.testTag("compact")) { SearchBar("query", {}, compact = true) }
            }
        } }
        compose.onNodeWithTag("entry").assertHeightIsEqualTo(44.dp)
            .performTouchInput { click(Offset(centerX, 1f)) }
        compose.onNodeWithTag("edit").assertHeightIsEqualTo(44.dp)
        compose.onNodeWithTag("quiet").assertHeightIsEqualTo(48.dp)
        compose.onNodeWithTag("compact").assertHeightIsEqualTo(34.dp)
        compose.runOnIdle { assertEquals(1, activations) }
    }

    @Test fun blankSpaceAtTheLeadingEdgeBelongsToTheRow() {
        val taps = mutableListOf<String>()
        compose.setContent { MaterialTheme {
            Column(Modifier.fillMaxSize()) {
                val items = listOf(
                    SettingsItem("settings", "设置", kind = FlareSettingKind.Navigation),
                    SettingsItem("send", "发消息", kind = FlareSettingKind.Action, centered = true),
                )
                for (item in items) {
                    Box(Modifier.testTag(item.key)) {
                        SettingsRow(item, onSelect = { taps += it.key })
                    }
                }
            }
        } }
        for (tag in listOf("settings", "send")) {
            compose.onNodeWithTag(tag).performTouchInput { click(Offset(1f, centerY)) }
        }
        compose.runOnIdle { assertEquals(listOf("settings", "send"), taps) }
    }
}
