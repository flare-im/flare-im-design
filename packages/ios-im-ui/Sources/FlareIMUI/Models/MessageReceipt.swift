import Foundation

// The receipt the core SDK projects for a message (MessageReceiptView {status, readSummary?}) and the row's
// accessible name (docs/message-surface-and-meta.md C3 / §6). Pure rules, run against
// spec/message-receipt-vectors.json by all four kits; the views only draw what these return.

/// The SDK's group read summary of the viewer's own message (`MessageReceiptView.readSummary`). There is none in
/// single chats, for incoming messages, above the large-group threshold and while the SDK has no data.
public struct FlareMessageReadSummary: Equatable, Hashable, Sendable {
    public let readCount: Int
    public let unreadCount: Int
    public let total: Int
    public init(readCount: Int, unreadCount: Int, total: Int) {
        self.readCount = readCount; self.unreadCount = unreadCount; self.total = total
    }
}

/// The outgoing mark beside the time, or the failure badge outside the message.
public enum FlareMessageReceiptMark: String, Sendable {
    case dots, clock, check, doubleCheck, failed, ring
}

/// A ring always holds the SDK's complete, consistent counts. A missing or invalid
/// summary must not turn into an empty ring or an entry into the member list.
public struct FlareMessageReadRing: Equatable, Sendable {
    public enum State: String, Sendable { case none, partial, all }

    public let summary: FlareMessageReadSummary

    init?(_ summary: FlareMessageReadSummary) {
        // Subtract only after checking both operands, so malformed counts cannot overflow.
        guard summary.total > 0, summary.readCount >= 0, summary.unreadCount >= 0,
              summary.total - summary.readCount == summary.unreadCount else { return nil }
        self.summary = summary
    }

    public var state: State {
        if summary.readCount == 0 { return .none }
        return summary.unreadCount == 0 ? .all : .partial
    }

    public var fraction: Double { Double(summary.readCount) / Double(summary.total) }

    public func label(_ strings: FlareStrings) -> String {
        if state == .all { return strings.messageReadSummaryAllRead }
        return strings.messageReadRing
            .replacingOccurrences(of: "{read}", with: String(summary.readCount))
            .replacingOccurrences(of: "{unread}", with: String(summary.unreadCount))
    }

    public func buttonLabel(_ strings: FlareStrings, locale: Locale) -> String {
        label(strings) + flareListSeparator(locale) + strings.messageReadRingOpen
    }
}

/// A status omits the ring, a ring replaces the status and incoming rows show neither.
public struct FlareMessageReceiptPresentation: Equatable, Sendable {
    let status: FlareMessageDeliveryStatus?
    public let ring: FlareMessageReadRing?

    public var mark: FlareMessageReceiptMark? {
        if ring != nil { return .ring }
        switch status {
        case .pending: return .dots
        case .sending: return .clock
        case .sent: return .check
        case .read: return .doubleCheck
        case .failed: return .failed
        case nil: return nil
        }
    }
}

/// Only sent or read group messages can show a ring. Without one, a group
/// receipt says nothing about individual readers and falls back to sent.
public func flareMessageReceiptPresentation(conversationKind: FlareConversationKind, isSelf: Bool,
                                            status: FlareMessageDeliveryStatus,
                                            readSummary: FlareMessageReadSummary?) -> FlareMessageReceiptPresentation {
    guard isSelf else { return .init(status: nil, ring: nil) }
    guard conversationKind == .group, status == .sent || status == .read else {
        return .init(status: status, ring: nil)
    }
    if let ring = readSummary.flatMap(FlareMessageReadRing.init) {
        return .init(status: nil, ring: ring)
    }
    return .init(status: .sent, ring: nil)
}

public func flareMessageStatusText(_ status: FlareMessageDeliveryStatus, strings: FlareStrings,
                                   resendDisabledReason: String? = nil) -> String {
    switch status {
    case .pending: return strings.messagePending
    case .sending: return strings.messageSending
    case .sent: return strings.messageSent
    case .read: return strings.messagePeerRead
    case .failed: return resendDisabledReason ?? strings.messageSendFailedRetry
    }
}

/// The locale's list separator.
public func flareListSeparator(_ locale: Locale) -> String {
    locale.identifier.lowercased().hasPrefix("zh") ? "，" : ", "
}

/// The row reads the same projection as the visible receipt. The action to open a
/// ring is announced separately from these counts.
public func flareMessageAccessibilityLabel(sender: String, preview: String, time: String, isSelf: Bool,
                                           status: FlareMessageDeliveryStatus,
                                           conversationKind: FlareConversationKind = .single,
                                           readSummary: FlareMessageReadSummary? = nil,
                                           strings: FlareStrings, locale: Locale,
                                           resendDisabledReason: String? = nil) -> String {
    var parts = [sender, preview, time]
    let receipt = flareMessageReceiptPresentation(conversationKind: conversationKind, isSelf: isSelf,
                                                  status: status, readSummary: readSummary)
    if let ring = receipt.ring {
        parts.append(ring.label(strings))
    } else if let shown = receipt.status {
        parts.append(flareMessageStatusText(shown, strings: strings, resendDisabledReason: resendDisabledReason))
    }
    return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        .joined(separator: flareListSeparator(locale))
}
