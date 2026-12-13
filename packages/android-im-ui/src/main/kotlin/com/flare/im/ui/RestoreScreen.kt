package com.flare.im.ui

/** The host's restore outcome (spec/restore-screen-vectors.json). */
enum class FlareRestoreState { Restoring, Ready, SignedOut, Retryable, Expired }

/** What the app draws for a restore outcome. */
data class FlareRestoreScreen(val kind: Kind, val status: Status? = null, val action: Action? = null) {
    enum class Kind { None, SignIn, Restore, RestoreFailed, SessionExpired }
    enum class Status { RestoreInProgress, RestoreSlow, RestoreFailedTitle, SessionExpiredTitle }
    enum class Action { Retry, SignIn }
}

/** How long restoring runs before the status line says it is slow. */
const val FLARE_RESTORE_SLOW_AFTER_MS = 10_000L

/** Maps the real restore outcome to the screen. Restoring never offers retry while the attempt runs. */
fun flareResolveRestoreScreen(state: FlareRestoreState, elapsedMs: Long): FlareRestoreScreen = when (state) {
    FlareRestoreState.Ready -> FlareRestoreScreen(FlareRestoreScreen.Kind.None)
    FlareRestoreState.SignedOut -> FlareRestoreScreen(FlareRestoreScreen.Kind.SignIn)
    FlareRestoreState.Restoring -> FlareRestoreScreen(
        FlareRestoreScreen.Kind.Restore,
        status = if (elapsedMs >= FLARE_RESTORE_SLOW_AFTER_MS) FlareRestoreScreen.Status.RestoreSlow else FlareRestoreScreen.Status.RestoreInProgress,
    )
    FlareRestoreState.Retryable -> FlareRestoreScreen(FlareRestoreScreen.Kind.RestoreFailed, FlareRestoreScreen.Status.RestoreFailedTitle, FlareRestoreScreen.Action.Retry)
    FlareRestoreState.Expired -> FlareRestoreScreen(FlareRestoreScreen.Kind.SessionExpired, FlareRestoreScreen.Status.SessionExpiredTitle, FlareRestoreScreen.Action.SignIn)
}
