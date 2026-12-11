import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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
    /// Viewer's per-group notification / pin preference.
    /// The viewer's own notification and pin settings; nil when they could not be read, so the row
    /// claims no state instead of drawing a switch that says "off" (Vue `myMuted: boolean | null`).
    public var myMuted: Bool?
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

    public init(groupId: String, name: String, avatarURL: String? = nil, memberCount: Int = 0,
                announcement: String = "", members: [Contact] = [], ownerId: String = "",
                adminIds: [String] = [], mutedIds: [String] = [],
                capabilities: FlareGroupCapabilities = .none,
                memberActions: [String: FlareMemberActions] = [:],
                myNickname: String = "", myMuted: Bool? = nil,
                myPinned: Bool? = nil, discoverable: Bool = false,
                joinPolicy: FlareGroupJoinPolicy? = nil, muteAll: Bool = false,
                onlyAdminCanAtAll: Bool = false, onlyAdminCanPin: Bool = false,
                shareCardPermission: Bool = false, forbidGroupFriendRequests: Bool? = nil,
                myRemarkName: String? = nil) {
        self.groupId = groupId; self.name = name; self.avatarURL = avatarURL
        self.memberCount = memberCount; self.announcement = announcement; self.members = members
        self.ownerId = ownerId; self.adminIds = adminIds; self.mutedIds = mutedIds
        self.capabilities = capabilities; self.memberActions = memberActions; self.myNickname = myNickname
        self.myMuted = myMuted; self.myPinned = myPinned; self.discoverable = discoverable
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
    public var message: String?
    public init(requestId: String, applicantId: String, applicantName: String,
                avatarURL: String? = nil, message: String? = nil) {
        self.requestId = requestId; self.applicantId = applicantId
        self.applicantName = applicantName; self.avatarURL = avatarURL; self.message = message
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

/// Localizable copy for ``FlareGroupDetail``. Defaults are Chinese (Feishu-style), matching the
/// IM example app; the kit passes labels as params rather than reading a string catalog.
public struct FlareGroupDetailLabels: Sendable {
    public var title: String?
    public var unavailable: String?
    public var unavailableHint: String?
    public var memberCountSuffix: String?     // "位成员"
    public var notSet: String?
    public var settingUnavailable: String?
    // Sections
    public var sectionInfo: String?
    public var sectionMyInGroup: String?
    public var sectionManage: String?
    public var sectionPerms: String?
    // 群信息
    public var groupName: String?
    public var announcement: String?
    public var announcementEmpty: String?
    public var members: String?
    // 我在本群
    public var myNickname: String?
    public var muteNotif: String?
    public var pinGroup: String?
    // 群管理
    public var discoverable: String?
    public var joinMode: String?
    public var joinRequests: String?
    public var muteAll: String?
    public var inviteLink: String?
    // 群权限
    public var onlyAdminAtAll: String?
    public var onlyAdminPin: String?
    public var shareCard: String?
    public var forbidGroupFriendRequests: String?
    // Join policy labels
    public var joinOpen: String?
    public var joinApproval: String?
    public var joinInvite: String?
    // Edit sheets
    public var editName: String?
    public var editAnnouncement: String?
    public var nicknamePlaceholder: String?
    // Member management
    public var memberManage: String?
    public var setAdmin: String?
    public var unsetAdmin: String?
    public var mute: String?
    public var unmute: String?
    public var transferOwner: String?
    public var transferConfirm: String?   // "确定把群主转让给「%@」吗？"
    public var removeMember: String?
    // Join requests
    public var noRequests: String?
    public var requestDefaultMessage: String?
    public var approve: String?
    public var reject: String?
    // Invite
    public var invite: String?
    public var inviteEmpty: String?
    public var inviteLinkHint: String?
    public var inviteCodeTitle: String?
    public var copyCode: String?
    public var copied: String?
    public var cannotGenerate: String?
    // Bottom actions
    public var message: String?
    public var leave: String?
    public var dissolve: String?
    // Generic
    public var cancel: String?
    public var save: String?
    public var done: String?
    // Set after init (Vue kit copy the kit table does not carry yet); nil falls back as noted.
    /// 群备注 row label and its editor's placeholder; without `myRemarkName` the row falls back to the nickname label.
    public var myRemarkName: String?
    public var remarkNamePlaceholder: String?
    /// The invite link sheet while the link is being made; nil shows a spinner only.
    public var generating: String?
    /// Copies the invite link (shown with `inviteUrl`); nil falls back to `inviteLink`.
    public var copyInviteLink: String?
    /// The transfer confirmation's confirm key; nil falls back to `transferOwner`.
    public var confirmTransfer: String?
    /// The join-request and member sheets while they load; nil shows a spinner only.
    public var loading: String?

    public init(
        title: String? = nil,
        unavailable: String? = nil,
        unavailableHint: String? = nil,
        memberCountSuffix: String? = nil,
        notSet: String? = nil,
        sectionInfo: String? = nil,
        sectionMyInGroup: String? = nil,
        sectionManage: String? = nil,
        sectionPerms: String? = nil,
        groupName: String? = nil,
        announcement: String? = nil,
        announcementEmpty: String? = nil,
        members: String? = nil,
        myNickname: String? = nil,
        muteNotif: String? = nil,
        pinGroup: String? = nil,
        discoverable: String? = nil,
        joinMode: String? = nil,
        joinRequests: String? = nil,
        muteAll: String? = nil,
        inviteLink: String? = nil,
        onlyAdminAtAll: String? = nil,
        onlyAdminPin: String? = nil,
        shareCard: String? = nil,
        forbidGroupFriendRequests: String? = nil,
        joinOpen: String? = nil,
        joinApproval: String? = nil,
        joinInvite: String? = nil,
        editName: String? = nil,
        editAnnouncement: String? = nil,
        nicknamePlaceholder: String? = nil,
        memberManage: String? = nil,
        setAdmin: String? = nil,
        unsetAdmin: String? = nil,
        mute: String? = nil,
        unmute: String? = nil,
        transferOwner: String? = nil,
        transferConfirm: String? = nil,
        removeMember: String? = nil,
        noRequests: String? = nil,
        requestDefaultMessage: String? = nil,
        approve: String? = nil,
        reject: String? = nil,
        invite: String? = nil,
        inviteEmpty: String? = nil,
        inviteLinkHint: String? = nil,
        inviteCodeTitle: String? = nil,
        copyCode: String? = nil,
        copied: String? = nil,
        cannotGenerate: String? = nil,
        message: String? = nil,
        leave: String? = nil,
        dissolve: String? = nil,
        cancel: String? = nil,
        save: String? = nil,
        done: String? = nil
    ) {
        self.title = title; self.unavailable = unavailable; self.unavailableHint = unavailableHint
        self.memberCountSuffix = memberCountSuffix; self.notSet = notSet
        self.sectionInfo = sectionInfo; self.sectionMyInGroup = sectionMyInGroup
        self.sectionManage = sectionManage; self.sectionPerms = sectionPerms
        self.groupName = groupName; self.announcement = announcement
        self.announcementEmpty = announcementEmpty; self.members = members
        self.myNickname = myNickname; self.muteNotif = muteNotif; self.pinGroup = pinGroup
        self.discoverable = discoverable
        self.joinMode = joinMode; self.joinRequests = joinRequests; self.muteAll = muteAll
        self.inviteLink = inviteLink; self.onlyAdminAtAll = onlyAdminAtAll
        self.onlyAdminPin = onlyAdminPin; self.shareCard = shareCard
        self.forbidGroupFriendRequests = forbidGroupFriendRequests
        self.joinOpen = joinOpen; self.joinApproval = joinApproval; self.joinInvite = joinInvite
        self.editName = editName; self.editAnnouncement = editAnnouncement
        self.nicknamePlaceholder = nicknamePlaceholder; self.memberManage = memberManage
        self.setAdmin = setAdmin; self.unsetAdmin = unsetAdmin; self.mute = mute; self.unmute = unmute
        self.transferOwner = transferOwner; self.transferConfirm = transferConfirm
        self.removeMember = removeMember
        self.noRequests = noRequests
        self.requestDefaultMessage = requestDefaultMessage; self.approve = approve; self.reject = reject
        self.invite = invite; self.inviteEmpty = inviteEmpty; self.inviteLinkHint = inviteLinkHint
        self.inviteCodeTitle = inviteCodeTitle; self.copyCode = copyCode; self.copied = copied
        self.cannotGenerate = cannotGenerate; self.message = message; self.leave = leave
        self.dissolve = dissolve; self.cancel = cancel; self.save = save
        self.done = done
    }
}

public extension FlareGroupDetailLabels {
    /// Every label filled in: an explicit label wins, otherwise the `flareStrings` provider.
    struct Resolved: Sendable {
        public let title: String
        public let unavailable: String
        public let unavailableHint: String
        public let memberCountSuffix: String
        public let notSet: String
        public let settingUnavailable: String
        public let sectionInfo: String
        public let sectionMyInGroup: String
        public let sectionManage: String
        public let sectionPerms: String
        public let groupName: String
        public let announcement: String
        public let announcementEmpty: String
        public let members: String
        public let myNickname: String
        public let muteNotif: String
        public let pinGroup: String
        public let discoverable: String
        public let joinMode: String
        public let joinRequests: String
        public let muteAll: String
        public let inviteLink: String
        public let onlyAdminAtAll: String
        public let onlyAdminPin: String
        public let shareCard: String
        public let forbidGroupFriendRequests: String
        public let joinOpen: String
        public let joinApproval: String
        public let joinInvite: String
        public let editName: String
        public let editAnnouncement: String
        public let nicknamePlaceholder: String
        public let memberManage: String
        public let setAdmin: String
        public let unsetAdmin: String
        public let mute: String
        public let unmute: String
        public let transferOwner: String
        public let transferConfirm: String
        public let removeMember: String
        public let noRequests: String
        public let requestDefaultMessage: String
        public let approve: String
        public let reject: String
        public let invite: String
        public let inviteEmpty: String
        public let inviteLinkHint: String
        public let inviteCodeTitle: String
        public let copyCode: String
        public let copied: String
        public let cannotGenerate: String
        public let message: String
        public let leave: String
        public let dissolve: String
        public let cancel: String
        public let save: String
        public let done: String
    }
    func resolve(_ strings: FlareStrings) -> Resolved {
        Resolved(
            title: title ?? strings.groupDetailTitle,
            unavailable: unavailable ?? strings.groupDetailUnavailable,
            unavailableHint: unavailableHint ?? strings.groupDetailUnavailableHint,
            memberCountSuffix: memberCountSuffix ?? strings.groupDetailMemberCountSuffix,
            notSet: notSet ?? strings.groupDetailNotSet,
            settingUnavailable: settingUnavailable ?? strings.groupDetailSettingUnavailable,
            sectionInfo: sectionInfo ?? strings.groupDetailSectionInfo,
            sectionMyInGroup: sectionMyInGroup ?? strings.groupDetailSectionMyInGroup,
            sectionManage: sectionManage ?? strings.groupDetailSectionManage,
            sectionPerms: sectionPerms ?? strings.groupDetailSectionPerms,
            groupName: groupName ?? strings.groupDetailGroupName,
            announcement: announcement ?? strings.groupAnnouncement,
            announcementEmpty: announcementEmpty ?? strings.groupDetailAnnouncementEmpty,
            members: members ?? strings.groupMembers,
            myNickname: myNickname ?? strings.groupDetailMyNickname,
            muteNotif: muteNotif ?? strings.groupDetailMuteNotif,
            pinGroup: pinGroup ?? strings.groupDetailPinGroup,
            discoverable: discoverable ?? strings.groupDetailDiscoverable,
            joinMode: joinMode ?? strings.groupDetailJoinMode,
            joinRequests: joinRequests ?? strings.groupDetailJoinRequests,
            muteAll: muteAll ?? strings.groupDetailMuteAll,
            inviteLink: inviteLink ?? strings.groupDetailInviteLink,
            onlyAdminAtAll: onlyAdminAtAll ?? strings.groupDetailOnlyAdminAtAll,
            onlyAdminPin: onlyAdminPin ?? strings.groupDetailOnlyAdminPin,
            shareCard: shareCard ?? strings.groupDetailShareCard,
            forbidGroupFriendRequests: forbidGroupFriendRequests ?? strings.groupDetailForbidGroupFriendRequests,
            joinOpen: joinOpen ?? strings.groupDetailJoinOpen,
            joinApproval: joinApproval ?? strings.groupDetailJoinApproval,
            joinInvite: joinInvite ?? strings.groupDetailJoinInvite,
            editName: editName ?? strings.groupDetailEditName,
            editAnnouncement: editAnnouncement ?? strings.groupDetailEditAnnouncement,
            nicknamePlaceholder: nicknamePlaceholder ?? strings.groupDetailNicknamePlaceholder,
            memberManage: memberManage ?? strings.groupDetailMemberManage,
            setAdmin: setAdmin ?? strings.groupDetailSetAdmin,
            unsetAdmin: unsetAdmin ?? strings.groupDetailUnsetAdmin,
            mute: mute ?? strings.groupDetailMute,
            unmute: unmute ?? strings.groupDetailUnmute,
            transferOwner: transferOwner ?? strings.groupDetailTransferOwner,
            transferConfirm: transferConfirm ?? strings.groupDetailTransferConfirm,
            removeMember: removeMember ?? strings.groupDetailRemoveMember,
            noRequests: noRequests ?? strings.groupDetailNoRequests,
            requestDefaultMessage: requestDefaultMessage ?? strings.groupDetailRequestDefaultMessage,
            approve: approve ?? strings.groupDetailApprove,
            reject: reject ?? strings.reject,
            invite: invite ?? strings.groupDetailInvite,
            inviteEmpty: inviteEmpty ?? strings.groupDetailInviteEmpty,
            inviteLinkHint: inviteLinkHint ?? strings.groupDetailInviteLinkHint,
            inviteCodeTitle: inviteCodeTitle ?? strings.groupDetailInviteCodeTitle,
            copyCode: copyCode ?? strings.groupDetailCopyCode,
            copied: copied ?? strings.groupDetailCopied,
            cannotGenerate: cannotGenerate ?? strings.groupDetailCannotGenerate,
            message: message ?? strings.sendMessage,
            leave: leave ?? strings.groupDetailLeave,
            dissolve: dissolve ?? strings.groupDetailDissolve,
            cancel: cancel ?? strings.cancel,
            save: save ?? strings.groupDetailSave,
            done: done ?? strings.groupDetailDone
        )
    }
}

// MARK: - FlareGroupDetail

/// Group detail / management — hero, member grid, and Feishu-style settings sections
/// (群信息 / 我在本群 / 群管理 / 群权限), plus member actions, join-request approval, invite picker
/// and invite link. The message action stays at the bottom of the viewport.
///
/// Every management entry follows the host's answer: `model.capabilities` through
/// ``groupManagementEntries(_:)``, and each member's sheet through `model.memberActions`
/// (``groupDetailMemberActions(model:memberId:)``). The kit reads no role or owner rule of its own.
///
/// Hosts place their own content in two slots that scroll with the page at its horizontal inset:
/// `afterInfo` after the group information section and `footer` after the group management
/// buttons; an absent slot draws nothing. The message button is drawn only when `onOpenChat` is set.
///
/// Purely presentational: it renders ``FlareGroupDetailModel`` and emits intents through its
/// closures; the host persists changes and refreshes the model. Mirrors the Vue kit's
/// `FlareGroupDetail`. Owns its editing and member sub-steps as kit bottom sheets in the `auto`
/// presentation (a sheet on the phone form factor, a Modal otherwise) and reuses ``GroupMemberGridView``.
/// Transferring ownership confirms first, once the member sheet it starts from is gone — through the
/// app's ``FlareFeedback`` when a ``SwiftUI/View/flareFeedbackHost(_:)`` is installed, else with the
/// view's own ``DangerConfirmView`` sheet — and only then emits. Removing a member and leaving / dissolving are emitted as
/// tapped: the host confirms them (e.g. `feedback.confirm(FlareConfirmOptions(action:))`) because
/// it owns the busy and error states of the write.
public struct FlareGroupDetail: View {
    private let model: FlareGroupDetailModel?
    private let loading: Bool
    private let joinRequests: [FlareGroupJoinRequestView]
    private let loadingJoinRequests: Bool
    private let inviteCode: String?
    private let loadingInviteLink: Bool
    private let invitableContacts: [Contact]
    private let labels: FlareGroupDetailLabels
    private let afterInfo: AnyView?
    private let footer: AnyView?

    private let onBack: (() -> Void)?
    private let onOpenChat: (([String], String) -> Void)?
    private let onUpdateName: ((String) -> Void)?
    private let onUpdateAnnouncement: ((String) -> Void)?
    private let onUpdateMyNickname: ((String) -> Void)?
    private let onToggleDiscoverable: ((Bool) -> Void)?
    private let onSetJoinPolicy: ((FlareGroupJoinPolicy) -> Void)?
    private let onToggleMuteAll: ((Bool) -> Void)?
    private let onSetFlag: ((FlareGroupFlag, Bool) -> Void)?
    private let onToggleMyMuted: ((Bool) -> Void)?
    private let onToggleMyPinned: ((Bool) -> Void)?
    private let onLoadJoinRequests: (() -> Void)?
    private let onRespondRequest: ((String, Bool) -> Void)?
    private let onEnsureInviteLink: (() -> Void)?
    private let onPromoteMember: ((_ userId: String, _ admin: Bool) -> Void)?
    private let onMuteMember: ((_ userId: String, _ muted: Bool) -> Void)?
    private let onTransferOwner: ((String) -> Void)?
    private let onRemoveMember: ((String) -> Void)?
    private let onRequestFriend: ((String) -> Void)?
    private let onLoadContacts: (() -> Void)?
    private let onInviteMembers: (([String]) -> Void)?
    private let memberRosterRevision: UInt64
    private let onSearchMembers: ((String) async throws -> [Contact])?
    private let onLeave: (() -> Void)?
    /// Host actions the kit cannot know about, drawn above leaving the group (FR-046).
    private let extraActions: [FlareDetailExtraAction]
    private let onExtraAction: ((String) -> Void)?
    /// Saves an edit sheet and closes it only once the write succeeded (Vue `submitEdit` / `submitRemarkName`): while
    /// it runs the sheet is busy, a thrown error stays in the sheet with the draft. Without it the sheet emits the
    /// matching `onUpdate…` and closes. The 群备注 row is editable only through it.
    private let submitEdit: ((FlareGroupEditField, String) async throws -> Void)?
    /// The scannable invite link: the invite sheet draws its QR card and a copy-link key from it.
    private let inviteUrl: String?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareFeedback) private var feedback

    // Edit sheets (name / announcement / nickname)
    @State private var editKind: EditKind?
    @State private var editDraft = ""
    @State private var editBusy = false
    @State private var editError: String?
    // Join policy / requests / invite link / invite members
    @State private var joinPolicyPicker: JoinPolicyPicking?
    @State private var showJoinRequests = false
    @State private var showInviteLink = false
    @State private var showInvite = false
    // Member management
    @State private var memberAction: Contact?
    @State private var transferTarget: Contact?
    /// A transfer chosen in the member sheet without a feedback host: confirmed once that sheet is gone.
    @State private var pendingTransfer: Contact?
    // All members (the 群成员 row)
    @State private var showMembers = false
    @State private var memberQuery = ""
    private struct MemberSearchKey: Equatable {
        let groupId: String?
        let revision: UInt64
        let memberIds: [String]
        let query: String
    }
    @State private var memberSearchResult: (key: MemberSearchKey, members: [Contact])?
    @State private var memberSearchLoading = false
    @State private var memberSearchError: String?
    /// Bumped by the failed search's retry: the same query runs again.
    @State private var memberSearchRetry = 0
    private struct MemberSearchRun: Equatable { let key: MemberSearchKey; let retry: Int }
    /// A member chosen in the members sheet; their dialog opens once the sheet is gone.
    @State private var pendingMemberAction: Contact?

    private enum EditKind: Identifiable { case name, announcement, nickname, remark; var id: Int { hashValue } }
    /// The join-policy sheet, while it is shown.
    private enum JoinPolicyPicking: Identifiable { case shown; var id: Int { 0 } }

    public init(model: FlareGroupDetailModel?, loading: Bool = false,
                joinRequests: [FlareGroupJoinRequestView] = [], loadingJoinRequests: Bool = false,
                inviteCode: String? = nil, loadingInviteLink: Bool = false,
                invitableContacts: [Contact] = [], labels: FlareGroupDetailLabels = FlareGroupDetailLabels(),
                afterInfo: AnyView? = nil, footer: AnyView? = nil,
                onBack: (() -> Void)? = nil, onOpenChat: (([String], String) -> Void)? = nil,
                onUpdateName: ((String) -> Void)? = nil, onUpdateAnnouncement: ((String) -> Void)? = nil,
                onUpdateMyNickname: ((String) -> Void)? = nil,
                onToggleDiscoverable: ((Bool) -> Void)? = nil,
                onSetJoinPolicy: ((FlareGroupJoinPolicy) -> Void)? = nil,
                onToggleMuteAll: ((Bool) -> Void)? = nil, onSetFlag: ((FlareGroupFlag, Bool) -> Void)? = nil,
                onToggleMyMuted: ((Bool) -> Void)? = nil, onToggleMyPinned: ((Bool) -> Void)? = nil,
                onLoadJoinRequests: (() -> Void)? = nil, onRespondRequest: ((String, Bool) -> Void)? = nil,
                onEnsureInviteLink: (() -> Void)? = nil,
                onPromoteMember: ((_ userId: String, _ admin: Bool) -> Void)? = nil,
                onMuteMember: ((_ userId: String, _ muted: Bool) -> Void)? = nil,
                onTransferOwner: ((String) -> Void)? = nil,
                onRemoveMember: ((String) -> Void)? = nil,
                onRequestFriend: ((String) -> Void)? = nil, onLoadContacts: (() -> Void)? = nil,
                onInviteMembers: (([String]) -> Void)? = nil,
                memberRosterRevision: UInt64 = 0,
                onSearchMembers: ((String) async throws -> [Contact])? = nil,
                onLeave: (() -> Void)? = nil,
                extraActions: [FlareDetailExtraAction] = [], onExtraAction: ((String) -> Void)? = nil,
                submitEdit: ((FlareGroupEditField, String) async throws -> Void)? = nil,
                inviteUrl: String? = nil) {
        self.model = model; self.loading = loading; self.joinRequests = joinRequests
        self.loadingJoinRequests = loadingJoinRequests; self.inviteCode = inviteCode
        self.loadingInviteLink = loadingInviteLink; self.invitableContacts = invitableContacts
        self.labels = labels; self.afterInfo = afterInfo; self.footer = footer
        self.onBack = onBack; self.onOpenChat = onOpenChat; self.onUpdateName = onUpdateName
        self.onUpdateAnnouncement = onUpdateAnnouncement; self.onUpdateMyNickname = onUpdateMyNickname
        self.onToggleDiscoverable = onToggleDiscoverable
        self.onSetJoinPolicy = onSetJoinPolicy; self.onToggleMuteAll = onToggleMuteAll
        self.onSetFlag = onSetFlag; self.onToggleMyMuted = onToggleMyMuted
        self.onToggleMyPinned = onToggleMyPinned; self.onLoadJoinRequests = onLoadJoinRequests
        self.onRespondRequest = onRespondRequest; self.onEnsureInviteLink = onEnsureInviteLink
        self.onPromoteMember = onPromoteMember; self.onMuteMember = onMuteMember
        self.onTransferOwner = onTransferOwner; self.onRemoveMember = onRemoveMember
        self.onRequestFriend = onRequestFriend
        self.onLoadContacts = onLoadContacts; self.onInviteMembers = onInviteMembers
        self.memberRosterRevision = memberRosterRevision
        self.onSearchMembers = onSearchMembers; self.onLeave = onLeave
        self.extraActions = extraActions; self.onExtraAction = onExtraAction
        self.submitEdit = submitEdit; self.inviteUrl = inviteUrl
    }

    /// Cells in the member preview, the add tile included: four rows of five (Vue `MEMBER_PREVIEW_CELLS`).
    static let memberPreviewCells = 20

    /// The members the grid previews: the first 19 with the add tile when the viewer may invite,
    /// else the first 20. The grid heading opens the authorized roster.
    static func previewMembers(_ members: [Contact], addTile: Bool) -> [Contact] {
        Array(members.prefix(addTile ? memberPreviewCells - 1 : memberPreviewCells))
    }

    /// The members whose name contains `query` (trimmed, any case); everyone for an empty query.
    static func matchingMembers(_ members: [Contact], query: String) -> [Contact] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return members }
        return members.filter { $0.name.lowercased().contains(needle) }
    }

    /// Chooses sheet members while preserving the old local path when no host-backed search is supplied.
    static func visibleMembers(_ members: [Contact], query: String, searched: [Contact]?, remoteEnabled: Bool) -> [Contact] {
        remoteEnabled ? (searched ?? matchingMembers(members, query: query)) : matchingMembers(members, query: query)
    }

    /// The management entries the host's capabilities name; nothing else is offered.
    private var entries: Set<FlareGroupManagementEntry> { Set(groupManagementEntries(model?.capabilities)) }
    private func can(_ entry: FlareGroupManagementEntry) -> Bool { entries.contains(entry) }

    /// What the host lets the viewer do to `memberId`; a member with nothing to do opens no sheet.
    private func actions(for memberId: String) -> [FlareMemberRoleActionEntry] {
        guard let model else { return [] }
        return groupDetailMemberActions(model: model, memberId: memberId)
    }

    /// A friend action needs both the host's answer and an owner for the intent.
    static func memberCanRequestFriend(_ memberId: String, in model: FlareGroupDetailModel?, hasHandler: Bool) -> Bool {
        hasHandler && model?.memberActions[memberId]?.canRequestFriend == true
    }

    private func canRequestFriend(_ memberId: String) -> Bool {
        Self.memberCanRequestFriend(memberId, in: model, hasHandler: onRequestFriend != nil)
    }

    /// The states a member's admin and mute buttons offer, read from the model at tap time: the
    /// opposite of what the member has now (the button reads "unset admin" for an admin).
    static func memberIntentTargets(_ memberId: String, in model: FlareGroupDetailModel) -> (admin: Bool, muted: Bool) {
        (admin: !model.adminIds.contains(memberId), muted: !model.mutedIds.contains(memberId))
    }

    /// The join policy's name; an unknown policy reads "not set" — the kit never guesses one.
    static func joinPolicyLabel(_ policy: FlareGroupJoinPolicy?, copy: FlareGroupDetailLabels.Resolved) -> String {
        switch policy {
        case .open: return copy.joinOpen
        case .approval: return copy.joinApproval
        case .invite: return copy.joinInvite
        case nil: return copy.notSet
        }
    }

    /// The picker's choices in display order (open, approval, invite).
    static func joinPolicyOptions(_ copy: FlareGroupDetailLabels.Resolved) -> [FlareSelectOption] {
        FlareGroupJoinPolicy.allCases.map { FlareSelectOption(value: $0.rawValue, label: joinPolicyLabel($0, copy: copy)) }
    }

    private var copy: FlareGroupDetailLabels.Resolved { labels.resolve(strings) }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Group {
            if let m = model {
                content(colors, m)
            } else if loading {
                ProgressView().frame(maxWidth: .infinity).padding(FlareSizes.spacing2xl)
            } else {
                EmptyStateView(title: copy.unavailable, description: copy.unavailableHint, icon: "group")
                    .frame(maxWidth: .infinity, minHeight: 240)
            }
        }
        .background(colors.bgSecondary.ignoresSafeArea())
        // ── Edit name / announcement / nickname: the form draws its own title ──
        .flareBottomSheet(item: $editKind, title: editAlertTitle, titleHidden: true, dismissible: !editBusy) { kind in
            FormSheetView(title: editAlertTitle, confirmLabel: copy.save, cancelLabel: copy.cancel, busy: editBusy,
                          confirmEnabled: kind != .name || !editDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          onConfirm: saveEdit, onClose: { editKind = nil }) {
                // Vue editor limits: name 30, announcement 200, nickname and remark 20.
                FormFieldView(error: editError) {
                    InputView(text: $editDraft, placeholder: editPlaceholder(kind), multiline: kind == .announcement,
                              maxLength: kind == .announcement ? 200 : kind == .name ? 30 : 20)
                }
            }
        }
        .onChange(of: editKind) { _ in editError = nil }
        // ── Join policy: the current one selected (none when unknown); a pick closes and emits ──
        .flareBottomSheet(item: $joinPolicyPicker, title: copy.joinMode) { _ in
            FlareGroupJoinPolicyPicker(policy: model?.joinPolicy, options: Self.joinPolicyOptions(copy),
                                       cancelLabel: copy.cancel, saveLabel: copy.save,
                                       onCancel: { joinPolicyPicker = nil }) { policy in
                joinPolicyPicker = nil
                onSetJoinPolicy?(policy)
            }
        }
        // ── Member management: the member's actions; a transfer asks once this sheet is gone ──
        .flareBottomSheet(item: $memberAction, onDismiss: {
            if let member = pendingTransfer { pendingTransfer = nil; transferTarget = member }
        }) { member in
            // The member's name heads the sheet from its content, so it stays while the sheet leaves.
            VStack(spacing: 0) {
                Text(copy.memberManage)
                    .font(.system(size: FlareSizes.fontSizeMd, weight: .medium))
                    .foregroundColor(FlareColors.of(scheme, brand: flareBrandTheme).textTertiary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.top, FlareSizes.spacingXl)
                    .padding(.bottom, FlareSizes.spacingSm)
                    .accessibilityAddTraits(.isHeader)
                memberActionButtons(for: member)
            }
                .buttonStyle(FlareGroupSheetRowStyle())
                .padding(.horizontal, FlareSizes.spacingSm)
                .padding(.bottom, FlareSizes.spacingLg)
        }
        // ── Transfer owner confirm (without a feedback host) ──
        .flareBottomSheet(item: $transferTarget, title: copy.transferOwner, titleHidden: true) { target in
            DangerConfirmView(title: copy.transferOwner, description: String(format: copy.transferConfirm, target.name),
                              target: "", confirmText: labels.confirmTransfer ?? copy.transferOwner, cancelText: copy.cancel,
                              onConfirm: { transferTarget = nil; onTransferOwner?(target.id) },
                              onCancel: { transferTarget = nil })
        }
        // ── Sub-steps: short overlays (a sheet on the phone form factor, a Modal otherwise) ──
        .flareBottomSheet(isPresented: $showJoinRequests, title: copy.joinRequests, titleHidden: true,
                          size: .large) { joinRequestsSheet }
        .flareBottomSheet(isPresented: $showInviteLink, title: copy.inviteLink, titleHidden: true) { inviteLinkSheet }
        .flareBottomSheet(isPresented: $showInvite, title: copy.invite, titleHidden: true,
                          size: .large) { inviteMembersSheet }
        .flareBottomSheet(isPresented: $showMembers, title: strings.groupDetailMembersTitle(model?.memberCount ?? 0),
                          titleHidden: true, size: .large, onDismiss: {
            // The member sheet belongs to the page: open it once the members sheet is gone.
            if let member = pendingMemberAction { pendingMemberAction = nil; memberAction = member }
        }) { membersSheet }
    }

    private var editAlertTitle: String {
        switch editKind {
        case .announcement: return copy.editAnnouncement
        case .nickname: return copy.myNickname
        case .remark: return labels.myRemarkName ?? copy.myNickname
        default: return copy.editName
        }
    }

    private func editPlaceholder(_ kind: EditKind) -> String {
        switch kind {
        case .name: return copy.groupName
        case .announcement: return copy.announcement
        case .nickname: return copy.nicknamePlaceholder
        case .remark: return labels.remarkNamePlaceholder ?? ""
        }
    }

    private func saveEdit() {
        let v = editDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let kind = editKind, !editBusy, kind != .name || !v.isEmpty else { return }
        if let submitEdit {
            let field: FlareGroupEditField
            switch kind {
            case .name: field = .name
            case .announcement: field = .announcement
            case .nickname: field = .nickname
            case .remark: field = .remarkName
            }
            editBusy = true
            editError = nil
            Task { @MainActor in
                defer { editBusy = false }
                do {
                    try await submitEdit(field, v)
                    editKind = nil
                } catch {
                    editError = error.localizedDescription
                }
            }
            return
        }
        switch kind {
        case .name: onUpdateName?(v)
        case .announcement: onUpdateAnnouncement?(v)
        case .nickname: onUpdateMyNickname?(v)
        case .remark: break
        }
        editKind = nil
    }

    // MARK: - Content

    private func content(_ colors: FlareColors, _ m: FlareGroupDetailModel) -> some View {
        ScrollView {
            VStack(spacing: FlareSizes.spacingLg) {
                hero(colors, m)
                GroupMemberGridView(
                    members: Self.previewMembers(m.members, addTile: can(.inviteMembers)), ownerId: m.ownerId,
                    adminIds: m.adminIds, showAdd: can(.inviteMembers),
                    onSelect: { uid in
                        guard !actions(for: uid).isEmpty || canRequestFriend(uid) else { return }
                        memberAction = m.members.first { $0.id == uid }
                    },
                    onAddMember: { onLoadContacts?(); showInvite = true },
                    title: copy.members,
                    memberCountText: { count in
                        guard let suffix = labels.memberCountSuffix else { return strings.memberCount(count) }
                        return "\(count) \(suffix.trimmingCharacters(in: .whitespaces))"
                    },
                    total: m.memberCount,
                    onViewAll: { memberQuery = ""; showMembers = true }
                )
                infoCard(colors, m)
                if let afterInfo { afterInfo.padding(.horizontal, FlareSizes.spacingMd) }
                myInGroupCard(colors, m)
                // Each row shows only when the host's capabilities name it; an empty section is not drawn.
                let manage = manageItems(m)
                if !manage.isEmpty { card(copy.sectionManage, manage, colors) }
                let perms = permsItems(m)
                if !perms.isEmpty { card(copy.sectionPerms, perms, colors) }
                bottomActions(colors, m)
                if let footer { footer.padding(.horizontal, FlareSizes.spacingMd) }
            }
            .padding(.vertical, FlareSizes.spacingLg)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onOpenChat {
                ButtonView(label: copy.message, variant: .primary, size: .lg, block: true, maintainTouchTarget: true) {
                    onOpenChat(m.members.map(\.id), displayName(m))
                }
                .padding(.horizontal, FlareSizes.spacingLg)
                .padding(.vertical, FlareSizes.spacingSm)
                .background(colors.bgPrimary)
            }
        }
    }

    /// My remark for the group, else its name, else the kit's group wording (Vue `groupName`).
    private func displayName(_ m: FlareGroupDetailModel) -> String {
        if let remark = m.myRemarkName, !remark.isEmpty { return remark }
        return m.name.isEmpty ? copy.title : m.name
    }

    /// Avatar 52 beside the name. The name is the rename entry for a viewer who may rename (it is written once on
    /// the page), with its own pencil key beside it.
    private func hero(_ colors: FlareColors, _ m: FlareGroupDetailModel) -> some View {
        HStack(spacing: FlareSizes.spacingMd) {
            AvatarView(userId: m.groupId, displayName: displayName(m), avatarURL: m.avatarURL, size: 52)
            let title = Text(displayName(m)).font(.system(size: 18, weight: .semibold))
                .foregroundColor(colors.textPrimary).lineLimit(2)
            if can(.editName) {
                Button(action: openRename) { title }.buttonStyle(.plain)
                Button(action: openRename) {
                    Image(systemName: flareIconSymbol("edit")).font(.system(size: 16)).foregroundColor(colors.textTertiary)
                        .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(copy.editName)
            } else {
                title
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, FlareSizes.spacingLg)
    }

    private func openRename() {
        guard can(.editName) else { return }
        editDraft = model?.name ?? ""
        editKind = .name
    }

    // MARK: - Settings cards

    /// A titled grouped card of ``FlareSettingsRow`` — rendered inline (not a nested List) so it
    /// composes inside the outer ScrollView, mirroring ``ProfilePanelView``'s card style.
    private func card(_ title: String?, _ items: [FlareSettingsItem], _ colors: FlareColors,
                      onSelect: ((FlareSettingsItem) -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if let title {
                Text(title).font(.system(size: FlareSizes.fontSizeSm, weight: .medium))
                    .foregroundColor(colors.textSecondary).padding(.horizontal, FlareSizes.spacingLg)
            }
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                    if i > 0 { Divider().padding(.leading, FlareSizes.spacingMd) }
                    FlareSettingsRow(item: item, onToggle: onRowToggle, onSelect: onSelect ?? onRowSelect)
                        .padding(.horizontal, FlareSizes.spacingMd)
                        .frame(minHeight: 48)
                }
            }
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusXl).fill(colors.bgElevated))
            .padding(.horizontal, FlareSizes.spacingMd)
        }
    }

    private func infoCard(_ colors: FlareColors, _ m: FlareGroupDetailModel) -> some View {
        // The name is the hero's own entry: not written twice on one page.
        card(copy.sectionInfo, [
            FlareSettingsItem(key: "announcement", label: copy.announcement, icon: "announcement",
                              kind: can(.editAnnouncement) ? .navigation : .value,
                              detail: m.announcement.isEmpty ? copy.notSet : m.announcement),
        ], colors)
    }

    private func myInGroupCard(_ colors: FlareColors, _ m: FlareGroupDetailModel) -> some View {
        var items: [FlareSettingsItem] = []
        // 群备注 only once the host read my settings for this group (Vue `myRemarkName !== undefined`).
        if let remark = m.myRemarkName {
            items.append(FlareSettingsItem(key: "myRemarkName", label: labels.myRemarkName ?? copy.myNickname, icon: "edit",
                                           kind: submitEdit != nil ? .navigation : .value,
                                           detail: remark.isEmpty ? copy.notSet : remark))
        }
        items += [
            FlareSettingsItem(key: "myNickname", label: copy.myNickname, icon: "edit",
                              kind: .navigation, detail: m.myNickname.isEmpty ? copy.notSet : m.myNickname),
            // A setting that could not be read claims neither state: an information row, not a switch.
            m.myMuted.map { FlareSettingsItem(key: "myMuted", label: copy.muteNotif, icon: "mute",
                                              kind: .toggle, value: $0) }
                ?? FlareSettingsItem(key: "myMuted", label: copy.muteNotif, icon: "mute",
                                     kind: .value, detail: copy.settingUnavailable),
            m.myPinned.map { FlareSettingsItem(key: "myPinned", label: copy.pinGroup, icon: "pin",
                                               kind: .toggle, value: $0) }
                ?? FlareSettingsItem(key: "myPinned", label: copy.pinGroup, icon: "pin",
                                     kind: .value, detail: copy.settingUnavailable),
        ]
        return card(copy.sectionMyInGroup, items, colors)
    }

    /// The 群管理 rows the viewer's capabilities name, in display order.
    func manageItems(_ m: FlareGroupDetailModel) -> [FlareSettingsItem] {
        var items: [FlareSettingsItem] = []
        if can(.discoverable) {
            items.append(FlareSettingsItem(key: "discoverable", label: copy.discoverable, icon: "search",
                                           kind: .toggle, value: m.discoverable))
        }
        if can(.joinPolicy) {
            items.append(FlareSettingsItem(key: "joinPolicy", label: copy.joinMode, icon: "lock",
                                           kind: .navigation, detail: Self.joinPolicyLabel(m.joinPolicy, copy: copy)))
        }
        if can(.joinRequests) {
            items.append(FlareSettingsItem(key: "joinRequests", label: copy.joinRequests, icon: "join-request",
                                           kind: .navigation, detail: joinRequests.isEmpty ? "" : "\(joinRequests.count)"))
        }
        if can(.muteAll) {
            items.append(FlareSettingsItem(key: "muteAll", label: copy.muteAll, icon: "silence",
                                           kind: .toggle, value: m.muteAll))
        }
        if can(.inviteLink) {
            items.append(FlareSettingsItem(key: "inviteLink", label: copy.inviteLink, icon: "link", kind: .navigation))
        }
        return items
    }

    /// The 群权限 rows the viewer's capabilities name, in display order.
    func permsItems(_ m: FlareGroupDetailModel) -> [FlareSettingsItem] {
        var items: [FlareSettingsItem] = []
        if m.capabilities.canManageInfo, let forbid = m.forbidGroupFriendRequests {
            items.append(FlareSettingsItem(key: "forbidGroupFriendRequests", label: copy.forbidGroupFriendRequests,
                                           icon: "lock", kind: .toggle, value: forbid))
        }
        if can(.onlyAdminCanAtAll) {
            items.append(FlareSettingsItem(key: "atAll", label: copy.onlyAdminAtAll, icon: "mention",
                                           kind: .toggle, value: m.onlyAdminCanAtAll))
        }
        if can(.onlyAdminCanPin) {
            items.append(FlareSettingsItem(key: "pinPerm", label: copy.onlyAdminPin, icon: "pin",
                                           kind: .toggle, value: m.onlyAdminCanPin))
        }
        if can(.shareCardPermission) {
            items.append(FlareSettingsItem(key: "shareCard", label: copy.shareCard, icon: "share",
                                           kind: .toggle, value: m.shareCardPermission))
        }
        return items
    }

    private func onRowSelect(_ item: FlareSettingsItem) {
        switch item.key {
        case "myRemarkName" where submitEdit != nil:
            editDraft = model?.myRemarkName ?? ""; editKind = .remark
        case "myNickname":
            editDraft = model?.myNickname ?? ""; editKind = .nickname
        case "announcement" where can(.editAnnouncement):
            editDraft = model?.announcement ?? ""; editKind = .announcement
        case "joinPolicy" where can(.joinPolicy):
            joinPolicyPicker = .shown
        case "joinRequests" where can(.joinRequests):
            onLoadJoinRequests?(); showJoinRequests = true
        case "inviteLink" where can(.inviteLink):
            onEnsureInviteLink?(); showInviteLink = true
        default:
            break
        }
    }

    private func onRowToggle(_ item: FlareSettingsItem, _ on: Bool) {
        switch item.key {
        case "discoverable" where can(.discoverable): onToggleDiscoverable?(on)
        case "myMuted": onToggleMyMuted?(on)
        case "myPinned": onToggleMyPinned?(on)
        case "muteAll" where can(.muteAll): onToggleMuteAll?(on)
        case "atAll" where can(.onlyAdminCanAtAll): onSetFlag?(.onlyAdminCanAtAll, on)
        case "pinPerm" where can(.onlyAdminCanPin): onSetFlag?(.onlyAdminCanPin, on)
        case "shareCard" where can(.shareCardPermission): onSetFlag?(.shareCardPermission, on)
        case "forbidGroupFriendRequests" where model?.capabilities.canManageInfo == true:
            onSetFlag?(.forbidGroupFriendRequests, on)
        default: break
        }
    }

    // MARK: - Message / leave

    private static let leaveKey = "flare.groupDetail.leave"
    private static let extraPrefix = "flare.groupDetail.extra:"

    /// The page's closing actions as one untitled group of action rows (Vue / Flutter `footSections`):
    /// the host's extra actions, then leaving (or dissolving) last, in red.
    private func bottomActions(_ colors: FlareColors, _ m: FlareGroupDetailModel) -> some View {
        let items = extraActions.map {
            FlareSettingsItem(key: Self.extraPrefix + $0.id, label: $0.label, kind: .action, danger: $0.danger)
        } + [FlareSettingsItem(key: Self.leaveKey, label: can(.dissolve) ? copy.dissolve : copy.leave,
                               kind: .action, danger: true)]
        return card(nil, items, colors) { item in
            // Leaving is the host's to confirm: the tap is the intent.
            if item.key == Self.leaveKey { onLeave?() }
            else if item.key.hasPrefix(Self.extraPrefix) { onExtraAction?(String(item.key.dropFirst(Self.extraPrefix.count))) }
        }
    }

    // MARK: - Member action buttons

    /// The member sheet's buttons for `member` (the one whose sheet is open): exactly the actions the host
    /// allows for that member (``groupDetailMemberActions(model:memberId:)``), then cancel.
    @ViewBuilder func memberActionButtons(for member: Contact?) -> some View {
        if let mem = member, let m = model {
            // Each intent carries the state its label offers.
            let target = Self.memberIntentTargets(mem.id, in: m)
            if canRequestFriend(mem.id) {
                Button(strings.groupDetailRequestFriend) {
                    guard canRequestFriend(mem.id) else { return }
                    memberAction = nil
                    onRequestFriend?(mem.id)
                }
            }
            ForEach(actions(for: mem.id), id: \.action) { entry in
                switch entry.action {
                case .promote, .demote:
                    Button(entry.action == .promote ? copy.setAdmin : copy.unsetAdmin) {
                        onPromoteMember?(mem.id, target.admin); memberAction = nil
                    }
                case .mute, .unmute:
                    Button(entry.action == .mute ? copy.mute : copy.unmute) {
                        onMuteMember?(mem.id, target.muted); memberAction = nil
                    }
                case .transferOwner:
                    Button(copy.transferOwner) { memberAction = nil; confirmTransfer(mem) }
                case .remove:
                    // Removing is the host's to confirm: the tap is the intent.
                    Button(copy.removeMember, role: .destructive) { memberAction = nil; onRemoveMember?(mem.id) }
                }
            }
            Button(copy.cancel, role: .cancel) { memberAction = nil }
        } else {
            Button(copy.cancel, role: .cancel) { memberAction = nil }
        }
    }

    // MARK: - Transfer confirmation

    // The member sheet closes first: the feedback's confirmation waits until it is gone, and without a feedback
    // host the view's own confirmation opens from the sheet's onDismiss.

    private func confirmTransfer(_ member: Contact) {
        if !Self.confirm(Self.transferOptions(member, copy: copy, confirmTransferText: labels.confirmTransfer,
                                              onTransferOwner: onTransferOwner), through: feedback) {
            pendingTransfer = member
        }
    }

    /// Asks through the app's feedback host when one is installed — the step runs once confirmed —
    /// and returns true; false leaves the confirmation to the view's own kit confirmation sheet.
    @MainActor
    static func confirm(_ options: FlareConfirmOptions, through feedback: FlareFeedback?) -> Bool {
        guard let feedback else { return false }
        Task { _ = await feedback.confirm(options) }
        return true
    }

    static func transferOptions(_ member: Contact, copy: FlareGroupDetailLabels.Resolved, confirmTransferText: String? = nil,
                                onTransferOwner: ((String) -> Void)?) -> FlareConfirmOptions {
        FlareConfirmOptions(title: copy.transferOwner, description: String(format: copy.transferConfirm, member.name),
                            confirmText: confirmTransferText ?? copy.transferOwner, cancelText: copy.cancel,
                            action: { onTransferOwner?(member.id) })
    }

    // MARK: - Sheets

    private var joinRequestsSheet: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        return VStack(spacing: 0) {
            sheetHeader(copy.joinRequests) { showJoinRequests = false }
            Group {
                if loadingJoinRequests {
                    EmptyStateView(title: labels.loading ?? "", icon: "join-request", loading: true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if joinRequests.isEmpty {
                    Text(copy.noRequests).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textTertiary)
                        .frame(maxWidth: .infinity).padding(.vertical, FlareSizes.spacing2xl)
                    Spacer(minLength: 0)
                } else {
                    List(joinRequests) { r in
                        HStack(spacing: FlareSizes.spacingMd) {
                            AvatarView(userId: r.applicantId, displayName: r.applicantName, avatarURL: r.avatarURL, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.applicantName).foregroundColor(colors.textPrimary)
                                if let message = r.message, !message.isEmpty {
                                    Text(message).font(.footnote).foregroundColor(colors.textTertiary).lineLimit(1)
                                }
                            }
                            Spacer()
                            ButtonView(label: copy.reject, variant: .secondary, size: .sm) { onRespondRequest?(r.requestId, false) }
                            ButtonView(label: copy.approve, variant: .primary, size: .sm) { onRespondRequest?(r.requestId, true) }
                        }
                    }
                    .listStyle(.plain)
                }
            }
        }
        .background(colors.bgPrimary.ignoresSafeArea())
    }

    /// Every member with a search field; choosing one who can be managed closes the sheet and opens the
    /// same member dialog as the grid.
    private var membersSheet: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let members = model?.members ?? []
        let key = MemberSearchKey(groupId: model?.groupId, revision: memberRosterRevision, memberIds: members.map(\.id),
                                  query: memberQuery.trimmingCharacters(in: .whitespacesAndNewlines))
        let searched = memberSearchResult?.key == key ? memberSearchResult?.members : nil
        let matching = Self.visibleMembers(members, query: memberQuery, searched: searched, remoteEnabled: onSearchMembers != nil)
        return VStack(spacing: 0) {
            sheetHeader(strings.groupDetailMembersTitle(model?.memberCount ?? members.count)) { showMembers = false }
            SearchBarView(text: $memberQuery, placeholder: strings.groupDetailSearchMembers, loading: memberSearchLoading)
                .padding(.horizontal, FlareSizes.spacingLg)
                .padding(.bottom, FlareSizes.spacingSm)
            if let memberSearchError {
                EmptyStateView(title: memberSearchError, actionText: onSearchMembers != nil ? strings.retry : nil,
                               icon: "warning", tone: .error,
                               onAction: { memberSearchRetry &+= 1 })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if memberSearchLoading && matching.isEmpty {
                EmptyStateView(title: labels.loading ?? "", icon: "people", loading: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if matching.isEmpty {
                EmptyStateView(title: strings.groupDetailNoMatchingMembers,
                               actionText: memberQuery.trimmingCharacters(in: .whitespaces).isEmpty ? nil : strings.clearSearch,
                               icon: "search", onAction: { memberQuery = "" })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matching) { member in
                            ContactItemView(item: member, showPresence: false,
                                            onSelect: memberSelectable(member) ? { chooseListedMember(member) } : nil)
                                .padding(.horizontal, FlareSizes.spacingMd)
                                .padding(.vertical, FlareSizes.spacingSm)
                        }
                    }
                }
            }
        }
        .background(colors.bgPrimary.ignoresSafeArea())
        .task(id: MemberSearchRun(key: key, retry: memberSearchRetry)) { await runMemberSearch(key) }
    }

    @MainActor private func runMemberSearch(_ key: MemberSearchKey) async {
        memberSearchResult = nil
        memberSearchError = nil
        memberSearchLoading = false
        guard let onSearchMembers, key.groupId != nil, !key.query.isEmpty else { return }
        do {
            try await Task.sleep(nanoseconds: 250_000_000)
            memberSearchLoading = true
            let found = try await onSearchMembers(key.query)
            guard !Task.isCancelled else { return }
            memberSearchResult = (key, found)
        } catch {
            guard !Task.isCancelled else { return }
            memberSearchResult = (key, [])
            memberSearchError = error.localizedDescription.isEmpty ? strings.groupDetailNoMatchingMembers : error.localizedDescription
        }
        memberSearchLoading = false
    }

    /// Whether choosing `member` offers anything: the host allows at least one action on them.
    private func memberSelectable(_ member: Contact) -> Bool {
        !actions(for: member.id).isEmpty || canRequestFriend(member.id)
    }

    private func chooseListedMember(_ member: Contact) {
        pendingMemberAction = member
        showMembers = false
    }

    private var inviteLinkSheet: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        return VStack(spacing: 0) {
            sheetHeader(copy.inviteLink) { showInviteLink = false }
            VStack(spacing: FlareSizes.spacingLg) {
                Text(copy.inviteLinkHint)
                    .font(.system(size: FlareSizes.fontSizeSm)).foregroundColor(colors.textSecondary)
                    .multilineTextAlignment(.center)
                if loadingInviteLink {
                    EmptyStateView(title: labels.generating ?? "", icon: "link", loading: true).frame(maxWidth: .infinity)
                } else if let code = inviteCode, !code.isEmpty {
                    if let inviteUrl, !inviteUrl.isEmpty, let m = model {
                        QRCardView(name: m.name.isEmpty ? displayName(m) : m.name, subtitle: copy.inviteLinkHint,
                                   avatarURL: m.avatarURL, qrPayload: inviteUrl)
                    }
                    InviteCodeCopyView(code: code, copyLabel: copy.copyCode, copiedLabel: copy.copied)
                    if let inviteUrl, !inviteUrl.isEmpty {
                        InviteCodeCopyView(code: inviteUrl, copyLabel: labels.copyInviteLink ?? copy.inviteLink,
                                           copiedLabel: copy.copied, showsCode: false)
                    }
                } else {
                    Text(copy.cannotGenerate).font(.system(size: FlareSizes.fontSizeMd)).foregroundColor(colors.textTertiary)
                        .frame(maxWidth: .infinity)
                }
                Spacer()
            }
            .padding(FlareSizes.spacingLg)
            .frame(maxWidth: .infinity)
        }
        .background(colors.bgPrimary.ignoresSafeArea())
    }

    private var inviteMembersSheet: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let memberIds = Set(model?.members.map { $0.id } ?? [])
        let invitable = invitableContacts.filter { !memberIds.contains($0.id) }
        return VStack(spacing: 0) {
            sheetHeader(copy.invite) { showInvite = false }
            InviteMemberPicker(contacts: invitable, emptyText: copy.inviteEmpty,
                               inviteLabel: copy.invite, cancelLabel: copy.cancel,
                               onCancel: { showInvite = false },
                               onConfirm: { ids in showInvite = false; onInviteMembers?(ids) })
        }
        .background(colors.bgPrimary.ignoresSafeArea())
    }

    /// Cross-platform sheet header (the kit also builds on macOS, where iOS navigation-bar
    /// toolbars are unavailable): a centered title with a trailing Done button. The kit sheet is presented with
    /// its title hidden, so this is the one visible title and Done closes it in either form (sheet or Modal).
    private func sheetHeader(_ title: String, _ onDone: @escaping () -> Void) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        return ZStack {
            Text(title).font(.system(size: FlareSizes.fontSizeXl, weight: .semibold)).foregroundColor(colors.textPrimary)
            HStack {
                Spacer()
                Button(copy.done) { onDone() }.foregroundColor(colors.primaryText)
            }
        }
        .padding(FlareSizes.spacingLg)
    }
}

// MARK: - Supporting views

/// A member-sheet action as a full-width row: the kit touch target, the danger colour for destructive actions,
/// the secondary text colour for cancel.
private struct FlareGroupSheetRowStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let tint: Color = configuration.role == .destructive ? colors.errorText
            : configuration.role == .cancel ? colors.textSecondary : colors.textPrimary
        return configuration.label
            .font(.system(size: FlareSizes.fontSizeLg))
            .foregroundColor(tint)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTarget)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
                .fill(configuration.isPressed ? colors.bgSecondary : Color.clear))
            .opacity(isEnabled ? 1 : FlareOpacity.disabled)
    }
}

/// The join-policy sheet's body: the choices as a kit radio group starting at the current policy — none when it is
/// unknown, and then save waits for a pick — over [cancel · save] (Vue); saving reports the pick.
struct FlareGroupJoinPolicyPicker: View {
    let policy: FlareGroupJoinPolicy?
    let options: [FlareSelectOption]
    var cancelLabel = ""
    var saveLabel = ""
    var onCancel: () -> Void = {}
    let onPick: (FlareGroupJoinPolicy) -> Void
    @State private var draft: String?

    var body: some View {
        let picked = FlareGroupJoinPolicy(rawValue: draft ?? policy?.rawValue ?? "")
        VStack(spacing: FlareSizes.spacingLg) {
            RadioGroupView(options: options, selection: Binding(
                get: { draft ?? policy?.rawValue ?? "" },
                set: { draft = $0 }
            ), vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: FlareSizes.spacingMd) {
                ButtonView(label: cancelLabel, variant: .secondary, size: .sm, block: true, action: onCancel)
                ButtonView(label: saveLabel, size: .sm, disabled: picked == nil, block: true) {
                    if let picked { onPick(picked) }
                }
            }
        }
        .padding(.horizontal, FlareSizes.spacingLg)
        .padding(.bottom, FlareSizes.spacingLg)
    }
}

/// Invite-code display + copy button (used by ``FlareGroupDetail``'s invite-link sheet).
private struct InviteCodeCopyView: View {
    let code: String
    let copyLabel: String
    let copiedLabel: String
    var showsCode = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @State private var copied = false

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(spacing: FlareSizes.spacingLg) {
            if showsCode {
            Text(code)
                .font(.system(size: FlareSizes.fontSize2xl, weight: .semibold, design: .monospaced))
                .foregroundColor(colors.textPrimary)
                .textSelection(.enabled)
                .padding(FlareSizes.spacingLg)
                .frame(maxWidth: .infinity)
                .background(colors.bgSecondary)
                .cornerRadius(FlareSizes.radiusMd)
            }
            ButtonView(label: copied ? copiedLabel : copyLabel, variant: copied ? .secondary : .primary,
                       block: true, icon: copied ? "check" : "copy") {
                #if canImport(UIKit)
                UIPasteboard.general.string = code
                #endif
                copied = true
            }
        }
        // "Copied" for 1.6 s, then the key offers copying again (Vue).
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            copied = false
        }
    }
}

/// Multi-select contact picker for group invites — checkbox rows + a confirm button.
private struct InviteMemberPicker: View {
    let contacts: [Contact]
    let emptyText: String
    let inviteLabel: String
    let cancelLabel: String
    let onCancel: () -> Void
    let onConfirm: ([String]) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @State private var picked: Set<String> = []

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(spacing: 0) {
            if contacts.isEmpty {
                EmptyStateView(title: emptyText, icon: "people")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(contacts) { c in
                    Button {
                        if picked.contains(c.id) { picked.remove(c.id) } else { picked.insert(c.id) }
                    } label: {
                        HStack(spacing: FlareSizes.spacingMd) {
                            AvatarView(userId: c.id, displayName: c.name, avatarURL: c.avatarURL, size: 40)
                            Text(c.name).foregroundColor(colors.textPrimary)
                            Spacer()
                            CheckboxView(isOn: .constant(picked.contains(c.id)))
                                .allowsHitTesting(false)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
            HStack(spacing: FlareSizes.spacingMd) {
                ButtonView(label: cancelLabel, variant: .secondary, block: true) { onCancel() }
                ButtonView(label: inviteLabel, variant: .primary, block: true,
                           action: picked.isEmpty ? nil : { onConfirm(Array(picked)) })
            }
            .padding(FlareSizes.spacingLg)
        }
    }
}
