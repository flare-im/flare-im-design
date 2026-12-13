package com.flare.im.ui

import androidx.activity.findViewTreeOnBackPressedDispatcherOwner
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.platform.ViewRootForTest
import androidx.compose.ui.test.junit4.ComposeContentTestRule
import androidx.compose.ui.test.isDialog

/** The Android back callback must go to the foreground window, not the host Activity. */
@OptIn(ExperimentalComposeUiApi::class)
internal fun ComposeContentTestRule.pressDialogBack() {
    val root = onNode(isDialog()).fetchSemanticsNode().root as ViewRootForTest
    runOnIdle {
        val owner = checkNotNull(root.view.findViewTreeOnBackPressedDispatcherOwner())
        owner.onBackPressedDispatcher.onBackPressed()
    }
}
