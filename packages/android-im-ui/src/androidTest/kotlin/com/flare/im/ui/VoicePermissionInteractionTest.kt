package com.flare.im.ui

import android.Manifest
import android.content.ContextWrapper
import android.content.pm.PackageManager
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.result.ActivityResultRegistry
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContract
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performTouchInput
import androidx.core.app.ActivityOptionsCompat
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class VoicePermissionInteractionTest {
    @get:Rule val compose = createComposeRule()
    private val strings = FlareStrings()
    private var checks = 0
    private var requests = 0
    private var code = 0
    private val owner = object : ActivityResultRegistryOwner {
        override val activityResultRegistry = object : ActivityResultRegistry() {
            override fun <I, O> onLaunch(
                requestCode: Int, contract: ActivityResultContract<I, O>, input: I, options: ActivityOptionsCompat?,
            ) {
                assertEquals(Manifest.permission.RECORD_AUDIO, input)
                requests++
                code = requestCode
            }
        }
    }

    @Test fun permissionDialogEndsThePressEvenWhenGranted() {
        compose.setContent {
            val base = LocalContext.current
            val denied = remember {
                object : ContextWrapper(base) {
                    override fun checkSelfPermission(permission: String): Int {
                        if (permission != Manifest.permission.RECORD_AUDIO) return super.checkSelfPermission(permission)
                        checks++
                        return PackageManager.PERMISSION_DENIED
                    }
                }
            }
            CompositionLocalProvider(LocalContext provides denied, LocalActivityResultRegistryOwner provides owner) {
                FlareThemeProvider {
                    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.BottomCenter) {
                        Composer(enableVoice = true, onVoiceSend = { _, _ -> error("No clip") })
                    }
                }
            }
        }
        val mic = compose.onNodeWithContentDescription(strings.composerVoice)
        mic.performTouchInput { down(center); up() }
        compose.onNodeWithText("按住说话，松开发送").assertIsDisplayed()
        assertEquals(0, checks)
        assertEquals(0, requests)
        compose.mainClock.autoAdvance = false
        mic.performTouchInput { down(center) }
        compose.mainClock.advanceTimeBy(279, ignoreFrameDuration = true)
        assertEquals(0, requests)
        compose.mainClock.advanceTimeBy(1, ignoreFrameDuration = true)
        compose.runOnIdle {
            assertEquals(1, requests)
            owner.activityResultRegistry.dispatchResult(code, true)
        }
        mic.performTouchInput { up() }
        compose.mainClock.autoAdvance = true
        mic.assertIsDisplayed()
        assertEquals(1, checks)
        compose.onNodeWithText("松开发送").assertDoesNotExist()
        compose.onNodeWithContentDescription(strings.inlineVoiceComposerPause).assertDoesNotExist()
    }
}
