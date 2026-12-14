package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch

private val groupDetailDefaults = FlareStrings()

/** Labels for [FlareGroupDetail]. Hosts may override individual entries. */
data class FlareGroupDetailLabels(
    val fallbackTitle: String = groupDetailDefaults.groupDetailFallbackTitle,
    val back: String = groupDetailDefaults.back,
    val unavailable: String = groupDetailDefaults.groupDetailUnavailable,
    val unavailableHint: String = groupDetailDefaults.groupDetailUnavailableHint,
    val notSet: String = groupDetailDefaults.groupDetailNotSet,
    /** Shown in place of a switch whose state could not be read; the copy lives in [FlareStrings]. */
    val settingUnavailable: String = groupDetailDefaults.groupDetailSettingUnavailable,
    // 群信息
    val name: String = groupDetailDefaults.groupDetailName,
    val announcement: String = groupDetailDefaults.groupDetailAnnouncement,
    val members: String = groupDetailDefaults.groupDetailMembers,
    // 我在本群
    val myRemarkName: String = groupDetailDefaults.groupDetailMyRemarkName,
    val remarkPlaceholder: String = groupDetailDefaults.groupDetailRemarkPlaceholder,
    val myNickname: String = groupDetailDefaults.groupDetailMyNickname,
    val muteNotif: String = groupDetailDefaults.groupDetailMuteNotif,
    val pinGroup: String = groupDetailDefaults.groupDetailPinGroup,
    // 群管理
    val discoverable: String = groupDetailDefaults.groupDetailDiscoverable,
    val joinMode: String = groupDetailDefaults.groupDetailJoinMode,
    val joinRequests: String = groupDetailDefaults.groupDetailJoinRequests,
    val muteAll: String = groupDetailDefaults.groupDetailMuteAll,
    val inviteLink: String = groupDetailDefaults.groupDetailInviteLink,
    // 群权限
    val onlyAdminAtAll: String = groupDetailDefaults.groupDetailOnlyAdminAtAll,
    val onlyAdminPin: String = groupDetailDefaults.groupDetailOnlyAdminPin,
    val shareCard: String = groupDetailDefaults.groupDetailShareCard,
    val forbidGroupFriendRequests: String = groupDetailDefaults.groupDetailForbidGroupFriendRequests,
    // 进群方式 options
    val joinOpen: String = groupDetailDefaults.groupDetailJoinOpen,
    val joinApproval: String = groupDetailDefaults.groupDetailJoinApproval,
    val joinInvite: String = groupDetailDefaults.groupDetailJoinInvite,
    // Footer
    val message: String = groupDetailDefaults.sendMessage,
    val leave: String = groupDetailDefaults.groupDetailLeave,
    val dissolve: String = groupDetailDefaults.groupDetailDissolve,
    // Edit sheets
    val editName: String = groupDetailDefaults.groupDetailEditName,
    val editAnnouncement: String = groupDetailDefaults.groupDetailEditAnnouncement,
    val nicknamePlaceholder: String = groupDetailDefaults.groupDetailNicknamePlaceholder,
    val save: String = groupDetailDefaults.groupDetailSave,
    val cancel: String = groupDetailDefaults.cancel,
    // Member management
    val memberManage: String = groupDetailDefaults.groupDetailMemberManage,
    val setAdmin: String = groupDetailDefaults.groupDetailSetAdmin,
    val unsetAdmin: String = groupDetailDefaults.groupDetailUnsetAdmin,
    val mute: String = groupDetailDefaults.groupDetailMute,
    val unmute: String = groupDetailDefaults.groupDetailUnmute,
    val transferOwner: String = groupDetailDefaults.groupDetailTransferOwner,
    val removeMember: String = groupDetailDefaults.groupDetailRemoveMember,
    /** Template with {name} for the new owner. */
    val transferConfirm: String = groupDetailDefaults.groupDetailTransferConfirm,
    val confirmTransfer: String = groupDetailDefaults.groupDetailConfirmTransfer,
    // Invite members
    val invite: String = groupDetailDefaults.groupDetailInvite,
    // Join requests
    val loading: String = groupDetailDefaults.groupDetailLoading,
    val noRequests: String = groupDetailDefaults.groupDetailNoRequests,
    val reject: String = groupDetailDefaults.reject,
    val approve: String = groupDetailDefaults.groupDetailApprove,
    // Invite link
    val inviteLinkHint: String = groupDetailDefaults.groupDetailInviteLinkHint,
    val generating: String = groupDetailDefaults.groupDetailGenerating,
    val inviteCodeLabel: String = groupDetailDefaults.groupDetailInviteCodeLabel,
    val copyCode: String = groupDetailDefaults.groupDetailCopyCode,
    val cannotGenerate: String = groupDetailDefaults.groupDetailCannotGenerate,
    val close: String = groupDetailDefaults.close,
) {
    internal fun transferDescription(name: String): String = transferConfirm.replace("{name}", name)
}

/** The host's [LocalFlareStrings] supplies the labels unless explicit labels are passed. */
fun flareGroupDetailLabels(strings: FlareStrings): FlareGroupDetailLabels = FlareGroupDetailLabels(
    fallbackTitle = strings.groupDetailFallbackTitle,
    back = strings.back,
    unavailable = strings.groupDetailUnavailable,
    unavailableHint = strings.groupDetailUnavailableHint,
    notSet = strings.groupDetailNotSet,
    settingUnavailable = strings.groupDetailSettingUnavailable,
    name = strings.groupDetailName,
    announcement = strings.groupDetailAnnouncement,
    members = strings.groupDetailMembers,
    myRemarkName = strings.groupDetailMyRemarkName,
    remarkPlaceholder = strings.groupDetailRemarkPlaceholder,
    myNickname = strings.groupDetailMyNickname,
    muteNotif = strings.groupDetailMuteNotif,
    pinGroup = strings.groupDetailPinGroup,
    discoverable = strings.groupDetailDiscoverable,
    joinMode = strings.groupDetailJoinMode,
    joinRequests = strings.groupDetailJoinRequests,
    muteAll = strings.groupDetailMuteAll,
    inviteLink = strings.groupDetailInviteLink,
    onlyAdminAtAll = strings.groupDetailOnlyAdminAtAll,
    onlyAdminPin = strings.groupDetailOnlyAdminPin,
    shareCard = strings.groupDetailShareCard,
    forbidGroupFriendRequests = strings.groupDetailForbidGroupFriendRequests,
    joinOpen = strings.groupDetailJoinOpen,
    joinApproval = strings.groupDetailJoinApproval,
    joinInvite = strings.groupDetailJoinInvite,
    message = strings.sendMessage,
    leave = strings.groupDetailLeave,
    dissolve = strings.groupDetailDissolve,
    editName = strings.groupDetailEditName,
    editAnnouncement = strings.groupDetailEditAnnouncement,
    nicknamePlaceholder = strings.groupDetailNicknamePlaceholder,
    save = strings.groupDetailSave,
    cancel = strings.cancel,
    memberManage = strings.groupDetailMemberManage,
    setAdmin = strings.groupDetailSetAdmin,
    unsetAdmin = strings.groupDetailUnsetAdmin,
    mute = strings.groupDetailMute,
    unmute = strings.groupDetailUnmute,
    transferOwner = strings.groupDetailTransferOwner,
    removeMember = strings.groupDetailRemoveMember,
    transferConfirm = strings.groupDetailTransferConfirm,
    confirmTransfer = strings.groupDetailConfirmTransfer,
    invite = strings.groupDetailInvite,
    loading = strings.groupDetailLoading,
    noRequests = strings.groupDetailNoRequests,
    reject = strings.reject,
    approve = strings.groupDetailApprove,
    inviteLinkHint = strings.groupDetailInviteLinkHint,
    generating = strings.groupDetailGenerating,
    inviteCodeLabel = strings.groupDetailInviteCodeLabel,
    copyCode = strings.groupDetailCopyCode,
    cannotGenerate = strings.groupDetailCannotGenerate,
    close = strings.close,
)

/** Only [code] is displayed and copied. [qrPayload] is an optional, separately encoded URL. */
data class FlareGroupInvite(val code: String, val qrPayload: String?)

/**
 * The group name and a single line of members open the searchable roster. Member keys keep their
 * own actions, including the invite key when available. A manager can rename from the settings list.
 * The flat settings rows, member sheets and editing dialogs render [model] and emit host intents.
 *
 * Every management entry follows the host's answer: [FlareGroupDetailModel.capabilities] through
 * [groupManagementEntries], and each member's sheet through [FlareGroupDetailModel.memberActions]
 * ([groupDetailMemberActions]); an empty section is not drawn. The kit reads no role or owner rule of its own.
 *
 * The announcement opens a reading sheet with an edit key for managers. Like the name and nickname
 * editors, it starts from the current value. With [submitEdit] the editor waits
 * for the host's write: busy while it runs, open with the draft and the error when it throws, closed when it returns.
 * Without it the matching update callback fires and the editor closes, as before.
 *
 * Member intents carry the state the user asked for ([onPromoteMember] `admin`, [onMuteMember]
 * `muted`), read from [model] when the action is tapped. Removing a member and leaving /
 * dissolving are emitted as tapped: the host confirms them (e.g. with [DangerConfirm]) because it
 * owns the busy and error states of the write. [headerActions] fills the end of the header row.
 *
 * [onSearchHistory] adds a search row after the announcement. [afterInfo] follows the group info section.
 * [extraActions] adds host actions before the final leave row.
 * The message button is drawn only when [onOpenChat] is set.
 *
 * Mirrors the Vue kit's `FlareGroupDetail.vue`.
 */
@Composable
fun FlareGroupDetail(
    model: FlareGroupDetailModel?,
    onSearchHistory: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
    loading: Boolean = false,
    joinRequests: List<FlareGroupJoinRequestView> = emptyList(),
    loadingJoinRequests: Boolean = false,
    invite: FlareGroupInvite? = null,
    loadingInviteLink: Boolean = false,
    invitableContacts: List<Contact> = emptyList(),
    labels: FlareGroupDetailLabels = flareGroupDetailLabels(flareStrings()),
    /** Shows the back control, which system back also runs; null for an embedded pane with no way back. */
    onBack: (() -> Unit)? = null,
    /** Host controls at the end of the header row (e.g. an overflow menu). */
    headerActions: (@Composable RowScope.() -> Unit)? = null,
    /** The page heading defaults to the localized chat details title. */
    title: String? = null,
    /** Host content under the header, over the page (e.g. a refresh-failed banner). */
    notice: (@Composable () -> Unit)? = null,
    /** Host content after the group information section (e.g. the announcement read bar). */
    afterInfo: (@Composable () -> Unit)? = null,
    /**
     * Opens a chat with the group's members; the message button is drawn only when this is set.
     * Carries the member ids and the group name so the host does not have to re-derive them;
     * Vue emits `openChat({ userIds, name })` and Flutter passes `(List<String>, String)` — this
     * matches them.
     */
    onOpenChat: ((List<String>, String) -> Unit)? = null,
    /** Awaits the host's write of an edit before the editor closes; a throw keeps the editor open with its draft and the error. */
    submitEdit: (suspend (kind: FlareGroupDetailEditKind, value: String) -> Unit)? = null,
    onUpdateName: (String) -> Unit = {},
    onUpdateAnnouncement: (String) -> Unit = {},
    onUpdateMyNickname: (String) -> Unit = {},
    /** Controls whether this group is returned by public group search. */
    onToggleDiscoverable: (Boolean) -> Unit = {},
    /** Sets how people join; the join policy row opens its picker only when this is set. */
    onSetJoinPolicy: ((FlareGroupJoinPolicy) -> Unit)? = null,
    onToggleMuteAll: (Boolean) -> Unit = {},
    /** key ∈ {"onlyAdminCanAtAll", "onlyAdminCanPin", "shareCardPermission", "forbidGroupFriendRequests"}. */
    onSetFlag: (String, Boolean) -> Unit = { _, _ -> },
    onToggleMyMuted: (Boolean) -> Unit = {},
    onToggleMyPinned: (Boolean) -> Unit = {},
    onLoadJoinRequests: () -> Unit = {},
    onRespondRequest: (String, Boolean) -> Unit = { _, _ -> },
    onEnsureInviteLink: () -> Unit = {},
    /** `admin` true makes the member an admin, false revokes it; the action shows only with this callback. */
    onPromoteMember: ((userId: String, admin: Boolean) -> Unit)? = null,
    /** `muted` true mutes the member, false lifts it; the action shows only with this callback. */
    onMuteMember: ((userId: String, muted: Boolean) -> Unit)? = null,
    onTransferOwner: (String) -> Unit = {},
    onRemoveMember: (String) -> Unit = {},
    /** Opens the host's existing friend-request flow only for a member the host permits. */
    onRequestFriend: ((String) -> Unit)? = null,
    onLoadContacts: () -> Unit = {},
    onInviteMembers: (List<String>) -> Unit = {},
    /**
     * Optional host-backed member search. When set, the members sheet delegates non-empty queries
     * to the host (for `im.group.search_members`) instead of filtering the loaded preview/list.
     */
    onSearchMembers: (suspend (String) -> List<Contact>)? = null,
    onLeave: () -> Unit = {},
    /** 宿主自己的操作，画在「退出群聊」上方（FR-046）。 */
    extraActions: List<FlareDetailExtraAction> = emptyList(),
    onExtraAction: ((String) -> Unit)? = null,
) {
    val colors = flareColors()
    var announcementOpen by remember(model?.groupId) { mutableStateOf(false) }
    val detailScroll = rememberScrollState()
    FlareNativeBackEffect(enabled = onBack != null) { onBack?.invoke() }

    // The name, announcement and nickname editors: the kit prompt presenter, owned by the page so it needs no host presenter.
    val editor = rememberFlareDialogState()
    val scope = rememberCoroutineScope()
    val latestSubmitEdit by rememberUpdatedState(submitEdit)
    val latestUpdateName by rememberUpdatedState(onUpdateName)
    val latestUpdateAnnouncement by rememberUpdatedState(onUpdateAnnouncement)
    val latestUpdateMyNickname by rememberUpdatedState(onUpdateMyNickname)
    fun edit(kind: FlareGroupDetailEditKind) {
        val current = model ?: return
        scope.launch {
            editor.prompt(groupDetailEditPrompt(kind, current, labels) { value ->
                groupDetailSaveEdit(kind, value, latestSubmitEdit, latestUpdateName, latestUpdateAnnouncement, latestUpdateMyNickname)
            })
        }
    }
    // Governance sheets / dialogs
    var joinModeOpen by remember { mutableStateOf(false) }
    var joinRequestsOpen by remember { mutableStateOf(false) }
    var inviteLinkOpen by remember { mutableStateOf(false) }
    var inviteMembersOpen by remember { mutableStateOf(false) }
    // Per-member management: selected member id
    var memberSheet by remember { mutableStateOf<String?>(null) }
    var membersOpen by remember { mutableStateOf(false) }
    var transferTarget by remember { mutableStateOf<String?>(null) }
    // The member sheet draws what the host allows for that member and the host can act on; nothing opens no sheet.
    fun sheetEntries(m: FlareGroupDetailModel, id: String): List<FlareMemberRoleActionEntry> =
        groupDetailMemberActions(m, id).filter { entry ->
            when (entry.action) {
                FlareMemberRoleAction.Promote, FlareMemberRoleAction.Demote -> onPromoteMember != null
                FlareMemberRoleAction.Mute, FlareMemberRoleAction.Unmute -> onMuteMember != null
                FlareMemberRoleAction.TransferOwner, FlareMemberRoleAction.Remove -> true
            }
        }

    fun hasMemberActions(m: FlareGroupDetailModel, id: String): Boolean =
        sheetEntries(m, id).isNotEmpty() || groupMemberCanRequestFriend(m, id, onRequestFriend != null)

    val offered = model?.let { groupManagementEntries(it.capabilities).toSet() }.orEmpty()
    fun can(entry: FlareGroupManagementEntry) = entry in offered
    Column(modifier.fillMaxSize().background(colors.bgPrimary)) {
        FlarePageHeader(
            title ?: LocalFlareAppStrings.current.groupDetailTitle, onBack, subPage = true, backLabel = labels.back,
            actions = headerActions,
        )
        notice?.invoke()

        if (model == null) {
            if (loading) {
                Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                    BusySpinner(FlareSizes.iconSizeXl, flareColors().primaryText, flareStrings().loading)
                }
            } else {
                EmptyState(title = labels.unavailable, description = labels.unavailableHint, icon = "group")
            }
            return@Column
        }

        val m = model
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(detailScroll)) {
            GroupDetailMembers(
                m, labels, showAdd = can(FlareGroupManagementEntry.InviteMembers),
                onOpen = { membersOpen = true },
                onSelect = { id -> if (hasMemberActions(m, id)) memberSheet = id },
                onInvite = { onLoadContacts(); inviteMembersOpen = true },
            )
            FlareGroupedCard {
                ChatDetailRow(
                    item = groupAnnouncementRow(m, labels),
                    onSelect = {
                        if (m.announcement.isNullOrEmpty() && can(FlareGroupManagementEntry.EditAnnouncement)) {
                            edit(FlareGroupDetailEditKind.Announcement)
                        } else announcementOpen = true
                    },
                )
                if (onSearchHistory != null) ChatDetailRow(
                    SettingsItem("searchHistory", LocalFlareAppStrings.current.chatSearchHistory, icon = "search"),
                    onSelect = { onSearchHistory() },
                )
            }
            afterInfo?.let { slot ->
                Box(Modifier.fillMaxWidth().padding(start = pageInset, end = pageInset, bottom = FlareSizes.spacingSm)) {
                    slot()
                }
            }

            FlareGroupedCard {
                groupPersonalRows(m, labels, can(FlareGroupManagementEntry.EditName)).forEach { row ->
                    ChatDetailRow(
                        item = row,
                        onSelect = {
                            when (it.key) {
                                "myRemarkName" -> edit(FlareGroupDetailEditKind.Remark)
                                "myNickname" -> edit(FlareGroupDetailEditKind.Nickname)
                                "name" -> edit(FlareGroupDetailEditKind.Name)
                            }
                        },
                        onToggle = { item, value ->
                            when (item.key) {
                                "myMuted" -> onToggleMyMuted(value)
                                "myPinned" -> onToggleMyPinned(value)
                            }
                        },
                    )
                }
            }

            GroupManagementRows(
                m, labels, offered, joinRequests.size, onToggleDiscoverable, onToggleMuteAll,
                onJoinPolicy = if (onSetJoinPolicy != null) ({ joinModeOpen = true }) else null,
                onJoinRequests = { onLoadJoinRequests(); joinRequestsOpen = true },
                onInviteLink = { onEnsureInviteLink(); inviteLinkOpen = true },
            )
            GroupPermissionRows(m, labels, offered, onSetFlag)

            extraActions.forEach { action ->
                ChatDetailRow(
                    item = SettingsItem("extra:${action.id}", action.label, icon = action.icon, kind = FlareSettingKind.Action, danger = action.danger),
                    onSelect = { onExtraAction?.invoke(action.id) },
                )
            }
            SettingsSectionGap()
            ChatDetailRow(groupExitRow(labels, can(FlareGroupManagementEntry.Dissolve)), onSelect = { onLeave() })
        }
        onOpenChat?.let { openChat ->
            Box(Modifier.fillMaxWidth().background(colors.bgPrimary)
                .padding(horizontal = pageInset, vertical = FlareSizes.spacingSm)) {
                Button(
                    label = labels.message, size = FlareControlSize.Lg, block = true,
                    onClick = { openChat(m.members.map { it.id }, m.name) },
                )
            }
        }
    }

    // ── Edit name / announcement / nickname ─────────────────────────────────────
    FlareDialogPresenter(editor)

    if (announcementOpen && model != null) {
        GroupAnnouncementSheet(
            model, labels, canEdit = can(FlareGroupManagementEntry.EditAnnouncement),
            onClose = { announcementOpen = false }, onEdit = { edit(FlareGroupDetailEditKind.Announcement) },
        )
    }

    // ── All members ─────────────────────────────────────────────────────────────
    if (membersOpen && model != null) {
        val m = model
        val strings = flareStrings()
        var query by remember { mutableStateOf("") }
        var remoteMembers by remember(m.groupId, m.members, query) { mutableStateOf<List<Contact>?>(null) }
        var searchingMembers by remember(m.groupId, m.members, query) { mutableStateOf(false) }
        var memberSearchError by remember(m.groupId, m.members, query) { mutableStateOf<String?>(null) }
        val latestSearch by rememberUpdatedState(onSearchMembers)
        LaunchedEffect(m.groupId, m.members, query, onSearchMembers != null) {
            val search = latestSearch
            val trimmed = query.trim()
            if (search == null || trimmed.isEmpty()) return@LaunchedEffect
            delay(250)
            searchingMembers = true
            val result = runCatching { search(trimmed) }
            ensureActive()
            result
                .onSuccess { remoteMembers = it }
                .onFailure { remoteMembers = emptyList(); memberSearchError = it.message ?: strings.groupDetailNoMatchingMembers }
            searchingMembers = false
        }
        val matching = remember(m.members, query, remoteMembers, onSearchMembers) {
            visibleGroupMembers(m.members, query, remoteMembers, onSearchMembers != null)
        }
        BottomSheet(onClose = { membersOpen = false }, title = strings.groupDetailMembersTitle(m.memberCount), fill = true) {
            Box(Modifier.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm)) {
                SearchBar(value = query, onValueChange = { query = it }, placeholder = strings.groupDetailSearchMembers, loading = searchingMembers)
            }
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                when {
                    memberSearchError != null -> Text(
                        memberSearchError.orEmpty(), color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
                    )
                    searchingMembers && matching.isEmpty() -> BusySpinner(FlareSizes.iconSizeXl, colors.primaryText, strings.loading)
                    matching.isEmpty() -> Text(
                        strings.groupDetailNoMatchingMembers, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg,
                    )
                    else -> ContactList(
                        items = matching,
                        indexed = false,
                        onSelect = { member ->
                            if (hasMemberActions(m, member.id)) { membersOpen = false; memberSheet = member.id }
                        },
                    )
                }
            }
        }
    }

    // ── Per-member management ───────────────────────────────────────────────────
    val selected = memberSheet
    if (selected != null && model != null) {
        val m = model
        BottomSheet(onClose = { memberSheet = null }, title = labels.memberManage) {
            Column(
                Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                    .padding(FlareSizes.spacingLg),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                if (groupMemberCanRequestFriend(m, selected, onRequestFriend != null)) {
                    MemberActionButton(flareStrings().groupDetailRequestFriend) {
                        if (groupMemberCanRequestFriend(model, selected, onRequestFriend != null)) {
                            memberSheet = null
                            onRequestFriend?.invoke(selected)
                        }
                    }
                }
                for (entry in sheetEntries(m, selected)) {
                    when (entry.action) {
                        FlareMemberRoleAction.Promote, FlareMemberRoleAction.Demote -> onPromoteMember?.let { promote ->
                            MemberActionButton(if (entry.action == FlareMemberRoleAction.Demote) labels.unsetAdmin else labels.setAdmin) {
                                memberSheet = null
                                promote(selected, groupMemberAdminTarget(m, selected))
                            }
                        }
                        FlareMemberRoleAction.Mute, FlareMemberRoleAction.Unmute -> onMuteMember?.let { mute ->
                            MemberActionButton(if (entry.action == FlareMemberRoleAction.Unmute) labels.unmute else labels.mute) {
                                memberSheet = null
                                mute(selected, groupMemberMuteTarget(m, selected))
                            }
                        }
                        FlareMemberRoleAction.TransferOwner ->
                            MemberActionButton(labels.transferOwner) { transferTarget = selected; memberSheet = null }
                        FlareMemberRoleAction.Remove ->
                            MemberActionButton(labels.removeMember, FlareButtonVariant.Danger) { memberSheet = null; onRemoveMember(selected) }
                    }
                }
            }
        }
    }

    // ── Transfer owner confirm ──────────────────────────────────────────────────
    transferTarget?.let { target ->
        val name = model?.members?.firstOrNull { it.id == target }?.name ?: ""
        DangerConfirm(
            title = labels.transferOwner,
            description = labels.transferDescription(name),
            target = "",
            confirmText = labels.confirmTransfer,
            cancelText = labels.cancel,
            onConfirm = { transferTarget = null; onTransferOwner(target) },
            onCancel = { transferTarget = null },
        )
    }

    // ── Join policy ─────────────────────────────────────────────────────────────
    val setJoinPolicy = onSetJoinPolicy
    if (joinModeOpen && model != null && setJoinPolicy != null) {
        // An unknown policy opens with nothing selected; saving waits for a choice.
        var draft by remember(model.joinPolicy) { mutableStateOf(model.joinPolicy) }
        FormDialog(
            title = labels.joinMode,
            confirmLabel = labels.save,
            cancelLabel = labels.cancel,
            onClose = { joinModeOpen = false },
            onConfirm = { draft?.let { policy -> joinModeOpen = false; setJoinPolicy(policy) } },
            confirmEnabled = draft != null,
        ) {
            RadioGroup(
                options = FlareGroupJoinPolicy.entries.map { FlareSelectOption(it.name, groupJoinPolicyLabel(it, labels)) },
                value = draft?.name.orEmpty(), vertical = true,
                onSelect = { name -> draft = FlareGroupJoinPolicy.entries.firstOrNull { it.name == name } },
            )
        }
    }

    if (joinRequestsOpen) {
        GroupJoinRequestsSheet(labels, joinRequests, loadingJoinRequests, onRespondRequest) { joinRequestsOpen = false }
    }
    if (inviteLinkOpen) {
        GroupInviteLinkSheet(labels, model, invite, loadingInviteLink) { inviteLinkOpen = false }
    }

    // ── Invite members ──────────────────────────────────────────────────────────
    if (inviteMembersOpen) {
        GroupInviteMembersSheet(
            labels, model?.members.orEmpty(), invitableContacts,
            onClose = { inviteMembersOpen = false }, onInvite = onInviteMembers,
        )
    }
}

@Composable
private fun MemberActionButton(
    label: String,
    variant: FlareButtonVariant = FlareButtonVariant.Secondary,
    onClick: () -> Unit,
) {
    Button(
        label = label,
        variant = variant,
        block = true,
        maintainTouchTarget = true,
        onClick = onClick,
    )
}

/** Reuse the grid's single heading for the name. The roster count belongs to accessibility and the sheet. */
@Composable
private fun GroupDetailMembers(
    model: FlareGroupDetailModel,
    labels: FlareGroupDetailLabels,
    showAdd: Boolean,
    onOpen: () -> Unit,
    onSelect: (String) -> Unit,
    onInvite: () -> Unit,
) {
    GroupMemberGrid(
        title = model.name.ifEmpty { labels.fallbackTitle }, memberCountText = { "" },
        total = model.memberCount, onViewAll = onOpen,
        members = groupPreviewMembers(model.members, showAdd), showAdd = showAdd,
        onSelect = onSelect, onAddMember = onInvite,
    )
}

@Composable
private fun GroupManagementRows(
    m: FlareGroupDetailModel,
    labels: FlareGroupDetailLabels,
    offered: Set<FlareGroupManagementEntry>,
    requestCount: Int,
    onToggleDiscoverable: (Boolean) -> Unit,
    onToggleMuteAll: (Boolean) -> Unit,
    onJoinPolicy: (() -> Unit)?,
    onJoinRequests: () -> Unit,
    onInviteLink: () -> Unit,
) {
    fun can(entry: FlareGroupManagementEntry) = entry in offered
    if (can(FlareGroupManagementEntry.Discoverable)) {
        ChatDetailRow(
            item = SettingsItem("discoverable", labels.discoverable, icon = "search", kind = FlareSettingKind.Toggle, value = m.discoverable),
            onToggle = { _, v -> onToggleDiscoverable(v) },
        )
    }
    if (can(FlareGroupManagementEntry.JoinPolicy)) {
        ChatDetailRow(
            item = SettingsItem("joinPolicy", labels.joinMode, icon = "lock", kind = if (onJoinPolicy != null) FlareSettingKind.Navigation else FlareSettingKind.Value, detail = groupJoinPolicyLabel(m.joinPolicy, labels)),
            onSelect = onJoinPolicy?.let { open -> { _ -> open() } },
        )
    }
    if (can(FlareGroupManagementEntry.JoinRequests)) {
        ChatDetailRow(
            item = SettingsItem("joinRequests", labels.joinRequests, icon = "join-request", kind = FlareSettingKind.Navigation, detail = requestCount.takeIf { it > 0 }?.toString()),
            onSelect = { onJoinRequests() },
        )
    }
    if (can(FlareGroupManagementEntry.MuteAll)) {
        ChatDetailRow(
            item = SettingsItem("muteAll", labels.muteAll, icon = "silence", kind = FlareSettingKind.Toggle, value = m.muteAll),
            onToggle = { _, v -> onToggleMuteAll(v) },
        )
    }
    if (can(FlareGroupManagementEntry.InviteLink)) {
        ChatDetailRow(
            item = SettingsItem("inviteLink", labels.inviteLink, icon = "link", kind = FlareSettingKind.Navigation),
            onSelect = { onInviteLink() },
        )
    }
}

@Composable
private fun GroupPermissionRows(
    m: FlareGroupDetailModel,
    labels: FlareGroupDetailLabels,
    offered: Set<FlareGroupManagementEntry>,
    onSetFlag: (String, Boolean) -> Unit,
) {
    fun can(entry: FlareGroupManagementEntry) = entry in offered
    val forbidGroupFriendRequests = m.forbidGroupFriendRequests
    if (m.capabilities.canManageInfo && forbidGroupFriendRequests != null) {
        ChatDetailRow(
            item = SettingsItem("forbidGroupFriendRequests", labels.forbidGroupFriendRequests,
                icon = "lock", kind = FlareSettingKind.Toggle, value = forbidGroupFriendRequests),
            onToggle = { _, v -> onSetFlag("forbidGroupFriendRequests", v) },
        )
    }
    if (can(FlareGroupManagementEntry.OnlyAdminCanAtAll)) {
        ChatDetailRow(
            item = SettingsItem("onlyAdminAtAll", labels.onlyAdminAtAll, icon = "mention", kind = FlareSettingKind.Toggle, value = m.onlyAdminCanAtAll),
            onToggle = { _, v -> onSetFlag("onlyAdminCanAtAll", v) },
        )
    }
    if (can(FlareGroupManagementEntry.OnlyAdminCanPin)) {
        ChatDetailRow(
            item = SettingsItem("onlyAdminPin", labels.onlyAdminPin, icon = "pin", kind = FlareSettingKind.Toggle, value = m.onlyAdminCanPin),
            onToggle = { _, v -> onSetFlag("onlyAdminCanPin", v) },
        )
    }
    if (can(FlareGroupManagementEntry.ShareCardPermission)) {
        ChatDetailRow(
            item = SettingsItem("shareCard", labels.shareCard, icon = "share", kind = FlareSettingKind.Toggle, value = m.shareCardPermission),
            onToggle = { _, v -> onSetFlag("shareCardPermission", v) },
        )
    }
}
