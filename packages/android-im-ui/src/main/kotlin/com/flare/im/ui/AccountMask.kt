package com.flare.im.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** Only the eye may request this host verification. Never run it as an ordinary page action. */
const val ACCOUNT_REVEAL_BALANCE_ACTION = "revealBalance"

/** The only owner of a verified display. Nothing enters the page data, saved state or an action payload. */
internal class AccountMask {
    private var generation = 0L
    var verified by mutableStateOf<PluginViewModel?>(null)
        private set
    var verifying by mutableStateOf(false)
        private set
    val hidden get() = verified == null

    fun hide() {
        generation++
        verified = null
        verifying = false
    }

    suspend fun reveal(masked: PluginViewModel, verify: suspend (PluginViewModel) -> PluginViewModel?) {
        if (verifying || !hidden || !masked.available) return
        val ticket = ++generation
        verifying = true
        try {
            val result = verify(masked)
            if (ticket == generation) verified = result?.takeIf { it.available }
        } finally {
            if (ticket == generation) verifying = false
        }
    }
}

internal class AccountBalance(
    val view: PluginViewModel,
    val hidden: Boolean,
    val enabled: Boolean,
    val toggle: () -> Unit,
)

@Composable
internal fun rememberAccountBalance(
    masked: PluginViewModel,
    viewerId: String?,
    revision: Long?,
    visible: Boolean,
    busy: Boolean,
    verify: (suspend (PluginViewModel) -> PluginViewModel?)?,
): AccountBalance {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val scope = rememberCoroutineScope()
    val mask = remember(masked, viewerId, revision, visible, verify != null, lifecycle) { AccountMask() }
    var resumed by remember(lifecycle) { mutableStateOf(lifecycle.currentState == Lifecycle.State.RESUMED) }
    DisposableEffect(lifecycle, mask) {
        val observer = LifecycleEventObserver { _, event ->
            resumed = lifecycle.currentState == Lifecycle.State.RESUMED
            if (event == Lifecycle.Event.ON_PAUSE) mask.hide()
        }
        lifecycle.addObserver(observer)
        onDispose {
            lifecycle.removeObserver(observer)
            mask.hide()
        }
    }
    val canReveal = visible && resumed && !busy && !mask.verifying && verify != null && masked.available
    val active by rememberUpdatedState(mask)
    val allowed by rememberUpdatedState(canReveal)
    val hidden = mask.hidden
    return AccountBalance(mask.verified ?: masked, hidden, !hidden || canReveal) {
        if (!scope.isActive || active !== mask || hidden != mask.hidden) return@AccountBalance
        if (!mask.hidden) mask.hide()
        else if (allowed && verify != null && lifecycle.currentState == Lifecycle.State.RESUMED) {
            scope.launch(start = CoroutineStart.UNDISPATCHED) { mask.reveal(masked, verify) }
        }
    }
}
