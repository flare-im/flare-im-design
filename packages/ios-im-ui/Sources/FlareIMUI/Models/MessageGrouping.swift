import Foundation

// Every message carries its own avatar, name and surface (spec/message-grouping-vectors.json).
public enum MessageAvatarPlacement: String, Sendable { case leading, trailing }

public struct MessageRowPresentation: Equatable, Sendable {
    public let showAvatar: Bool
    public let reserveAvatarSpace: Bool
    public let showSenderName: Bool
    public let avatarPlacement: MessageAvatarPlacement
    /// Draw the bubble tail: every bubble surface. Bare media and cards never draw one.
    public let tail: Bool

    public init(
        showAvatar: Bool = false,
        reserveAvatarSpace: Bool = false,
        showSenderName: Bool = false,
        avatarPlacement: MessageAvatarPlacement = .leading,
        tail: Bool = true
    ) {
        self.showAvatar = showAvatar; self.reserveAvatarSpace = reserveAvatarSpace
        self.showSenderName = showSenderName; self.avatarPlacement = avatarPlacement; self.tail = tail
    }
}

/// The timeline facts needed to lay out one row.
public struct FlareMessageGroupingItem: Equatable, Sendable {
    public let id: String
    public let senderId: String
    public let atMs: Int64
    public let surface: FlareMessageSurface
    public init(id: String, senderId: String, atMs: Int64, surface: FlareMessageSurface) {
        self.id = id; self.senderId = senderId; self.atMs = atMs; self.surface = surface
    }
}

/// The presentation options a timeline passes down (the list's `show*` parameters).
public struct FlareMessageGroupingOptions: Equatable, Sendable {
    public var showIncomingAvatar: Bool
    public var showSelfAvatar: Bool
    public var showGroupSenderName: Bool
    public init(showIncomingAvatar: Bool = true,
                showSelfAvatar: Bool = true, showGroupSenderName: Bool = true) {
        self.showIncomingAvatar = showIncomingAvatar
        self.showSelfAvatar = showSelfAvatar; self.showGroupSenderName = showGroupSenderName
    }
}

public extension FlareMessageData {
    /// This row as grouping reads it, on `surface`.
    func groupingItem(surface: FlareMessageSurface) -> FlareMessageGroupingItem {
        FlareMessageGroupingItem(id: id, senderId: senderId, atMs: sentAtMs, surface: surface)
    }
}

/// A bubble has a small top corner on the avatar side. Notices occupy the entire line.
public func messageRowPresentation(senderId: String, surface: FlareMessageSurface,
                                   currentUserId: String, groupConversation: Bool,
                                   options: FlareMessageGroupingOptions = FlareMessageGroupingOptions()) -> MessageRowPresentation {
    let own = senderId == currentUserId
    let placement: MessageAvatarPlacement = own ? .trailing : .leading
    if surface == .centered {
        return MessageRowPresentation(showAvatar: false, reserveAvatarSpace: false, showSenderName: false,
                                      avatarPlacement: placement, tail: false)
    }
    let avatarOn = own ? options.showSelfAvatar : options.showIncomingAvatar
    return MessageRowPresentation(
        showAvatar: avatarOn,
        reserveAvatarSpace: avatarOn,
        showSenderName: !own && groupConversation && options.showGroupSenderName,
        avatarPlacement: placement,
        tail: surface == .bubble
    )
}

public func messageRowPresentation(
    message: FlareMessageData,
    currentUserId: String,
    groupConversation: Bool,
    showIncomingAvatar: Bool = true,
    showSelfAvatar: Bool = true,
    showGroupSenderName: Bool = true,
    surface: FlareMessageSurface? = nil
) -> MessageRowPresentation {
    messageRowPresentation(
        senderId: message.senderId, surface: surface ?? message.surface(),
        currentUserId: currentUserId, groupConversation: groupConversation,
        options: FlareMessageGroupingOptions(showIncomingAvatar: showIncomingAvatar, showSelfAvatar: showSelfAvatar,
                                             showGroupSenderName: showGroupSenderName))
}

// MARK: - Timeline rows

/// Which tier a date label reads (vectors rules.datePill).
public enum FlareTimelineDateLabel: String, Sendable {
    case today, yesterday, monthDay, yearMonthDay
}

/// One row of the timeline, in the order the list draws them.
public enum FlareTimelineRow: Equatable, Sendable {
    /// A date label for the local day of the message at `atMs`.
    case date(atMs: Int64, label: FlareTimelineDateLabel)
    case unread
    case message(index: Int, presentation: MessageRowPresentation)
}

/// The local calendar day of an instant, as a day number: the zone's, or a fixed offset (tests pin one).
func flareLocalDay(_ ms: Int64, timeZone: TimeZone, utcOffsetMinutes: Int? = nil) -> Int {
    let seconds = TimeInterval(ms) / 1000
    let offset = utcOffsetMinutes.map { TimeInterval($0 * 60) }
        ?? TimeInterval(timeZone.secondsFromGMT(for: Date(timeIntervalSince1970: seconds)))
    return Int(((seconds + offset) / 86_400).rounded(.down))
}

private func flareLocalYear(_ ms: Int64, timeZone: TimeZone, utcOffsetMinutes: Int?) -> Int {
    var calendar = Calendar(identifier: .gregorian)
    let date = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
    calendar.timeZone = utcOffsetMinutes.flatMap { TimeZone(secondsFromGMT: $0 * 60) } ?? timeZone
    return calendar.component(.year, from: date)
}

/// The date label tier of `atMs` against `nowMs`: today, yesterday, then month and day within now's year, and the
/// year with them before it.
public func flareTimelineDateLabel(atMs: Int64, nowMs: Int64, timeZone: TimeZone = .current,
                                   utcOffsetMinutes: Int? = nil) -> FlareTimelineDateLabel {
    let day = flareLocalDay(atMs, timeZone: timeZone, utcOffsetMinutes: utcOffsetMinutes)
    let today = flareLocalDay(nowMs, timeZone: timeZone, utcOffsetMinutes: utcOffsetMinutes)
    if day == today { return .today }
    if day == today - 1 { return .yesterday }
    return flareLocalYear(atMs, timeZone: timeZone, utcOffsetMinutes: utcOffsetMinutes)
        == flareLocalYear(nowMs, timeZone: timeZone, utcOffsetMinutes: utcOffsetMinutes) ? .monthDay : .yearMonthDay
}

/// Insert the local date and then the unread marker immediately before the corresponding message.
public func flareTimelineRows(_ items: [FlareMessageGroupingItem], currentUserId: String,
                              conversationKind: FlareConversationKind, unreadFromId: String? = nil,
                              options: FlareMessageGroupingOptions = FlareMessageGroupingOptions(),
                              nowMs: Int64? = nil, timeZone: TimeZone = .current,
                              utcOffsetMinutes: Int? = nil) -> [FlareTimelineRow] {
    let now = nowMs ?? Int64((Date().timeIntervalSince1970 * 1000).rounded(.down))
    var previousDay: Int?
    var rows: [FlareTimelineRow] = []
    for (index, item) in items.enumerated() {
        if item.atMs > 0 {
            let day = flareLocalDay(item.atMs, timeZone: timeZone, utcOffsetMinutes: utcOffsetMinutes)
            if day != previousDay {
                rows.append(.date(atMs: item.atMs, label: flareTimelineDateLabel(
                    atMs: item.atMs, nowMs: now, timeZone: timeZone, utcOffsetMinutes: utcOffsetMinutes)))
            }
            previousDay = day
        }
        if !item.id.isEmpty && item.id == unreadFromId { rows.append(.unread) }
        rows.append(.message(index: index, presentation: messageRowPresentation(
            senderId: item.senderId, surface: item.surface, currentUserId: currentUserId,
            groupConversation: conversationKind == .group, options: options)))
    }
    return rows
}
