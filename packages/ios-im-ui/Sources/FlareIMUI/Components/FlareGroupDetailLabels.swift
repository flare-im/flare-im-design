import Foundation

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
    /// Ownership transfer confirmation. The {name} placeholder receives the member’s display name.
    public var transferConfirm: String?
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

        func transferDescription(for name: String) -> String {
            transferConfirm.replacingOccurrences(of: "{name}", with: name)
        }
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
            groupName: groupName ?? strings.groupDetailName,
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
