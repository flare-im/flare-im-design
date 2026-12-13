import 'package:flutter/foundation.dart';

/// The host's restore outcome (spec/restore-screen-vectors.json). It comes
/// from the real restore result, never from a page timer: [restoring] while
/// the identity is not known yet, [ready] once restored, [signedOut] with no
/// saved identity, [retryable] after an attempt that can be tried again,
/// [expired] once an authoritative result says the session is no longer
/// valid.
enum FlareRestoreState { restoring, ready, signedOut, retryable, expired }

/// What the app draws for a restore outcome: [none] shows the destination,
/// [signIn] the sign-in page; the others are [FlareRestoreScreenView].
enum FlareRestoreScreenKind {
  none,
  signIn,
  restore,
  restoreFailed,
  sessionExpired,
}

/// The status line (or error title) of a restore screen; app copy `restore.*`.
enum FlareRestoreStatus {
  restoreInProgress,
  restoreSlow,
  restoreFailedTitle,
  sessionExpiredTitle,
}

/// The one action a restore error page offers.
enum FlareRestoreAction { retry, signIn }

/// How long restoring runs before its line says it is slow. It only changes
/// the line: restoring never offers retry while the attempt runs.
const flareRestoreSlowAfter = Duration(seconds: 10);

@immutable
class FlareRestoreScreen {
  const FlareRestoreScreen(this.kind, {this.status, this.action});

  final FlareRestoreScreenKind kind;
  final FlareRestoreStatus? status;
  final FlareRestoreAction? action;

  @override
  bool operator ==(Object other) =>
      other is FlareRestoreScreen &&
      other.kind == kind &&
      other.status == status &&
      other.action == action;

  @override
  int get hashCode => Object.hash(kind, status, action);
}

/// Maps the restore outcome [state], [elapsed] since the attempt began, to
/// the screen (`resolveRestoreScreen` of the shared vectors).
FlareRestoreScreen flareResolveRestoreScreen(
  FlareRestoreState state,
  Duration elapsed,
) => switch (state) {
  FlareRestoreState.ready => const FlareRestoreScreen(
    FlareRestoreScreenKind.none,
  ),
  FlareRestoreState.signedOut => const FlareRestoreScreen(
    FlareRestoreScreenKind.signIn,
  ),
  FlareRestoreState.restoring => FlareRestoreScreen(
    FlareRestoreScreenKind.restore,
    status: elapsed >= flareRestoreSlowAfter
        ? FlareRestoreStatus.restoreSlow
        : FlareRestoreStatus.restoreInProgress,
  ),
  FlareRestoreState.retryable => const FlareRestoreScreen(
    FlareRestoreScreenKind.restoreFailed,
    status: FlareRestoreStatus.restoreFailedTitle,
    action: FlareRestoreAction.retry,
  ),
  FlareRestoreState.expired => const FlareRestoreScreen(
    FlareRestoreScreenKind.sessionExpired,
    status: FlareRestoreStatus.sessionExpiredTitle,
    action: FlareRestoreAction.signIn,
  ),
};
