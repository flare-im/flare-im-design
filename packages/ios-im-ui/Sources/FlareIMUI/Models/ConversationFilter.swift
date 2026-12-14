/// The filters a host can apply to the inbox. Unread counts muted rows as well.
public enum FlareConversationFilter: String, CaseIterable, Sendable {
    case all
    case unread
    case mentioned

    /// Whether a row currently matches, independent of which chat the reader has open.
    public func matches(_ row: ConversationRowData) -> Bool {
        switch self {
        case .all: return true
        case .unread: return row.hasUnread
        case .mentioned: return row.mentioned
        }
    }

    /// Count actual matches only. The all tab has no badge.
    public func badge(_ rows: [ConversationRowData]) -> Int? {
        guard self != .all else { return nil }
        return rows.lazy.filter(matches).count
    }
}

/// Keeps the source order, including the chat opened under the filter even after it becomes read.
/// The host replaces retainedId on opening another chat and clears it on every filter selection.
public func filterConversations(_ rows: [ConversationRowData], filter: FlareConversationFilter,
                                retainedId: String? = nil) -> [ConversationRowData] {
    guard filter != .all else { return rows }
    return rows.filter { $0.id == retainedId || filter.matches($0) }
}

/// Scope narrows the inbox before unread and mention counts are computed.
public enum FlareConversationScope: String, CaseIterable, Sendable {
    case all, direct, group, muted

    func label(_ copy: FlareAppStrings, active: Bool) -> String {
        switch self {
        case .all: return copy.chatsScopeAll
        case .direct: return active ? copy.chatsScopeDirectOnly : copy.chatsScopeDirect
        case .group: return active ? copy.chatsScopeGroupsOnly : copy.chatsScopeGroups
        case .muted: return copy.chatsScopeMuted
        }
    }

    public func matches(_ row: ConversationRowData) -> Bool {
        switch self {
        case .all: return true
        case .group: return row.kind == .group
        case .direct: return row.kind == .single
        case .muted: return row.muted
        }
    }
}
