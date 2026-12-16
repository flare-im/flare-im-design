package com.flare.im.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import kotlinx.coroutines.delay

/** Where the IM connection stands: the core SDK's `connection://status` phase (the Vue `FlareConnectionPhase`). */
enum class FlareConnectionPhase {
    Idle, Connecting, Syncing, Online, Switching, Reconnecting, WaitingForNetwork, ServiceUnavailable, ActionRequired,
}

/** The line's quality while online. Neither value shows anything. */
enum class FlareConnectionQuality { Good, Poor }

/** Why the core stopped and waits for the user ([FlareConnectionPhase.ActionRequired]): the reasons the notice explains. */
enum class FlareConnectionActionReason {
    Kicked, Expired, UpgradeRequired, AppUnavailable;

    /** The SDK's wire value (`kicked`, `expired`, `upgradeRequired`, `appUnavailable`). */
    val wire: String get() = name.replaceFirstChar { it.lowercase() }

    companion object {
        /** The reason [wire] names; null for any other text or none. */
        fun parse(wire: String?): FlareConnectionActionReason? = entries.firstOrNull { it.wire == wire }
    }
}

/**
 * The core SDK's connection status as the host receives it from `connection://status`: [quality] while
 * online, [progress] (0 to 1) while syncing, [attempt] (which round of the current recovery; a reconnecting
 * status at [FlareConnectionNoticeTracker.UNSTABLE_STRIP_ATTEMPT] or more raises the strip) and [nextRetryAt]
 * (epoch milliseconds on the device clock, not shown), [reason] as the SDK says it, and [developmentMode] while
 * the SDK runs on development endpoints.
 *
 * [reason] is any text: actionRequired gives kicked, expired, upgradeRequired or appUnavailable; switching
 * gives failure, drain, failback, manual or manifest; serviceUnavailable gives overloaded or unavailable;
 * reconnecting gives transportUnavailable. The notice explains only the actionRequired reasons
 * ([actionReason]); an actionRequired without one of them reads as expired. No reason moves a status to another
 * tier.
 */
@Immutable
data class FlareConnectionStatus(
    val phase: FlareConnectionPhase,
    val quality: FlareConnectionQuality? = null,
    val progress: Double? = null,
    val nextRetryAt: Long? = null,
    val attempt: Int? = null,
    val reason: String? = null,
    val developmentMode: Boolean = false,
) {
    /** The reason when it is one the notice explains; null for any other text or none. */
    val actionReason: FlareConnectionActionReason? get() = FlareConnectionActionReason.parse(reason)
}

/** What the title slot says (L1): connecting, waiting for the network, catching up. */
enum class FlareConnectionLabelText { Connecting, WaitingForNetwork, Syncing }

/** What a visible connection strip says (L2, L3). */
enum class FlareConnectionNoticeText {
    WaitingForNetwork, Reconnecting, ServiceUnavailable, Kicked, Expired, UpgradeRequired, AppUnavailable,
}

/** The action a visible strip offers; the host performs it. */
enum class FlareConnectionNoticeAction { Retry, SignIn, Update, Diagnose }

/**
 * What the connection notice shows at one moment: the title slot's [label] (null while quiet), whether the
 * strip is [visible], its [text], [tone] (neutral for every state that recovers on its own, danger for
 * actionRequired) and [action], and whether the development mode [badge] is drawn.
 */
@Immutable
data class FlareConnectionNoticeModel(
    val label: FlareConnectionLabelText? = null,
    val visible: Boolean = false,
    val text: FlareConnectionNoticeText? = null,
    val tone: FlareStatusTone? = null,
    val action: FlareConnectionNoticeAction? = null,
    val badge: Boolean = false,
) {
    companion object {
        val Hidden = FlareConnectionNoticeModel()
    }
}

/**
 * Tracks the connection status over time and answers what the notice shows, the same as the Vue, Flutter and
 * SwiftUI kits (`spec/connection-notice-vectors.json`), in levels:
 *
 * - L0: a drop that heals within [LABEL_DELAY_MS] shows nothing; online shows nothing whatever its quality;
 * - L1: an outage or a catch-up that lasts [LABEL_DELAY_MS] puts a label in the title slot ([ConnectionLabel]),
 *   kept at least [LABEL_MIN_SHOWN_MS];
 * - L2: a strip at the top of the conversation list once the network has been gone [OFFLINE_STRIP_DELAY_MS],
 *   once [UNSTABLE_STRIP_ATTEMPT] rounds have failed on a working network (with retry), or at once when the
 *   server reports itself down (with diagnose); once up it stays until the outage ends;
 * - L3: actionRequired, a danger strip at once with the way back.
 */
class FlareConnectionNoticeTracker {
    private data class Strip(val text: FlareConnectionNoticeText, val tone: FlareStatusTone, val action: FlareConnectionNoticeAction?)

    private enum class Span { Outage, CatchUp }

    private var status: FlareConnectionStatus? = null
    private var spanSince = 0L
    private var labelCarried = false
    private var labelSince: Long? = null
    private var heldLabel: FlareConnectionLabelText? = null
    private var holdUntil: Long? = null
    private var carriedStrip: Strip? = null

    /** A status arrived at [nowMs]. The same phase again replaces its fields without restarting any clock. */
    fun observe(status: FlareConnectionStatus, nowMs: Long) {
        val previous = this.status
        if (previous == null || previous.phase != status.phase) {
            val outgoing = present(nowMs)
            labelSince = if (outgoing.label == null) null else labelSince ?: (spanSince + LABEL_DELAY_MS)
            val span = spanOf(status.phase)
            if (span != spanOf(previous?.phase)) {
                spanSince = nowMs
                labelCarried = span != null && outgoing.label != null
            }
            // Only an outage's own strip carries on; a danger strip never outlives its actionRequired.
            val fromOutage = previous != null && previous.phase in OUTAGE
            carriedStrip = if (outgoing.visible && fromOutage) Strip(outgoing.text!!, outgoing.tone!!, outgoing.action) else null
            val hold = status.phase == FlareConnectionPhase.Online && outgoing.label != null
            heldLabel = if (hold) outgoing.label else null
            holdUntil = if (hold) labelSince!! + LABEL_MIN_SHOWN_MS else null
        }
        this.status = status
    }

    /** What the notice shows at [nowMs]. */
    fun present(nowMs: Long): FlareConnectionNoticeModel {
        val status = status ?: return FlareConnectionNoticeModel.Hidden
        val strip = strip(status, nowMs)
        return FlareConnectionNoticeModel(
            label = label(status, nowMs),
            visible = strip != null,
            text = strip?.text,
            tone = strip?.tone,
            action = strip?.action,
            badge = status.developmentMode,
        )
    }

    /** The next moment the presentation can change without a new status; null when it cannot. */
    fun nextChangeAt(nowMs: Long): Long? {
        val status = status ?: return null
        val candidates = mutableListOf<Long>()
        val labelAt = spanSince + LABEL_DELAY_MS
        if (spanOf(status.phase) != null && !labelCarried && nowMs < labelAt) candidates += labelAt
        val offlineAt = spanSince + OFFLINE_STRIP_DELAY_MS
        if (status.phase == FlareConnectionPhase.WaitingForNetwork && nowMs < offlineAt) candidates += offlineAt
        holdUntil?.let { if (nowMs < it) candidates += it }
        return candidates.minOrNull()
    }

    private fun label(status: FlareConnectionStatus, nowMs: Long): FlareConnectionLabelText? {
        if (spanOf(status.phase) != null) {
            if (!labelCarried && nowMs - spanSince < LABEL_DELAY_MS) return null
            return when (status.phase) {
                FlareConnectionPhase.Syncing -> FlareConnectionLabelText.Syncing
                FlareConnectionPhase.WaitingForNetwork -> FlareConnectionLabelText.WaitingForNetwork
                else -> FlareConnectionLabelText.Connecting
            }
        }
        return holdUntil?.let { if (nowMs < it) heldLabel else null }
    }

    private fun strip(status: FlareConnectionStatus, nowMs: Long): Strip? = when {
        status.phase == FlareConnectionPhase.WaitingForNetwork && nowMs - spanSince >= OFFLINE_STRIP_DELAY_MS ->
            Strip(FlareConnectionNoticeText.WaitingForNetwork, FlareStatusTone.Neutral, null)
        status.phase == FlareConnectionPhase.Reconnecting && (status.attempt ?: 0) >= UNSTABLE_STRIP_ATTEMPT ->
            Strip(FlareConnectionNoticeText.Reconnecting, FlareStatusTone.Neutral, FlareConnectionNoticeAction.Retry)
        status.phase == FlareConnectionPhase.ServiceUnavailable ->
            Strip(FlareConnectionNoticeText.ServiceUnavailable, FlareStatusTone.Neutral, FlareConnectionNoticeAction.Diagnose)
        status.phase == FlareConnectionPhase.ActionRequired -> when (status.actionReason ?: FlareConnectionActionReason.Expired) {
            FlareConnectionActionReason.Kicked ->
                Strip(FlareConnectionNoticeText.Kicked, FlareStatusTone.Danger, FlareConnectionNoticeAction.SignIn)
            FlareConnectionActionReason.Expired ->
                Strip(FlareConnectionNoticeText.Expired, FlareStatusTone.Danger, FlareConnectionNoticeAction.SignIn)
            FlareConnectionActionReason.UpgradeRequired ->
                Strip(FlareConnectionNoticeText.UpgradeRequired, FlareStatusTone.Danger, FlareConnectionNoticeAction.Update)
            FlareConnectionActionReason.AppUnavailable -> Strip(FlareConnectionNoticeText.AppUnavailable, FlareStatusTone.Danger, null)
        }
        status.phase in OUTAGE -> carriedStrip
        else -> null
    }

    companion object {
        const val LABEL_DELAY_MS = 2000L
        const val LABEL_MIN_SHOWN_MS = 1000L
        const val OFFLINE_STRIP_DELAY_MS = 5000L
        const val UNSTABLE_STRIP_ATTEMPT = 2

        private val OUTAGE = setOf(
            FlareConnectionPhase.Connecting, FlareConnectionPhase.Switching, FlareConnectionPhase.Reconnecting,
            FlareConnectionPhase.WaitingForNetwork, FlareConnectionPhase.ServiceUnavailable,
        )

        private fun spanOf(phase: FlareConnectionPhase?): Span? = when {
            phase == FlareConnectionPhase.Syncing -> Span.CatchUp
            phase in OUTAGE -> Span.Outage
            else -> null
        }
    }
}

/** The title slot's words; null while it is quiet. */
fun FlareConnectionNoticeModel.labelText(strings: FlareStrings): String? = when (label) {
    FlareConnectionLabelText.Connecting -> strings.connectionConnecting
    FlareConnectionLabelText.WaitingForNetwork -> strings.connectionWaiting
    FlareConnectionLabelText.Syncing -> strings.connectionSyncing
    null -> null
}

/** What the strip says; null while it is down. */
fun FlareConnectionNoticeModel.message(strings: FlareStrings): String? = when (text) {
    FlareConnectionNoticeText.WaitingForNetwork -> strings.connectionWaitingForNetwork
    FlareConnectionNoticeText.Reconnecting -> strings.connectionReconnecting
    FlareConnectionNoticeText.ServiceUnavailable -> strings.connectionServiceUnavailable
    FlareConnectionNoticeText.Kicked -> strings.connectionKicked
    FlareConnectionNoticeText.Expired -> strings.connectionExpired
    FlareConnectionNoticeText.UpgradeRequired -> strings.connectionUpgradeRequired
    FlareConnectionNoticeText.AppUnavailable -> strings.connectionAppUnavailable
    null -> null
}

/** The action's label. */
fun FlareConnectionNoticeAction.label(strings: FlareStrings): String = when (this) {
    FlareConnectionNoticeAction.Retry -> strings.connectionRetry
    FlareConnectionNoticeAction.SignIn -> strings.connectionSignIn
    FlareConnectionNoticeAction.Update -> strings.connectionUpdate
    FlareConnectionNoticeAction.Diagnose -> strings.connectionDiagnose
}

/**
 * Feeds [status] to a [FlareConnectionNoticeTracker] and returns what it presents, waking when the
 * presentation can next change. Shared by [ConnectionNotice] (the strip) and [ConnectionLabel] (the title slot).
 */
@Composable
fun rememberConnectionNotice(status: FlareConnectionStatus?): FlareConnectionNoticeModel {
    val tracker = remember { FlareConnectionNoticeTracker() }
    var model by remember { mutableStateOf(FlareConnectionNoticeModel.Hidden) }
    LaunchedEffect(status) {
        tracker.observe(status ?: FlareConnectionStatus(FlareConnectionPhase.Idle), System.currentTimeMillis())
        while (true) {
            val now = System.currentTimeMillis()
            model = tracker.present(now)
            val wake = tracker.nextChangeAt(now) ?: break
            delay((wake - now).coerceAtLeast(0L))
        }
    }
    return model
}

/**
 * The connection label (L1) for a title slot. Spec: IM/ConnectionLabel (`ConnectionLabel`).
 *
 * The host hands in the core SDK's connection status as it arrives; once an outage or a catch-up has lasted two
 * seconds it says 连接中… / 等待网络… / 收取中… with the [ConversationSyncStatus] ring, and keeps it at least a
 * second ([FlareConnectionNoticeTracker]). While quiet it draws [content], the slot's own content, so the swap
 * keeps the slot's height and never moves the page.
 */
@Composable
fun ConnectionLabel(status: FlareConnectionStatus?, content: @Composable () -> Unit = {}) {
    val strings = LocalFlareStrings.current
    val view = LocalView.current
    val words = rememberConnectionNotice(status).labelText(strings)
    LaunchedEffect(words) { if (words != null) view.announceForAccessibility(words) }
    if (words != null) ConversationSyncStatus(words) else content()
}

/** The strip's one-line height: the action target and the strip padding, whatever the words and action. */
val FlareConnectionStripHeight = FlareSizes.touchTarget + FlareSizes.spacingSm * 2

/**
 * The connection strip (L2, L3) an app places once, at the top of the conversation list. Spec:
 * IM/ConnectionNotice (`ConnectionNotice`).
 *
 * The host hands in the core SDK's connection status as it arrives; what shows when is
 * [FlareConnectionNoticeTracker]'s call; the title slot's label (L1) is [ConnectionLabel]. The strip is one line
 * of [FlareConnectionStripHeight] whatever its words and action, and opens and closes with a height transition of
 * [FlareMotion.normal] (none under reduced motion), so it moves the list once per outage. An action is drawn only
 * when the host passes its handler: [onRetry] (the SDK's `connection.reconnectNow`), [onSignIn], [onUpdate],
 * [onDiagnose]. The words are announced when they change.
 */
@Composable
fun ConnectionNotice(
    status: FlareConnectionStatus?,
    floating: Boolean = false,
    onRetry: (() -> Unit)? = null,
    onSignIn: (() -> Unit)? = null,
    onUpdate: (() -> Unit)? = null,
    onDiagnose: (() -> Unit)? = null,
) {
    val strings = LocalFlareStrings.current
    val colors = flareColors()
    val view = LocalView.current
    val model = rememberConnectionNotice(status)
    val spoken = if (model.visible) model.message(strings) else null
    LaunchedEffect(spoken) { if (spoken != null) view.announceForAccessibility(spoken) }
    val perform = when (model.action) {
        FlareConnectionNoticeAction.Retry -> onRetry
        FlareConnectionNoticeAction.SignIn -> onSignIn
        FlareConnectionNoticeAction.Update -> onUpdate
        FlareConnectionNoticeAction.Diagnose -> onDiagnose
        null -> null
    }
    // The strip keeps drawing its last words while it closes (a plain holder: no state write in composition).
    val last = remember { arrayOf(model) }
    if (model.visible) last[0] = model
    val shown = last[0]
    val reducedMotion = flareReducedMotion()
    Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
        if (model.badge) {
            Text(
                strings.connectionDevelopmentMode,
                color = colors.warningText,
                fontSize = FlareSizes.fontSizeXs,
                fontWeight = FontWeight.Medium,
                modifier = Modifier
                    .clip(RoundedCornerShape(FlareSizes.radiusFull))
                    .background(colors.warning.copy(alpha = FlareOpacity.tintWeak))
                    .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacing3xs),
            )
        }
        AnimatedVisibility(
            visible = model.visible,
            enter = expandVertically(if (reducedMotion) snap() else tween(FlareMotion.normal, easing = FlareMotion.normalEasing)),
            exit = shrinkVertically(if (reducedMotion) snap() else tween(FlareMotion.normal, easing = FlareMotion.normalEasing)),
        ) {
            StatusBanner(
                text = shown.message(strings) ?: "",
                tone = shown.tone ?: FlareStatusTone.Neutral,
                pulse = shown.tone == FlareStatusTone.Neutral,
                actionText = if (perform != null) shown.action?.label(strings) else null,
                onAction = perform,
                floating = floating,
                // Above the list, the strip runs across the pane, not a card in it.
                strip = !floating,
                maxLines = 1,
                modifier = if (floating) Modifier else Modifier.fillMaxWidth().height(FlareConnectionStripHeight),
            )
        }
    }
}
