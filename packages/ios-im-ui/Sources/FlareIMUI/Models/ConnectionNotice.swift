import Foundation

/// Where the IM connection stands: the core SDK's `connection://status` phase (Vue `FlareConnectionPhase`).
public enum FlareConnectionPhase: String, Sendable, CaseIterable {
    case idle, connecting, syncing, online, switching, reconnecting, waitingForNetwork, serviceUnavailable,
         actionRequired
}

/// The line's quality while online. Neither value shows anything.
public enum FlareConnectionQuality: String, Sendable {
    case good, poor
}

/// Why the core stopped and waits for the user (actionRequired): the reasons the notice explains.
public enum FlareConnectionActionReason: String, Sendable, CaseIterable {
    case kicked, expired, upgradeRequired, appUnavailable
}

/// The core SDK's connection status as the host receives it from `connection://status`.
public struct FlareConnectionStatus: Equatable, Sendable {
    public var phase: FlareConnectionPhase
    /// online: the line's quality.
    public var quality: FlareConnectionQuality?
    /// SDK input only. The shell owns the compact syncing label.
    public var progress: Double?
    /// reconnecting: when the next attempt starts, epoch milliseconds on the device clock. Not shown.
    public var nextRetryAt: Int64?
    /// reconnecting: which round of the current recovery; at
    /// ``FlareConnectionNoticeTracker/unstableStripAttempt`` or more the strip comes up. Not shown.
    public var attempt: Int?
    /// Why, as the SDK says it: actionRequired gives kicked, expired, upgradeRequired or appUnavailable;
    /// switching gives failure, drain, failback, manual or manifest; serviceUnavailable gives overloaded or
    /// unavailable; reconnecting gives transportUnavailable. Any text is accepted. The notice explains only the
    /// actionRequired reasons (``actionReason``); an actionRequired without one of them reads as expired. No
    /// reason moves a status to another tier.
    public var reason: String?
    /// The SDK runs on development endpoints: the notice wears a 开发模式 badge in every phase.
    public var developmentMode: Bool

    public init(phase: FlareConnectionPhase, quality: FlareConnectionQuality? = nil, progress: Double? = nil,
                nextRetryAt: Int64? = nil, attempt: Int? = nil, reason: String? = nil,
                developmentMode: Bool = false) {
        self.phase = phase; self.quality = quality; self.progress = progress; self.nextRetryAt = nextRetryAt
        self.attempt = attempt; self.reason = reason; self.developmentMode = developmentMode
    }

    /// The reason when it is one the notice explains (kicked, expired, upgradeRequired, appUnavailable);
    /// nil for any other text or none.
    public var actionReason: FlareConnectionActionReason? {
        reason.flatMap(FlareConnectionActionReason.init(rawValue:))
    }
}

/// What the title slot says (L1): connecting, waiting for the network, catching up.
public enum FlareConnectionLabelText: String, Sendable, CaseIterable {
    case connecting, waitingForNetwork, syncing
}

/// What a visible connection strip says (L2, L3).
public enum FlareConnectionNoticeText: String, Sendable, CaseIterable {
    case waitingForNetwork, reconnecting, serviceUnavailable
    case kicked, expired, upgradeRequired, appUnavailable
}

/// The action a visible strip offers; the host performs it.
public enum FlareConnectionNoticeAction: String, Sendable, CaseIterable {
    case retry, signIn, update, diagnose
}

/// Only a connection that requires the user's intervention is a danger strip.
public enum FlareConnectionNoticeTone: String, Sendable {
    case neutral, danger
}

/// What the connection notice shows at one moment: the title slot's `label` (nil while quiet), whether the
/// strip is `visible`, its `text`, `tone` and `action`, and whether the development mode `badge` is drawn.
public struct FlareConnectionNoticeModel: Equatable, Sendable {
    public var label: FlareConnectionLabelText?
    public var visible: Bool
    public var text: FlareConnectionNoticeText?
    public var tone: FlareConnectionNoticeTone?
    public var action: FlareConnectionNoticeAction?
    /// Draw the development mode badge.
    public var badge: Bool

    public init(label: FlareConnectionLabelText? = nil, visible: Bool = false, text: FlareConnectionNoticeText? = nil,
                tone: FlareConnectionNoticeTone? = nil, action: FlareConnectionNoticeAction? = nil, badge: Bool = false) {
        self.label = label; self.visible = visible; self.text = text; self.tone = tone
        self.action = action; self.badge = badge
    }

    static let hidden = FlareConnectionNoticeModel()
}

/// Tracks the connection status over time and answers what the notice shows, the same as the Vue, Flutter
/// and Compose kits (`spec/connection-notice-vectors.json`), in levels:
///
/// - L0: a drop that heals within ``labelDelayMs`` shows nothing; online shows nothing whatever its quality.
/// - L1: an outage or a catch-up that lasts ``labelDelayMs`` puts a label in the title slot
///   (``ConnectionLabel``), kept at least ``labelMinShownMs``.
/// - L2: a strip at the top of the conversation list once the network has been gone ``offlineStripDelayMs``,
///   once ``unstableStripAttempt`` rounds have failed on a working network (with retry), or at once when the
///   server reports itself down (with diagnose); once up it stays until the outage ends.
/// - L3: actionRequired, a danger strip at once with the way back.
public final class FlareConnectionNoticeTracker {
    public static let labelDelayMs: Int64 = 2000
    public static let labelMinShownMs: Int64 = 1000
    public static let offlineStripDelayMs: Int64 = 5000
    public static let unstableStripAttempt = 2

    private struct Strip: Equatable {
        let text: FlareConnectionNoticeText
        let tone: FlareConnectionNoticeTone
        let action: FlareConnectionNoticeAction?
    }

    private enum Span { case outage, catchUp }

    private static let outage: Set<FlareConnectionPhase> = [
        .connecting, .switching, .reconnecting, .waitingForNetwork, .serviceUnavailable,
    ]

    private static func span(_ phase: FlareConnectionPhase?) -> Span? {
        guard let phase else { return nil }
        if phase == .syncing { return .catchUp }
        return outage.contains(phase) ? .outage : nil
    }

    private var status: FlareConnectionStatus?
    private var spanSince: Int64 = 0
    private var labelCarried = false
    private var labelSince: Int64?
    private var heldLabel: FlareConnectionLabelText?
    private var holdUntil: Int64?
    private var carriedStrip: Strip?

    public init() {}

    /// A status arrived at `nowMs`. The same phase again replaces its fields without restarting any clock.
    public func observe(_ status: FlareConnectionStatus, nowMs: Int64) {
        let previous = self.status
        if previous?.phase != status.phase {
            let outgoing = present(nowMs: nowMs)
            labelSince = outgoing.label == nil ? nil : (labelSince ?? spanSince + Self.labelDelayMs)
            let span = Self.span(status.phase)
            if span != Self.span(previous?.phase) {
                spanSince = nowMs
                labelCarried = span != nil && outgoing.label != nil
            }
            // Only an outage's own strip carries on; a danger strip never outlives its actionRequired.
            let fromOutage = previous.map { Self.outage.contains($0.phase) } ?? false
            if outgoing.visible, fromOutage, let text = outgoing.text, let tone = outgoing.tone {
                carriedStrip = Strip(text: text, tone: tone, action: outgoing.action)
            } else {
                carriedStrip = nil
            }
            let hold = status.phase == .online && outgoing.label != nil
            heldLabel = hold ? outgoing.label : nil
            holdUntil = hold ? labelSince.map { $0 + Self.labelMinShownMs } : nil
        }
        self.status = status
    }

    /// What the notice shows at `nowMs`.
    public func present(nowMs: Int64) -> FlareConnectionNoticeModel {
        guard let status else { return .hidden }
        let strip = strip(status, nowMs: nowMs)
        return FlareConnectionNoticeModel(label: label(status, nowMs: nowMs), visible: strip != nil, text: strip?.text,
                                          tone: strip?.tone, action: strip?.action, badge: status.developmentMode)
    }

    /// The next moment the presentation can change without a new status; nil when it cannot.
    public func nextChangeAt(nowMs: Int64) -> Int64? {
        guard let status else { return nil }
        var candidates: [Int64] = []
        let labelAt = spanSince + Self.labelDelayMs
        if Self.span(status.phase) != nil, !labelCarried, nowMs < labelAt { candidates.append(labelAt) }
        let offlineAt = spanSince + Self.offlineStripDelayMs
        if status.phase == .waitingForNetwork, nowMs < offlineAt { candidates.append(offlineAt) }
        if let holdUntil, nowMs < holdUntil { candidates.append(holdUntil) }
        return candidates.min()
    }

    private func label(_ status: FlareConnectionStatus, nowMs: Int64) -> FlareConnectionLabelText? {
        if Self.span(status.phase) != nil {
            if !labelCarried, nowMs - spanSince < Self.labelDelayMs { return nil }
            switch status.phase {
            case .syncing: return .syncing
            case .waitingForNetwork: return .waitingForNetwork
            default: return .connecting
            }
        }
        if let holdUntil, nowMs < holdUntil { return heldLabel }
        return nil
    }

    private func strip(_ status: FlareConnectionStatus, nowMs: Int64) -> Strip? {
        switch status.phase {
        case .waitingForNetwork where nowMs - spanSince >= Self.offlineStripDelayMs:
            return Strip(text: .waitingForNetwork, tone: .neutral, action: nil)
        case .reconnecting where (status.attempt ?? 0) >= Self.unstableStripAttempt:
            return Strip(text: .reconnecting, tone: .neutral, action: .retry)
        case .serviceUnavailable:
            return Strip(text: .serviceUnavailable, tone: .neutral, action: .diagnose)
        case .actionRequired:
            switch status.actionReason ?? .expired {
            case .kicked: return Strip(text: .kicked, tone: .danger, action: .signIn)
            case .expired: return Strip(text: .expired, tone: .danger, action: .signIn)
            case .upgradeRequired: return Strip(text: .upgradeRequired, tone: .danger, action: .update)
            case .appUnavailable: return Strip(text: .appUnavailable, tone: .danger, action: nil)
            }
        default:
            return Self.outage.contains(status.phase) ? carriedStrip : nil
        }
    }
}

public extension FlareConnectionNoticeModel {
    /// The title slot's words; nil while it is quiet.
    func labelText(_ strings: FlareStrings) -> String? {
        switch label {
        case .connecting: return strings.connectionConnecting
        case .waitingForNetwork: return strings.connectionWaiting
        case .syncing: return strings.connectionSyncing
        case nil: return nil
        }
    }

    /// What the strip says; nil while it is down.
    func message(_ strings: FlareStrings) -> String? {
        switch text {
        case .waitingForNetwork: return strings.connectionWaitingForNetwork
        case .reconnecting: return strings.connectionReconnecting
        case .serviceUnavailable: return strings.connectionServiceUnavailable
        case .kicked: return strings.connectionKicked
        case .expired: return strings.connectionExpired
        case .upgradeRequired: return strings.connectionUpgradeRequired
        case .appUnavailable: return strings.connectionAppUnavailable
        case nil: return nil
        }
    }
}

public extension FlareConnectionNoticeAction {
    /// The action's label in `strings`.
    func label(_ strings: FlareStrings) -> String {
        switch self {
        case .retry: return strings.connectionRetry
        case .signIn: return strings.connectionSignIn
        case .update: return strings.connectionUpdate
        case .diagnose: return strings.connectionDiagnose
        }
    }
}
