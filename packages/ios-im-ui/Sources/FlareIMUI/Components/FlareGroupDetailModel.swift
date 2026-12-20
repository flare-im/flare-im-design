import Foundation

// MARK: - Models

/// The full data model for ``FlareGroupDetail`` — a group's settings / management page.
/// Mirrors the Vue kit's `FlareGroupDetailModel`. Purely a view input: the host resolves it
/// from the SDK and refreshes it after each emitted intent. What the viewer may manage comes
/// from the host's permission source (`capabilities`, `memberActions`); the kit derives nothing
/// from roles or `ownerId`.
public struct FlareGroupDetailModel: Sendable {
    public var groupId: String
    public var name: String
    public var avatarURL: String?
    public var avatarLocalPath: String?
    public var memberCount: Int
    public var announcement: String
    public var members: [Contact]
    public var ownerId: String
    public var adminIds: [String]
    /// Muted member ids — drives the per-member mute action label.
    public var mutedIds: [String]
    /// What the viewer may manage, as the host's permission source answers it: each field shows the
    /// entries it names (``groupManagementEntries(_:)``).
    public var capabilities: FlareGroupCapabilities
    /// What the viewer may do to each member, keyed by member id. A member without an entry gets no
    /// member sheet; the host fills it for every member it shows, search results included.
    public var memberActions: [String: FlareMemberActions]
    /// Viewer's own nickname in this group ("" = not set).
    public var myNickname: String
    /// An unavailable preference stays unset until a successful read.
    public var notifyMode: FlareGroupNotifyMode?
    public var savingNotifyMode: Bool
    public var memberCursor: String
    public var myPinned: Bool?
    /// Whether this group may appear in public group search.
    public var discoverable: Bool
    /// How people join the group; nil when the host does not know (the row reads "not set").
    public var joinPolicy: FlareGroupJoinPolicy?
    public var muteAll: Bool
    public var onlyAdminCanAtAll: Bool
    public var onlyAdminCanPin: Bool
    public var shareCardPermission: Bool
    public var forbidGroupFriendRequests: Bool?
    /// The viewer's own remark for this group, shown in place of its name (Vue `myRemarkName`); nil when the host
    /// did not read the viewer's settings for this group, so no 群备注 row shows.
    public var myRemarkName: String?

    public init(groupId: String, name: String, avatarURL: String? = nil, avatarLocalPath: String? = nil, memberCount: Int = 0,
                announcement: String = "", members: [Contact] = [], ownerId: String = "",
                adminIds: [String] = [], mutedIds: [String] = [],
                capabilities: FlareGroupCapabilities = .none,
                memberActions: [String: FlareMemberActions] = [:],
                myNickname: String = "", notifyMode: FlareGroupNotifyMode? = nil,
                savingNotifyMode: Bool = false, memberCursor: String = "",
                myPinned: Bool? = nil, discoverable: Bool = false,
                joinPolicy: FlareGroupJoinPolicy? = nil, muteAll: Bool = false,
                onlyAdminCanAtAll: Bool = false, onlyAdminCanPin: Bool = false,
                shareCardPermission: Bool = false, forbidGroupFriendRequests: Bool? = nil,
                myRemarkName: String? = nil) {
        self.groupId = groupId; self.name = name; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath
        self.memberCount = memberCount; self.announcement = announcement; self.members = members
        self.ownerId = ownerId; self.adminIds = adminIds; self.mutedIds = mutedIds
        self.capabilities = capabilities; self.memberActions = memberActions; self.myNickname = myNickname
        self.notifyMode = notifyMode; self.savingNotifyMode = savingNotifyMode
        self.memberCursor = memberCursor
        self.myPinned = myPinned; self.discoverable = discoverable
        self.joinPolicy = joinPolicy
        self.muteAll = muteAll; self.onlyAdminCanAtAll = onlyAdminCanAtAll
        self.onlyAdminCanPin = onlyAdminCanPin; self.shareCardPermission = shareCardPermission
        self.forbidGroupFriendRequests = forbidGroupFriendRequests
        self.myRemarkName = myRemarkName
    }
}

/// What a ``FlareGroupDetail`` edit sheet writes (`submitEdit`).
public enum FlareGroupEditField: String, Sendable { case name, announcement, nickname, remarkName }

/// A pending group join request, resolved for display.
public struct FlareGroupJoinRequestView: Identifiable, Sendable {
    public var id: String { requestId }
    public var requestId: String
    public var applicantId: String
    public var applicantName: String
    public var avatarURL: String?
    public var avatarLocalPath: String?
    public var message: String?
    public init(requestId: String, applicantId: String, applicantName: String,
                avatarURL: String? = nil, avatarLocalPath: String? = nil, message: String? = nil) {
        self.requestId = requestId; self.applicantId = applicantId
        self.applicantName = applicantName; self.avatarURL = avatarURL; self.avatarLocalPath = avatarLocalPath; self.message = message
    }
}

/// How people join a group — open to anyone, approved by an admin, or by invitation only — in
/// display order. The kit never encodes the SDK's numbers: the host maps its own values, and a
/// value it does not know is `nil` wherever a model holds a policy.
public enum FlareGroupJoinPolicy: String, CaseIterable, Sendable {
    case open, approval, invite
}

/// Permission-flag keys emitted by ``FlareGroupDetail``'s `onSetFlag`. The host maps these to
/// its own SDK field names (e.g. snake_case `only_admin_can_at_all`).
public enum FlareGroupFlag: String, Sendable {
    case onlyAdminCanAtAll
    case onlyAdminCanPin
    case shareCardPermission
    case forbidGroupFriendRequests
}

public enum FlareGroupNotifyMode: String, CaseIterable, Sendable {
    case all, mentionOnly, muted

    func label(_ strings: FlareAppStrings) -> String {
        switch self {
        case .all: return strings.groupDetailNotifyAll
        case .mentionOnly: return strings.groupDetailNotifyMentions
        case .muted: return strings.groupDetailNotifyMuted
        }
    }
}
