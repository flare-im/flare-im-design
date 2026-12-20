import Foundation

/// The message a reply quotes: the composer's reply strip while writing, and the quote at the
/// top of the reply's bubble once sent. `messageId` is the quoted message's **core id** — the id the
/// core names that message by, one meaning whether or not the thread has it loaded (nil when the
/// original is unknown). The bubble's quote locates it only when it is set, and the list recognises
/// the row it points at by either of the row's two ids (``FlareMessageData/serverId``), so a host
/// never translates an id before asking ``FlareMessageListController/scrollToMessage(_:)``.
public struct FlareReplyTarget: Equatable, Sendable {
    public let senderName: String
    public let summary: String
    public let messageId: String?
    /// The quoted message's sender id: with no name, the quote reads 「用户 9876」 by its tail
    /// (``flareQuoteSenderText(_:strings:)``).
    public let senderId: String?
    /// The core's projected name for the quoted message's sender; written before `senderName` when given.
    public let sender: FlareDisplayName?
    public init(senderName: String, summary: String, messageId: String? = nil, senderId: String? = nil,
                sender: FlareDisplayName? = nil) {
        self.senderName = senderName; self.summary = summary; self.messageId = messageId
        self.senderId = senderId; self.sender = sender
    }
}

/// Neutral, presentational data for one message in a thread — the spec's
/// `Message` type consumed by ``MessageBubbleView`` / ``MessageListView``.
public struct FlareMessageData: Identifiable {
    /// The id the list draws this row under, and the id a scroll goes to.
    public let id: String
    /// This row's id in the core, when that is a different string from ``id`` — a message this device
    /// sent keeps its client id as the row id after the server names it. A quote points at its
    /// original by the core's id, so the list recognises a row by this as well as by ``id``. Nil when
    /// the row id is already the core's id (same name as Vue's `MessageLike.serverId`).
    public let serverId: String?
    public let senderId: String
    public let senderName: String
    /// The host may apply a newer profile image to its copy of a timeline row.
    public var senderAvatarURL: String?
    public var senderAvatarLocalPath: String?
    public let content: FlareMessageContent
    public let timeLabel: String
    public let sentAtMs: Int64
    /// The SDK's receipt status (`MessageReceiptView.status`): five states, no delivered one.
    public let status: FlareMessageDeliveryStatus
    /// The SDK's group read summary of the viewer's own message (`MessageReceiptView.readSummary`); nil in single
    /// chats, on incoming messages, above the large-group threshold and while there is no data — the kit never
    /// makes a number up.
    public let readSummary: FlareMessageReadSummary?
    public let lifecycle: FlareMessageLifecycle?
    public let edited: Bool
    /// The pin shown beside this message's time and edit marker.
    public let pinned: Bool
    /// Aggregated reactions shown under the bubble; empty shows none.
    public let reactions: [ReactionGroup]
    /// The message this one replies to, quoted at the top of the bubble; nil shows no quote.
    public let replyTo: FlareReplyTarget?
    /// Progress of the outgoing media upload, in percent.
    public let uploadProgress: Int?

    public init(
        id: String,
        senderId: String,
        senderName: String,
        content: FlareMessageContent,
        serverId: String? = nil,
        senderAvatarURL: String? = nil,
        senderAvatarLocalPath: String? = nil,
        timeLabel: String = "",
        sentAtMs: Int64 = 0,
        status: FlareMessageDeliveryStatus = .sent,
        readSummary: FlareMessageReadSummary? = nil,
        lifecycle: FlareMessageLifecycle? = nil,
        edited: Bool = false,
        pinned: Bool = false,
        reactions: [ReactionGroup] = [],
        replyTo: FlareReplyTarget? = nil,
        uploadProgress: Int? = nil
    ) {
        self.id = id
        self.serverId = serverId
        self.senderId = senderId
        self.senderName = senderName
        self.content = content
        self.senderAvatarURL = senderAvatarURL
        self.senderAvatarLocalPath = senderAvatarLocalPath
        self.timeLabel = timeLabel
        self.sentAtMs = sentAtMs
        self.status = status
        self.readSummary = readSummary
        self.lifecycle = lifecycle
        self.edited = edited
        self.pinned = pinned
        self.reactions = reactions
        self.replyTo = replyTo
        self.uploadProgress = uploadProgress
    }

    /// System/notification lines render centred, without a bubble.
    public var isSystem: Bool { content is FlareNotificationContent }

    /// A recalled message renders as a notice in place of its content (lifecycle mutation outranks everything).
    public var isRecalled: Bool { lifecycle?.mutation == .recalled }

    /// A deleted message renders as the centred "消息已删除" notice in place of its content.
    public var isDeleted: Bool { lifecycle?.mutation == .deleted }

    /// Retained messages have no directly actionable or previewable body, including after expiry.
    public var isEphemeral: Bool { (lifecycle?.ephemeral ?? .none) != .none }

    /// The receipt status the row draws: the lifecycle's projection when there is one, else ``status``.
    public var receiptStatus: FlareMessageDeliveryStatus { lifecycle?.visualStatus ?? status }
}

/// One pinned message shown in ``PinnedMessageBarView``.
public struct FlarePinnedMessage: Identifiable {
    public let id: String
    public let summary: String
    public let senderName: String?
    public init(id: String, summary: String, senderName: String? = nil) {
        self.id = id; self.summary = summary; self.senderName = senderName
    }
}
