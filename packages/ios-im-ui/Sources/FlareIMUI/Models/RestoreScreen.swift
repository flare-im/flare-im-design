import Foundation

/// The host supplies the outcome. A long wait carries no information about identity.
public enum FlareRestoreState: String, Sendable {
    case restoring, ready, signedOut, retryable, expired
}

/// The page, status and primary action defined in `spec/restore-screen-vectors.json`.
public struct FlareRestoreScreen: Equatable, Sendable {
    public enum Kind: String, Sendable { case none, signIn, restore, restoreFailed, sessionExpired }
    public enum Status: String, Sendable { case restoreInProgress, restoreSlow, restoreFailedTitle, sessionExpiredTitle }
    public enum Action: String, Sendable { case retry, signIn }

    public let kind: Kind
    public let status: Status?
    public let action: Action?
}

/// Seconds until the shared `slowAfterMs` threshold changes the waiting copy.
public let flareRestoreSlowAfter: TimeInterval = 10

/// Resolve a real restore outcome. Elapsed seconds affect only the status line of a running attempt.
public func flareResolveRestoreScreen(_ state: FlareRestoreState, elapsed: TimeInterval) -> FlareRestoreScreen {
    switch state {
    case .ready:
        FlareRestoreScreen(kind: .none, status: nil, action: nil)
    case .signedOut:
        FlareRestoreScreen(kind: .signIn, status: nil, action: nil)
    case .restoring:
        FlareRestoreScreen(kind: .restore, status: elapsed >= flareRestoreSlowAfter ? .restoreSlow : .restoreInProgress,
                           action: nil)
    case .retryable:
        FlareRestoreScreen(kind: .restoreFailed, status: .restoreFailedTitle, action: .retry)
    case .expired:
        FlareRestoreScreen(kind: .sessionExpired, status: .sessionExpiredTitle, action: .signIn)
    }
}
