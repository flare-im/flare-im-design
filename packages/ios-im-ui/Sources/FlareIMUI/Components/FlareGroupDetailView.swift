import SwiftUI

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
    @ScaledMetric(relativeTo: .body) private var applicantSize = FlareSizes.fontSizeXl
    @ScaledMetric(relativeTo: .footnote) private var requestMessageSize = FlareSizes.fontSizeMd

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

    /// The management entries the host's capabilities name; nothing else is offered.
    private var entries: Set<FlareGroupManagementEntry> { Set(groupManagementEntries(model?.capabilities)) }
    private func can(_ entry: FlareGroupManagementEntry) -> Bool { entries.contains(entry) }

    /// What the host lets the viewer do to `memberId`; a member with nothing to do opens no sheet.
    private func actions(for memberId: String) -> [FlareMemberRoleActionEntry] {
        guard let model else { return [] }
        return groupDetailMemberActions(model: model, memberId: memberId)
    }

    private func canRequestFriend(_ memberId: String) -> Bool {
        Self.memberCanRequestFriend(memberId, in: model, hasHandler: onRequestFriend != nil)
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
            DangerConfirmView(title: copy.transferOwner, description: copy.transferDescription(for: target.name),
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
                            AvatarView(userId: r.applicantId, displayName: r.applicantName, avatarURL: r.avatarURL,
                                       size: FlareSizes.avatarSize)
                            VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                                Text(r.applicantName).font(.system(size: applicantSize, weight: .medium))
                                    .foregroundColor(colors.textPrimary)
                                if let message = r.message, !message.isEmpty {
                                    Text(message).font(.system(size: requestMessageSize))
                                        .foregroundColor(colors.textTertiary).lineLimit(1)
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
