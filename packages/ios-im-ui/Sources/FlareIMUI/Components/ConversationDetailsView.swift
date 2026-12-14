import SwiftUI

/// Connection-status tone — spec union `'ok' | 'warn' | 'error'`.
public enum FlareConnectionTone: Sendable {
    case ok, warn, error
}

/// The conversation info/settings panel — counts, connection state, and
/// per-conversation actions. Spec: Conversation/ConversationDetails
/// (`ConversationDetailsView`).
/// Localizable row labels for ``ConversationDetailsView``. Defaults keep today's English copy.
public struct FlareConversationDetailsLabels: Sendable {
    public var messages: String?
    public var mute: String?
    public var pin: String?
    public var markRead: String?
    public var markUnread: String?
    public var sync: String?
    public var archive: String?
    public var unarchive: String?
    public var clearHistory: String?
    public var delete: String?

    public init(
        messages: String? = nil,
        mute: String? = nil,
        pin: String? = nil,
        markRead: String? = nil,
        markUnread: String? = nil,
        sync: String? = nil,
        archive: String? = nil,
        unarchive: String? = nil,
        clearHistory: String? = nil,
        delete: String? = nil
    ) {
        self.messages = messages
        self.mute = mute
        self.pin = pin
        self.markRead = markRead
        self.markUnread = markUnread
        self.sync = sync
        self.archive = archive
        self.unarchive = unarchive
        self.clearHistory = clearHistory
        self.delete = delete
    }
}

public extension FlareConversationDetailsLabels {
    /// Every label filled in: an explicit label wins, otherwise the `flareStrings` provider.
    struct Resolved: Sendable {
        public let messages: String
        public let mute: String
        public let pin: String
        public let markRead: String
        public let markUnread: String
        public let sync: String
        public let archive: String
        public let unarchive: String
        public let clearHistory: String
        public let delete: String
    }
    func resolve(_ strings: FlareStrings) -> Resolved {
        Resolved(
            messages: messages ?? strings.conversationDetailsMessages,
            mute: mute ?? strings.conversationDetailsMute,
            pin: pin ?? strings.conversationDetailsPin,
            markRead: markRead ?? strings.conversationDetailsMarkRead,
            markUnread: markUnread ?? strings.conversationDetailsMarkUnread,
            sync: sync ?? strings.conversationDetailsSync,
            archive: archive ?? strings.conversationDetailsArchive,
            unarchive: unarchive ?? strings.conversationDetailsUnarchive,
            clearHistory: clearHistory ?? strings.conversationDetailsClearHistory,
            delete: delete ?? strings.conversationDetailsDelete
        )
    }
}

public struct ConversationDetailsView: View {
    private let conversation: FlareConversationSummary
    private let labels: FlareConversationDetailsLabels
    private let connectionText: String?
    private let connectionTone: FlareConnectionTone
    private let tone: FlareStatusTone?
    private let messageCount: Int?

    private let onMute: ((Bool) -> Void)?
    private let onPin: ((Bool) -> Void)?
    private let onArchive: (() -> Void)?
    private let onClearHistory: (() -> Void)?
    private let onDelete: (() -> Void)?
    private let onMarkRead: (() -> Void)?
    private let onMarkUnread: (() -> Void)?
    private let onSync: (() -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @State private var muted: Bool
    @State private var pinned: Bool

    public init(
        conversation: FlareConversationSummary,
        labels: FlareConversationDetailsLabels = FlareConversationDetailsLabels(),
        connectionText: String? = nil,
        connectionTone: FlareConnectionTone = .ok,
        tone: FlareStatusTone? = nil,
        messageCount: Int? = nil,
        onMute: ((Bool) -> Void)? = nil,
        onPin: ((Bool) -> Void)? = nil,
        onArchive: (() -> Void)? = nil,
        onClearHistory: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil,
        onMarkRead: (() -> Void)? = nil,
        onMarkUnread: (() -> Void)? = nil,
        onSync: (() -> Void)? = nil
    ) {
        self.conversation = conversation
        self.labels = labels
        self.connectionText = connectionText
        self.connectionTone = connectionTone
        self.tone = tone
        self.messageCount = messageCount
        self.onMute = onMute
        self.onPin = onPin
        self.onArchive = onArchive
        self.onClearHistory = onClearHistory
        self.onDelete = onDelete
        self.onMarkRead = onMarkRead
        self.onMarkUnread = onMarkUnread
        self.onSync = onSync
        _muted = State(initialValue: conversation.muted)
        _pinned = State(initialValue: conversation.pinned)
    }

    private var copy: FlareConversationDetailsLabels.Resolved { labels.resolve(strings) }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        ScrollView {
            VStack(spacing: 0) {
                FlareSectionTitle(title: conversation.title)
                if conversation.kind == .group, let count = conversation.memberCount {
                    FlareSectionTitle(title: strings.memberCount(count))
                }
                if let text = connectionText, !text.isEmpty {
                    HStack(spacing: FlareSizes.spacingSm) {
                        Circle().fill(toneColor(colors)).frame(width: 8, height: 8)
                        Text(text).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textSecondary)
                    }
                    .padding(.horizontal, FlareSizes.controlPadXMd)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                SettingsListView(sections: [.init(items: rows)], onToggle: { row, value in
                    switch row.key {
                    case "mute": muted = value; onMute?(value)
                    case "pin": pinned = value; onPin?(value)
                    default: break
                    }
                }, onSelect: { row in
                    switch row.key {
                    case "read": onMarkRead?()
                    case "mark-unread": onMarkUnread?()
                    case "refresh": onSync?()
                    case "archive", "unarchive": onArchive?()
                    case "clear-history": onClearHistory?()
                    case "delete": onDelete?()
                    default: break
                    }
                }, scrollable: false)
            }
            .frame(maxWidth: FlareSizes.readableWidth)
        }
        .background(colors.bgPrimary)
    }

    private var rows: [FlareSettingsItem] {
        var rows = [FlareSettingsItem]()
        if let count = messageCount {
            rows.append(.init(key: "messages", label: copy.messages, icon: "chats", kind: .value, detail: String(count)))
        }
        if onMute != nil { rows.append(.init(key: "mute", label: copy.mute, icon: "mute", kind: .toggle, value: muted)) }
        if onPin != nil { rows.append(.init(key: "pin", label: copy.pin, icon: "pin", kind: .toggle, value: pinned)) }
        if onMarkRead != nil { rows.append(.init(key: "read", label: copy.markRead, icon: "read", kind: .action)) }
        if onMarkUnread != nil { rows.append(.init(key: "mark-unread", label: copy.markUnread, icon: "mark-unread", kind: .action)) }
        if onSync != nil { rows.append(.init(key: "refresh", label: copy.sync, icon: "refresh", kind: .action)) }
        if onArchive != nil {
            let key = conversation.archived ? "unarchive" : "archive"
            rows.append(.init(key: key, label: conversation.archived ? copy.unarchive : copy.archive, icon: key, kind: .action))
        }
        if onClearHistory != nil { rows.append(.init(key: "clear-history", label: copy.clearHistory, icon: "clear-history", kind: .action)) }
        if onDelete != nil { rows.append(.init(key: "delete", label: copy.delete, icon: "delete", kind: .action, danger: true)) }
        return rows
    }

    private func toneColor(_ colors: FlareColors) -> Color {
        if let tone {
            return statusToneColor(colors, tone)
        }
        switch connectionTone {
        case .ok: return colors.success
        case .warn: return colors.warning
        case .error: return colors.error
        }
    }

    private func statusToneColor(_ colors: FlareColors, _ tone: FlareStatusTone) -> Color {
        switch tone {
        case .info: return colors.primary
        case .success: return colors.success
        case .warning: return colors.warning
        case .danger: return colors.error
        case .neutral: return colors.textSecondary
        }
    }
}
