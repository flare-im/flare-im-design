package com.flare.im.ui

import androidx.activity.OnBackPressedDispatcher
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createComposeRule
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/** The regular and message sheets share their frame, while media still uses the full preview. */
class P8SurfaceInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()

    @Test fun draggingAnOrdinarySheetsHandleClosesItWithoutTakingAnAction() {
        val shown = mutableStateOf(true)
        var closes = 0
        compose.setContent {
            FlareThemeProvider {
                if (shown.value) BottomSheet(
                    onClose = { shown.value = false; closes++ },
                    presentation = FlareSheetPresentation.Sheet,
                    title = strings.more, fill = true,
                ) {
                    Button(label = strings.delete, onClick = { error("Handle drag must not select an action") })
                }
            }
        }
        val window = compose.onNode(isDialog()).getUnclippedBoundsInRoot()
        val panel = compose.onNode(SemanticsMatcher.expectValue(SemanticsProperties.PaneTitle, strings.more))
        val bounds = panel.getUnclippedBoundsInRoot()
        val limit = (window.bottom - window.top) * FlareSizes.componentMessageSheetMaxHeightRatio
        assertTrue((bounds.bottom - bounds.top).value <= limit.value + 1f)
        assertEquals(window.bottom.value, bounds.bottom.value, 1f)
        panel.performTouchInput {
            val handle = FlareSizes.touchTargetMin.toPx()
            swipe(Offset(centerX, handle / 2), Offset(centerX, handle * 2))
        }
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle { assertEquals(1, closes) }
    }

    @Test fun backDismissesLongPressAndThenTheFullScreenPreviewWithoutLeavingChat() {
        val actions = mutableStateOf(true)
        var pageBacks = 0
        lateinit var media: FlareMediaHost
        compose.setContent {
            FlareThemeProvider {
                BackHandler { pageBacks++ }
                media = rememberFlareMediaHost()
                FlareMediaOverlay(media)
                if (actions.value) BottomSheet(
                    onClose = { actions.value = false }, title = strings.more,
                    presentation = FlareSheetPresentation.Message,
                ) {
                    MessageActionSheet(
                        availability = FlareMessageActionAvailability(canReply = true),
                        onAction = { error("Unexpected message command") },
                    )
                }
            }
        }
        compose.onNodeWithText(strings.messageActionReply).assertIsDisplayed()
        compose.pressDialogBack()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle { media.present(FlareMediaPresentation.Image(src = "")) }
        compose.onNodeWithContentDescription(strings.imagePreviewClose).assertIsDisplayed()
        compose.pressDialogBack()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(null, media.presentation)
            assertEquals(0, pageBacks)
        }
    }

    @Test fun aSelectionSheetHandlesBackBeforeTheKitScreenAndConfirmOnlyReportsSelectedContacts() {
        val shown = mutableStateOf(true)
        val choices = listOf(FlareContactOption("one", "First"), FlareContactOption("two", "Second"))
        val requests = mutableListOf<List<String>>()
        lateinit var back: OnBackPressedDispatcher
        var exits = 0
        compose.setContent {
            FlareThemeProvider {
                back = checkNotNull(LocalOnBackPressedDispatcherOwner.current).onBackPressedDispatcher
                FlareScreen(title = strings.more, onBack = { exits++ }) {
                    if (shown.value) BottomSheet(
                        onClose = { shown.value = false },
                        presentation = FlareSheetPresentation.Sheet,
                    ) {
                        StartConversationDialog(contacts = choices, onConfirm = { requests.add(it) })
                    }
                }
            }
        }
        compose.onNodeWithText(strings.confirm).assertIsNotEnabled()
        compose.onNodeWithText("Second").performClick()
        compose.onNodeWithText(strings.confirmCount(1)).assertIsEnabled().performClick()
        compose.pressDialogBack()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle {
            assertEquals(listOf(listOf("two")), requests)
            assertEquals(0, exits)
            back.onBackPressed()
            assertEquals(1, exits)
        }
        compose.onNodeWithContentDescription(strings.back).performClick()
        compose.runOnIdle { assertEquals(2, exits) }
    }
}
