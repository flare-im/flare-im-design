package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch

/**
 * The full data model for [FlareGroupDetail] — a group's settings / management page.
 * Mirrors the Vue kit's `FlareGroupDetailModel` (directory.ts): a presentational
 * snapshot the host maps from its session, plus the flags that gate the management
 * sections. The component renders this and emits intents; the host performs the
 * `im.group.*` writes and refreshes the model.
 */
data class FlareGroupDetailModel(
    val groupId: String,
    val name: String,
    val avatarUrl: String? = null,
    val memberCount: Int = 0,
    val announcement: String? = null,
    val members: List<Contact> = emptyList(),
    val ownerId: String = "",
    val adminIds: List<String> = emptyList(),
    /** Muted member ids — drives the per-member mute action label. */
    val mutedIds: List<String> = emptyList(),
    /**
     * What the viewer may manage, as the host's permission source answers it: each field shows the entries it
     * names ([groupManagementEntries]). The kit derives nothing from roles or [ownerId].
     */
    val capabilities: FlareGroupCapabilities = FlareGroupCapabilities.none,
    /**
     * What the viewer may do to each member, keyed by member id ([groupDetailMemberActions]). A member without
     * an entry gets no member sheet; the host fills it for every member it shows, search results included.
     */
    val memberActions: Map<String, FlareMemberActions> = emptyMap(),
    /** Viewer's own nickname in this group. */
    val myNickname: String? = null,
    /**
     * The name only the viewer sees for this group (Vue `myRemarkName`); null when the viewer's group settings were
     * not read, which leaves the 群备注 row out. Saved through `submitEdit` ([FlareGroupDetailEditKind.Remark]).
     */
    val myRemarkName: String? = null,
    /**
     * Viewer's per-group notification / pin preference; **null when the host could not read it** — the row
     * then reads as unavailable instead of a switch claiming "off" for a setting nobody knows (Vue
     * `FlareGroupDetailModel.myMuted`).
     */
    val myMuted: Boolean? = false,
    val myPinned: Boolean? = false,
    /** Whether the group may appear in public group search. */
    val discoverable: Boolean = false,
    /** How people join; null when the host does not know — the row shows "not set" and nothing is preselected. */
    val joinPolicy: FlareGroupJoinPolicy? = null,
    val muteAll: Boolean = false,
    val onlyAdminCanAtAll: Boolean = false,
    val onlyAdminCanPin: Boolean = false,
    val shareCardPermission: Boolean = false,
    val forbidGroupFriendRequests: Boolean? = null,
)

/** A pending group join request, resolved for display. */
data class FlareGroupJoinRequestView(
    val requestId: String,
    val applicantId: String,
    val applicantName: String,
    val avatarUrl: String? = null,
    val message: String? = null,
)

/**
 * Chinese-default labels for [FlareGroupDetail]. Following the kit convention, strings
 * are passed as params (no Android string resources) so any host can localize.
 */
data class FlareGroupDetailLabels(
    val fallbackTitle: String = "群聊",
    val back: String = "返回",
    val unavailable: String = "群信息不可用",
    val unavailableHint: String = "未连接服务时无法加载群详情。",
    val notSet: String = "未设置",
    /** Shown in place of a switch whose state could not be read; the copy lives in [FlareStrings]. */
    val settingUnavailable: String = FlareStrings().groupDetailSettingUnavailable,
    // Sections
    val infoSection: String = "群信息",
    val myInGroupSection: String = "我在本群",
    val manageSection: String = "群管理",
    val permsSection: String = "群权限",
    // 群信息
    val name: String = "群聊名称",
    val announcement: String = "群公告",
    val members: String = "群成员",
    // 我在本群
    val myRemarkName: String = FlareStrings().groupDetailMyRemarkName,
    val remarkPlaceholder: String = FlareStrings().groupDetailRemarkPlaceholder,
    val myNickname: String = "我的群昵称",
    val muteNotif: String = "消息免打扰",
    val pinGroup: String = "置顶该群",
    // 群管理
    val discoverable: String = FlareStrings().groupDetailDiscoverable,
    val joinMode: String = "进群方式",
    val joinRequests: String = "入群申请",
    val muteAll: String = "全员禁言",
    val inviteLink: String = "群邀请链接",
    // 群权限
    val onlyAdminAtAll: String = "仅管理员可@全体成员",
    val onlyAdminPin: String = "仅管理员可置顶消息",
    val shareCard: String = "允许分享群名片",
    val forbidGroupFriendRequests: String = "禁止群内加好友",
    // 进群方式 options
    val joinOpen: String = "允许任何人加入",
    val joinApproval: String = "需管理员审批",
    val joinInvite: String = "仅邀请加入",
    // Footer
    val message: String = "发消息",
    val leave: String = "退出群聊",
    val dissolve: String = "解散群聊",
    // Edit sheets
    val editName: String = "群聊名称",
    val editAnnouncement: String = "群公告",
    val nicknamePlaceholder: String = "输入群昵称",
    val save: String = "保存",
    val cancel: String = "取消",
    // Member management
    val memberManage: String = "成员管理",
    val setAdmin: String = "设为管理员",
    val unsetAdmin: String = "取消管理员",
    val mute: String = "禁言 1 天",
    val unmute: String = "取消禁言",
    val transferOwner: String = "转让群主",
    val removeMember: String = "移出群聊",
    val transferConfirmPrefix: String = "确定把群主转让给「",
    val transferConfirmSuffix: String = "」吗？转让后你将变为普通成员，此操作不可撤销。",
    val confirmTransfer: String = "确认转让",
    // Invite members
    val invite: String = "邀请",
    val inviteSearchPlaceholder: String = "选择要邀请的联系人",
    // Join requests
    val loading: String = "加载中…",
    val noRequests: String = "暂无待处理的入群申请",
    val reject: String = "拒绝",
    val approve: String = "通过",
    // Invite link
    val inviteLinkHint: String = "分享邀请码，好友可凭码加入本群。",
    val generating: String = "生成中…",
    val inviteCodeLabel: String = "邀请码",
    val copyCode: String = "复制",
    val cannotGenerate: String = "暂时无法获取邀请链接。",
    val close: String = "关闭",
)

/**
 * [FlareGroupDetail]'s labels from [strings] — the `groupDetail*` keys (plus the shared `back` / `cancel` /
 * `close` / `reject` / `sendMessage`), which is what [FlareGroupDetail] uses when the host passes none. The
 * data class's own defaults used to win, so a host that had translated the kit through [LocalFlareStrings]
 * still saw Chinese here.
 */
fun flareGroupDetailLabels(strings: FlareStrings): FlareGroupDetailLabels = FlareGroupDetailLabels(
    fallbackTitle = strings.groupDetailFallbackTitle,
    back = strings.back,
    unavailable = strings.groupDetailUnavailable,
    unavailableHint = strings.groupDetailUnavailableHint,
    notSet = strings.groupDetailNotSet,
    settingUnavailable = strings.groupDetailSettingUnavailable,
    infoSection = strings.groupDetailInfoSection,
    myInGroupSection = strings.groupDetailMyInGroupSection,
    manageSection = strings.groupDetailManageSection,
    permsSection = strings.groupDetailPermsSection,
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
    transferConfirmPrefix = strings.groupDetailTransferConfirmPrefix,
    transferConfirmSuffix = strings.groupDetailTransferConfirmSuffix,
    confirmTransfer = strings.groupDetailConfirmTransfer,
    invite = strings.groupDetailInvite,
    inviteSearchPlaceholder = strings.groupDetailInviteSearchPlaceholder,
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

/** 进群方式 label: the policy's choice label, or the not-set copy when the host does not know it. */
internal fun groupJoinPolicyLabel(policy: FlareGroupJoinPolicy?, labels: FlareGroupDetailLabels): String = when (policy) {
    FlareGroupJoinPolicy.Open -> labels.joinOpen
    FlareGroupJoinPolicy.Approval -> labels.joinApproval
    FlareGroupJoinPolicy.Invite -> labels.joinInvite
    null -> labels.notSet
}

/** Cells in the member preview grid, the add tile included: four rows of five (Vue `MEMBER_PREVIEW_CELLS`). */
internal const val GROUP_MEMBER_PREVIEW_CELLS = 20

/** The members the grid previews: the first 19 and the add tile when the viewer may invite, otherwise the first 20. */
internal fun groupPreviewMembers(members: List<Contact>, showAdd: Boolean): List<Contact> =
    members.take(if (showAdd) GROUP_MEMBER_PREVIEW_CELLS - 1 else GROUP_MEMBER_PREVIEW_CELLS)

/** The members whose name contains [query] (case-insensitive); every member for a blank query. */
internal fun groupMembersMatching(members: List<Contact>, query: String): List<Contact> {
    val q = query.trim().lowercase()
    return if (q.isEmpty()) members else members.filter { it.name.lowercase().contains(q) }
}

/** Chooses the visible members while preserving the old local path when the host has no remote search. */
internal fun visibleGroupMembers(localMembers: List<Contact>, query: String, remoteMembers: List<Contact>?, remoteEnabled: Boolean): List<Contact> =
    if (remoteEnabled) remoteMembers ?: groupMembersMatching(localMembers, query) else groupMembersMatching(localMembers, query)

/** What a group detail editor changes: the group's name, its announcement, or the viewer's nickname in it. */
enum class FlareGroupDetailEditKind { Name, Announcement, Nickname, Remark }

/**
 * The prompt that edits [kind] of [model] (Vue `saveEdit`): it opens on the current value; a name cannot be saved
 * empty, while an announcement or a nickname can be cleared. Confirming runs [save] with the trimmed value while
 * the prompt is busy; a thrown error keeps the prompt open with the draft and the error's message.
 */
internal fun groupDetailEditPrompt(
    kind: FlareGroupDetailEditKind,
    model: FlareGroupDetailModel,
    labels: FlareGroupDetailLabels,
    save: suspend (String) -> Unit,
): FlarePromptOptions {
    val title = when (kind) {
        FlareGroupDetailEditKind.Name -> labels.editName
        FlareGroupDetailEditKind.Announcement -> labels.editAnnouncement
        FlareGroupDetailEditKind.Nickname -> labels.myNickname
        FlareGroupDetailEditKind.Remark -> labels.myRemarkName
    }
    return FlarePromptOptions(
        title = title,
        value = when (kind) {
            FlareGroupDetailEditKind.Name -> model.name
            FlareGroupDetailEditKind.Announcement -> model.announcement.orEmpty()
            FlareGroupDetailEditKind.Nickname -> model.myNickname.orEmpty()
            FlareGroupDetailEditKind.Remark -> model.myRemarkName.orEmpty()
        },
        placeholder = when (kind) {
            FlareGroupDetailEditKind.Nickname -> labels.nicknamePlaceholder
            FlareGroupDetailEditKind.Remark -> labels.remarkPlaceholder
            else -> title
        },
        maxLength = when (kind) {
            FlareGroupDetailEditKind.Name -> 30
            FlareGroupDetailEditKind.Announcement -> 200
            FlareGroupDetailEditKind.Nickname, FlareGroupDetailEditKind.Remark -> 20
        },
        multiline = kind == FlareGroupDetailEditKind.Announcement,
        allowEmpty = kind != FlareGroupDetailEditKind.Name,
        confirmText = labels.save,
        cancelText = labels.cancel,
        submit = save,
    )
}

/**
 * Where a confirmed edit goes: the host's [submitEdit] when it passes one (awaited; a throw keeps the editor open),
 * otherwise the update callback of [kind], after which the editor closes.
 */
internal suspend fun groupDetailSaveEdit(
    kind: FlareGroupDetailEditKind,
    value: String,
    submitEdit: (suspend (FlareGroupDetailEditKind, String) -> Unit)?,
    onUpdateName: (String) -> Unit,
    onUpdateAnnouncement: (String) -> Unit,
    onUpdateMyNickname: (String) -> Unit,
) {
    if (submitEdit != null) return submitEdit(kind, value)
    when (kind) {
        FlareGroupDetailEditKind.Name -> onUpdateName(value)
        FlareGroupDetailEditKind.Announcement -> onUpdateAnnouncement(value)
        FlareGroupDetailEditKind.Nickname -> onUpdateMyNickname(value)
        // Only offered with `submitEdit` (the row needs the host's group settings), so there is nothing else to call.
        FlareGroupDetailEditKind.Remark -> Unit
    }
}

/** The admin state the member's role action asks for — the one its label offers: admin unless already one. */
internal fun groupMemberAdminTarget(model: FlareGroupDetailModel, userId: String): Boolean = userId !in model.adminIds

/** The mute state the member's mute action asks for — the one its label offers: muted unless already muted. */
internal fun groupMemberMuteTarget(model: FlareGroupDetailModel, userId: String): Boolean = userId !in model.mutedIds

/** A friend action needs both the host's answer and an owner for the intent. */
internal fun groupMemberCanRequestFriend(model: FlareGroupDetailModel?, userId: String, hasHandler: Boolean): Boolean =
    hasHandler && model?.memberActions?.get(userId)?.canRequestFriend == true

/**
 * Group detail / management — a full presentational screen: header, hero, member grid,
 * and Feishu-style settings (群信息 / 我在本群 / 群管理 / 群权限), plus the member action sheet,
 * join-request approval, invite picker and invite link. The grid previews the first 20 cells (19 members
 * and the add tile when the viewer may invite); the grid heading opens the authorized roster with a search
 * field, where choosing a member opens the same member actions. It owns its editing dialogs / sheets and
 * reuses the kit [GroupMemberGrid] and [SettingsRow]. Purely presentational — NO SDK / session: it renders
 * [model] and emits intents.
 *
 * Every management entry follows the host's answer: [FlareGroupDetailModel.capabilities] through
 * [groupManagementEntries], and each member's sheet through [FlareGroupDetailModel.memberActions]
 * ([groupDetailMemberActions]); an empty section is not drawn. The kit reads no role or owner rule of its own.
 *
 * The name, announcement and nickname rows open an editor on the current value. With [submitEdit] the editor waits
 * for the host's write: busy while it runs, open with the draft and the error when it throws, closed when it returns.
 * Without it the matching update callback fires and the editor closes, as before.
 *
 * Member intents carry the state the user asked for ([onPromoteMember] `admin`, [onMuteMember]
 * `muted`), read from [model] when the action is tapped. Removing a member and leaving /
 * dissolving are emitted as tapped: the host confirms them (e.g. with [DangerConfirm]) because it
 * owns the busy and error states of the write. [headerActions] fills the end of the header row.
 *
 * Two slots place host content on the page: [afterInfo] after the group information section and
 * [footer] after the group management buttons. Both scroll with the page and keep its horizontal
 * inset; nothing is drawn for a null slot. The message button is drawn only when [onOpenChat] is set.
 *
 * Mirrors the Vue kit's `FlareGroupDetail.vue`.
 */
@Composable
fun FlareGroupDetail(
    model: FlareGroupDetailModel?,
    modifier: Modifier = Modifier,
    loading: Boolean = false,
    joinRequests: List<FlareGroupJoinRequestView> = emptyList(),
    loadingJoinRequests: Boolean = false,
    /** Complete host-supplied invite URL; the kit renders/copies it without classification. */
    inviteCode: String? = null,
    loadingInviteLink: Boolean = false,
    invitableContacts: List<Contact> = emptyList(),
    labels: FlareGroupDetailLabels = flareGroupDetailLabels(flareStrings()),
    /** Shows the back control, which system back also runs; null for an embedded pane with no way back. */
    onBack: (() -> Unit)? = null,
    /** Host controls at the end of the header row (e.g. an overflow menu). */
    headerActions: (@Composable RowScope.() -> Unit)? = null,
    /** The header's title (the page's name, Vue `FlareScreen title`); null names it after the group. */
    title: String? = null,
    /** Host content under the header, over the page (e.g. a refresh-failed banner). */
    notice: (@Composable () -> Unit)? = null,
    /** Host content after the group information section (e.g. the announcement read bar). */
    afterInfo: (@Composable () -> Unit)? = null,
    /** Host content after the message and leave buttons (e.g. a report entry). */
    footer: (@Composable () -> Unit)? = null,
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

    Column(modifier.fillMaxSize().background(colors.bgSecondary)) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingXs, vertical = FlareSizes.spacingXs),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (onBack != null) {
                IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Rounded.ArrowBack, labels.back, tint = colors.textPrimary) }
            } else {
                Spacer(Modifier.width(FlareSizes.spacingMd))
            }
            Text(
                // The same page title as FlareScreen's (and the web's sub-page headers).
                title ?: model?.name ?: labels.fallbackTitle, color = colors.textPrimary,
                fontWeight = FontWeight.Bold, fontSize = FlareSizes.fontSize5xl.value.sp,
                maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
            )
            headerActions?.invoke(this)
        }
        notice?.invoke()

        if (model == null) {
            if (loading) {
                Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                    CircularProgressIndicator()
                }
            } else {
                EmptyState(title = labels.unavailable, description = labels.unavailableHint)
            }
            return@Column
        }

        val m = model
        val groupName = m.name.ifEmpty { labels.fallbackTitle }
        val offered = groupManagementEntries(m.capabilities).toSet()
        fun can(entry: FlareGroupManagementEntry) = entry in offered

        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState())) {
            // Hero, as on Vue: the avatar beside the name; the name (and the pencil after it) is the rename entry, so the
            // name is written once on the page — there is no 群聊名称 row below.
            val canRename = can(FlareGroupManagementEntry.EditName)
            Row(
                Modifier.fillMaxWidth().padding(FlareSizes.spacingMd),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
            ) {
                Avatar(userId = m.groupId, displayName = groupName, size = 52.dp)
                Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                    Text(
                        groupName, color = colors.textPrimary, fontWeight = FontWeight.SemiBold, fontSize = FlareSizes.fontSize3xl,
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false)
                            .then(if (canRename) Modifier.heightIn(min = FlareSizes.touchTarget).clip(RoundedCornerShape(FlareSizes.radiusMd))
                                .clickable { edit(FlareGroupDetailEditKind.Name) }.wrapContentHeight().padding(horizontal = FlareSizes.spacingSm) else Modifier),
                    )
                    if (canRename) IconButton(onClick = { edit(FlareGroupDetailEditKind.Name) }, modifier = Modifier.size(FlareSizes.touchTarget)) {
                        FlareIcon("edit", size = FlareSizes.iconSizeSm, tint = colors.textTertiary, contentDescription = labels.editName)
                    }
                }
            }
            val showAdd = can(FlareGroupManagementEntry.InviteMembers)
            GroupMemberGrid(
                members = groupPreviewMembers(m.members, showAdd),
                total = m.memberCount,
                ownerId = m.ownerId,
                adminIds = m.adminIds,
                showAdd = showAdd,
                onSelect = { id -> if (hasMemberActions(m, id)) memberSheet = id },
                onAddMember = { onLoadContacts(); inviteMembersOpen = true },
                title = labels.members,
                onViewAll = { membersOpen = true },
            )

            // Settings sections — each is one elevated grouped card (Feishu-style), the same
            // [FlareGroupedCard] the kit's SettingsList draws, so the two surfaces can't drift.

            // 群信息
            SectionTitle(labels.infoSection)
            FlareGroupedCard {
                val canEditAnnouncement = can(FlareGroupManagementEntry.EditAnnouncement)
                SettingsRow(
                    // A row the viewer can change opens its editor and carries a chevron; the rest read as values.
                    item = SettingsItem("announcement", labels.announcement, icon = "announcement", kind = if (canEditAnnouncement) FlareSettingKind.Navigation else FlareSettingKind.Value, detail = m.announcement?.ifEmpty { null } ?: labels.notSet),
                    onSelect = { if (canEditAnnouncement) edit(FlareGroupDetailEditKind.Announcement) },
                )
            }
            afterInfo?.let { slot ->
                Box(Modifier.fillMaxWidth().padding(start = FlareSizes.spacingLg, end = FlareSizes.spacingLg, top = FlareSizes.spacingSm)) {
                    slot()
                }
            }

            // 我在本群
            SectionTitle(labels.myInGroupSection)
            FlareGroupedCard {
                m.myRemarkName?.let { remark ->
                    SettingsRow(
                        item = SettingsItem("myRemarkName", labels.myRemarkName, icon = "edit", kind = FlareSettingKind.Navigation, detail = remark.ifEmpty { labels.notSet }),
                        onSelect = { edit(FlareGroupDetailEditKind.Remark) },
                    )
                    FlareGroupedCardDivider()
                }
                SettingsRow(
                    item = SettingsItem("myNickname", labels.myNickname, icon = "edit", kind = FlareSettingKind.Navigation, detail = m.myNickname?.ifEmpty { null } ?: labels.notSet),
                    onSelect = { edit(FlareGroupDetailEditKind.Nickname) },
                )
                FlareGroupedCardDivider()
                // A setting that could not be read claims neither state: it reads as unavailable.
                SettingsRow(
                    item = m.myMuted?.let { SettingsItem("myMuted", labels.muteNotif, icon = "mute", kind = FlareSettingKind.Toggle, value = it) }
                        ?: SettingsItem("myMuted", labels.muteNotif, icon = "mute", kind = FlareSettingKind.Value, detail = labels.settingUnavailable),
                    onToggle = { _, v -> onToggleMyMuted(v) },
                )
                FlareGroupedCardDivider()
                SettingsRow(
                    item = m.myPinned?.let { SettingsItem("myPinned", labels.pinGroup, icon = "pin", kind = FlareSettingKind.Toggle, value = it) }
                        ?: SettingsItem("myPinned", labels.pinGroup, icon = "pin", kind = FlareSettingKind.Value, detail = labels.settingUnavailable),
                    onToggle = { _, v -> onToggleMyPinned(v) },
                )
            }

            // 群管理 and 群权限: each row only for the capability that names it; an empty section is not drawn.
            val manageRows = buildList<@Composable () -> Unit> {
                if (can(FlareGroupManagementEntry.Discoverable)) add {
                    SettingsRow(
                        item = SettingsItem("discoverable", labels.discoverable, icon = "search", kind = FlareSettingKind.Toggle, value = m.discoverable),
                        onToggle = { _, v -> onToggleDiscoverable(v) },
                    )
                }
                if (can(FlareGroupManagementEntry.JoinPolicy)) add {
                    SettingsRow(
                        item = SettingsItem("joinPolicy", labels.joinMode, icon = "lock", kind = if (onSetJoinPolicy != null) FlareSettingKind.Navigation else FlareSettingKind.Value, detail = groupJoinPolicyLabel(m.joinPolicy, labels)),
                        onSelect = if (onSetJoinPolicy != null) ({ joinModeOpen = true }) else null,
                    )
                }
                if (can(FlareGroupManagementEntry.JoinRequests)) add {
                    SettingsRow(
                        item = SettingsItem("joinRequests", labels.joinRequests, icon = "join-request", kind = FlareSettingKind.Navigation, detail = joinRequests.size.takeIf { it > 0 }?.toString()),
                        onSelect = { onLoadJoinRequests(); joinRequestsOpen = true },
                    )
                }
                if (can(FlareGroupManagementEntry.MuteAll)) add {
                    SettingsRow(
                        item = SettingsItem("muteAll", labels.muteAll, icon = "silence", kind = FlareSettingKind.Toggle, value = m.muteAll),
                        onToggle = { _, v -> onToggleMuteAll(v) },
                    )
                }
                if (can(FlareGroupManagementEntry.InviteLink)) add {
                    SettingsRow(
                        item = SettingsItem("inviteLink", labels.inviteLink, icon = "link", kind = FlareSettingKind.Navigation),
                        onSelect = { onEnsureInviteLink(); inviteLinkOpen = true },
                    )
                }
            }
            if (manageRows.isNotEmpty()) {
                SectionTitle(labels.manageSection)
                FlareGroupedCard {
                    manageRows.forEachIndexed { index, row ->
                        if (index > 0) FlareGroupedCardDivider()
                        row()
                    }
                }
            }

            val permRows = buildList<@Composable () -> Unit> {
                val forbidGroupFriendRequests = m.forbidGroupFriendRequests
                if (m.capabilities.canManageInfo && forbidGroupFriendRequests != null) add {
                    SettingsRow(
                        item = SettingsItem("forbidGroupFriendRequests", labels.forbidGroupFriendRequests,
                            icon = "lock", kind = FlareSettingKind.Toggle, value = forbidGroupFriendRequests),
                        onToggle = { _, v -> onSetFlag("forbidGroupFriendRequests", v) },
                    )
                }
                if (can(FlareGroupManagementEntry.OnlyAdminCanAtAll)) add {
                    SettingsRow(
                        item = SettingsItem("onlyAdminAtAll", labels.onlyAdminAtAll, icon = "mention", kind = FlareSettingKind.Toggle, value = m.onlyAdminCanAtAll),
                        onToggle = { _, v -> onSetFlag("onlyAdminCanAtAll", v) },
                    )
                }
                if (can(FlareGroupManagementEntry.OnlyAdminCanPin)) add {
                    SettingsRow(
                        item = SettingsItem("onlyAdminPin", labels.onlyAdminPin, icon = "pin", kind = FlareSettingKind.Toggle, value = m.onlyAdminCanPin),
                        onToggle = { _, v -> onSetFlag("onlyAdminCanPin", v) },
                    )
                }
                if (can(FlareGroupManagementEntry.ShareCardPermission)) add {
                    SettingsRow(
                        item = SettingsItem("shareCard", labels.shareCard, icon = "share", kind = FlareSettingKind.Toggle, value = m.shareCardPermission),
                        onToggle = { _, v -> onSetFlag("shareCardPermission", v) },
                    )
                }
            }
            if (permRows.isNotEmpty()) {
                SectionTitle(labels.permsSection)
                FlareGroupedCard {
                    permRows.forEachIndexed { index, row ->
                        if (index > 0) FlareGroupedCardDivider()
                        row()
                    }
                }
            }

            // The page's closing actions: one untitled group of action rows (Vue / Flutter / SwiftUI
            // `footSections`), the host's extra actions first, leaving (or dissolving) last, in red.
            Spacer(Modifier.height(FlareSizes.spacingLg))
            FlareGroupedCard {
                extraActions.forEachIndexed { index, action ->
                    if (index > 0) FlareGroupedCardDivider()
                    SettingsRow(
                        item = SettingsItem("extra:${action.id}", action.label, kind = FlareSettingKind.Action, danger = action.danger),
                        onSelect = { onExtraAction?.invoke(action.id) },
                    )
                }
                if (extraActions.isNotEmpty()) FlareGroupedCardDivider()
                // Leaving is the host's to confirm: the tap is the intent.
                SettingsRow(
                    item = SettingsItem("leave", if (can(FlareGroupManagementEntry.Dissolve)) labels.dissolve else labels.leave,
                        kind = FlareSettingKind.Action, danger = true),
                    onSelect = { onLeave() },
                )
            }
            footer?.let { slot ->
                Column(Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingLg)) { slot() }
            }
        }
        onOpenChat?.let { openChat ->
            Box(Modifier.fillMaxWidth().background(colors.bgPrimary)
                .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm)) {
                Button(
                    label = labels.message, size = FlareControlSize.Lg, block = true, maintainTouchTarget = true,
                    onClick = { openChat(m.members.map { it.id }, m.name) },
                )
            }
        }
    }

    // ── Edit name / announcement / nickname ─────────────────────────────────────
    FlareDialogPresenter(editor)

    // ── All members ─────────────────────────────────────────────────────────────
    if (membersOpen && model != null) {
        val m = model
        val strings = flareStrings()
        var query by remember { mutableStateOf("") }
        var remoteMembers by remember(m.groupId, m.members, query) { mutableStateOf<List<Contact>?>(null) }
        var searchingMembers by remember(m.groupId, m.members, query) { mutableStateOf(false) }
        var memberSearchError by remember(m.groupId, m.members, query) { mutableStateOf<String?>(null) }
        LaunchedEffect(m.groupId, m.members, query, onSearchMembers) {
            val search = onSearchMembers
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
        BottomSheet(onClose = { membersOpen = false }, title = strings.groupDetailMembersTitle(m.memberCount)) {
            Box(Modifier.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm)) {
                SearchBar(value = query, onValueChange = { query = it }, placeholder = strings.groupDetailSearchMembers, loading = searchingMembers)
            }
            if (memberSearchError != null) {
                Text(
                    memberSearchError ?: strings.groupDetailNoMatchingMembers, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd.value.sp,
                    modifier = Modifier.fillMaxWidth().padding(FlareSizes.spacing2xl),
                )
            } else if (matching.isEmpty()) {
                Text(
                    strings.groupDetailNoMatchingMembers, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd.value.sp,
                    modifier = Modifier.fillMaxWidth().padding(FlareSizes.spacing2xl),
                )
            } else {
                Box(Modifier.weight(1f, fill = false)) {
                    ContactList(
                        items = matching,
                        indexed = false,
                        // The same member actions as the grid: a member opens the sheet only with something to do to them.
                        onSelect = if (m.memberActions.isEmpty()) null else ({ member ->
                            if (hasMemberActions(m, member.id)) { membersOpen = false; memberSheet = member.id }
                        }),
                    )
                }
            }
        }
    }

    // ── Per-member management ───────────────────────────────────────────────────
    val selected = memberSheet
    if (selected != null && model != null) {
        val m = model
        val member = m.members.firstOrNull { it.id == selected }
        BottomSheet(onClose = { memberSheet = null }, title = member?.name ?: labels.memberManage) {
            Column(
                Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                    .padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            ) {
                if (groupMemberCanRequestFriend(m, selected, onRequestFriend != null)) {
                    SecondaryBlockButton(text = flareStrings().groupDetailRequestFriend) {
                        if (groupMemberCanRequestFriend(model, selected, onRequestFriend != null)) {
                            memberSheet = null
                            onRequestFriend?.invoke(selected)
                        }
                    }
                }
                for (entry in sheetEntries(m, selected)) {
                    when (entry.action) {
                        FlareMemberRoleAction.Promote, FlareMemberRoleAction.Demote -> onPromoteMember?.let { promote ->
                            SecondaryBlockButton(text = if (entry.action == FlareMemberRoleAction.Demote) labels.unsetAdmin else labels.setAdmin) {
                                memberSheet = null
                                promote(selected, groupMemberAdminTarget(m, selected))
                            }
                        }
                        FlareMemberRoleAction.Mute, FlareMemberRoleAction.Unmute -> onMuteMember?.let { mute ->
                            SecondaryBlockButton(text = if (entry.action == FlareMemberRoleAction.Unmute) labels.unmute else labels.mute) {
                                memberSheet = null
                                mute(selected, groupMemberMuteTarget(m, selected))
                            }
                        }
                        FlareMemberRoleAction.TransferOwner ->
                            SecondaryBlockButton(text = labels.transferOwner) { transferTarget = selected; memberSheet = null }
                        FlareMemberRoleAction.Remove ->
                            DangerBlockButton(text = labels.removeMember) { memberSheet = null; onRemoveMember(selected) }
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
            description = labels.transferConfirmPrefix + name + labels.transferConfirmSuffix,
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

    // ── Join requests ───────────────────────────────────────────────────────────
    if (joinRequestsOpen) {
        BottomSheet(onClose = { joinRequestsOpen = false }, title = labels.joinRequests) {
            // A long request list scrolls inside the sheet's cap instead of running off its bottom.
            Column(
                Modifier.fillMaxWidth().weight(1f, fill = false).verticalScroll(rememberScrollState())
                    .padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
                verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
            ) {
                if (loadingJoinRequests && joinRequests.isEmpty()) {
                    Row(Modifier.fillMaxWidth().padding(FlareSizes.spacingLg), horizontalArrangement = Arrangement.Center) { CircularProgressIndicator() }
                } else if (joinRequests.isEmpty()) {
                    Text(labels.noRequests, color = colors.textTertiary, fontSize = FlareSizes.fontSizeLg)
                } else {
                    joinRequests.forEach { req ->
                        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Avatar(userId = req.applicantId, displayName = req.applicantName, size = 40.dp)
                            Spacer(Modifier.width(FlareSizes.spacingMd))
                            Column(Modifier.weight(1f)) {
                                Text(req.applicantName, color = colors.textPrimary, fontWeight = FontWeight.Medium, fontSize = FlareSizes.fontSizeXl)
                                req.message?.takeIf { it.isNotEmpty() }?.let { Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd) }
                            }
                            Button(label = labels.approve, onClick = { onRespondRequest(req.requestId, true) })
                            Spacer(Modifier.width(FlareSizes.spacingSm))
                            SecondaryBlockButton(text = labels.reject, block = false) { onRespondRequest(req.requestId, false) }
                        }
                    }
                }
            }
        }
    }

    // ── Invite link ─────────────────────────────────────────────────────────────
    if (inviteLinkOpen) {
        val clipboard = LocalClipboardManager.current
        FormDialog(
            title = labels.inviteLink,
            confirmLabel = labels.copyCode,
            cancelLabel = labels.close,
            onClose = { inviteLinkOpen = false },
            onConfirm = { inviteCode?.let { clipboard.setText(AnnotatedString(it)) }; inviteLinkOpen = false },
            confirmEnabled = !inviteCode.isNullOrEmpty(),
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                Text(labels.inviteLinkHint, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd)
                if (loadingInviteLink && inviteCode.isNullOrEmpty()) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) { CircularProgressIndicator() }
                } else if (inviteCode.isNullOrEmpty()) {
                    Text(labels.cannotGenerate, color = colors.textTertiary)
                } else {
                    FlareQrMatrix(payload = inviteCode, label = labels.inviteLink)
                    Text(labels.inviteCodeLabel, color = colors.textTertiary, fontSize = FlareSizes.fontSizeMd)
                    Text(inviteCode, color = colors.textPrimary, fontWeight = FontWeight.SemiBold, fontSize = FlareSizes.fontSize3xl)
                }
            }
        }
    }

    // ── Invite members ──────────────────────────────────────────────────────────
    if (inviteMembersOpen) {
        val memberIds = model?.members?.map { it.id }?.toSet() ?: emptySet()
        val invitable = invitableContacts.filter { it.id !in memberIds }
        BottomSheet(onClose = { inviteMembersOpen = false }, title = labels.invite) {
            StartConversationDialog(
                searchPlaceholder = labels.inviteSearchPlaceholder,
                contacts = invitable.map { FlareContactOption(id = it.id, name = it.name, avatarUrl = it.avatarUrl, subtitle = it.signature) },
                allowGroup = true,
                onConfirm = { ids ->
                    inviteMembersOpen = false
                    if (ids.isNotEmpty()) onInviteMembers(ids)
                },
            )
        }
    }
}

@Composable
private fun SectionTitle(title: String) {
    val colors = flareColors()
    Spacer(Modifier.height(FlareSizes.spacingMd))
    Text(
        title, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm.value.sp, fontWeight = FontWeight.Medium,
        modifier = Modifier.padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacingSm),
    )
}

@Composable
private fun SecondaryBlockButton(text: String, block: Boolean = true, onClick: () -> Unit) {
    val colors = flareColors()
    OutlinedButton(
        onClick = onClick,
        shape = RoundedCornerShape(FlareSizes.radiusLg),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = colors.textPrimary),
        modifier = if (block) Modifier.fillMaxWidth() else Modifier,
    ) { Text(text) }
}

@Composable
private fun DangerBlockButton(text: String, onClick: () -> Unit) {
    val colors = flareColors()
    Button(
        onClick = onClick,
        shape = RoundedCornerShape(FlareSizes.radiusLg),
        colors = ButtonDefaults.buttonColors(containerColor = colors.error),
        modifier = Modifier.fillMaxWidth().height(FlareSizes.controlHeightLg),
    ) { Text(text, color = Color.White, fontSize = FlareSizes.fontSizeXl.value.sp) }
}
