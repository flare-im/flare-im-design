package com.flare.im.ui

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
    /** Null means preferences could not be read. */
    val notifyMode: FlareGroupNotifyMode? = FlareGroupNotifyMode.All,
    val savingPreference: Boolean = false,
    val membersCursor: String = "",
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
    val avatarLocalPath: String? = null,
)

/** A pending group join request, resolved for display. */
data class FlareGroupJoinRequestView(
    val requestId: String,
    val applicantId: String,
    val applicantName: String,
    val avatarUrl: String? = null,
    val message: String? = null,
    /** An answer is pending. Neither action may be sent twice. */
    val answering: Boolean = false,
    val avatarLocalPath: String? = null,
)

internal fun FlareGroupDetailModel.announcementText(labels: FlareGroupDetailLabels) =
    announcement?.takeIf { it.isNotBlank() } ?: labels.notSet

/** Everyone can read the full announcement. Only the page's edit action requires management rights. */
internal fun groupAnnouncementRow(model: FlareGroupDetailModel, labels: FlareGroupDetailLabels) = SettingsItem(
    "announcement", labels.announcement, icon = "announcement",
    detail = model.announcementText(labels),
)

internal fun groupExitRow(labels: FlareGroupDetailLabels, dissolve: Boolean) = SettingsItem(
    "leave", if (dissolve) labels.dissolve else labels.leave,
    kind = FlareSettingKind.Action, danger = true, centered = true,
)

/** Personal information and the capability-gated rename entry precede notification settings. */
internal fun groupPersonalRows(
    model: FlareGroupDetailModel,
    labels: FlareGroupDetailLabels,
    canRename: Boolean,
    app: FlareAppStrings,
): List<SettingsItem> = buildList {
    model.myRemarkName?.let {
        add(SettingsItem("myRemarkName", labels.myRemarkName, icon = "edit", detail = it.ifEmpty { labels.notSet }))
    }
    add(SettingsItem("myNickname", labels.myNickname, icon = "edit", detail = model.myNickname.orEmpty().ifEmpty { labels.notSet }))
    if (canRename) add(SettingsItem("name", labels.editName, icon = "edit"))
    val mode = model.notifyMode
    add(SettingsItem("notifyMode", app.groupDetailNotifyMode, "mute",
        kind = if (mode == null) FlareSettingKind.Value else FlareSettingKind.Navigation,
        detail = mode?.label(app) ?: labels.settingUnavailable, disabled = model.savingPreference))
    add(SettingsItem("myPinned", labels.pinGroup, "pin",
        kind = if (model.myPinned == null) FlareSettingKind.Value else FlareSettingKind.Toggle,
        value = model.myPinned == true, disabled = model.savingPreference,
        detail = labels.settingUnavailable.takeIf { model.myPinned == null }))
}

enum class FlareGroupNotifyMode {
    All, Mentions, Muted;

    internal fun label(app: FlareAppStrings) = when (this) {
        All -> app.groupDetailNotifyAll
        Mentions -> app.groupDetailNotifyMentions
        Muted -> app.groupDetailNotifyMuted
    }
}

/** 进群方式 label: the policy's choice label, or the not-set copy when the host does not know it. */
internal fun groupJoinPolicyLabel(policy: FlareGroupJoinPolicy?, labels: FlareGroupDetailLabels): String = when (policy) {
    FlareGroupJoinPolicy.Open -> labels.joinOpen
    FlareGroupJoinPolicy.Approval -> labels.joinApproval
    FlareGroupJoinPolicy.Invite -> labels.joinInvite
    null -> labels.notSet
}

/** Cells in the member preview, the add tile included (Vue `MEMBER_PREVIEW_CELLS`); the grid draws the keys that fit. */
internal const val GROUP_MEMBER_PREVIEW_CELLS = 20

/** The members the grid previews: the first 19 and the add tile when the viewer may invite, otherwise the first 20. */
internal fun groupPreviewMembers(members: List<Contact>, showAdd: Boolean): List<Contact> =
    members.take(if (showAdd) GROUP_MEMBER_PREVIEW_CELLS - 1 else GROUP_MEMBER_PREVIEW_CELLS)

/** The members whose name contains [query] (case-insensitive); every member for a blank query. */
internal fun groupMembersMatching(members: List<Contact>, query: String): List<Contact> {
    val q = query.trim().lowercase()
    return if (q.isEmpty()) members else members.filter { it.name.lowercase().contains(q) }
}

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
            FlareGroupDetailEditKind.Name -> labels.name
            FlareGroupDetailEditKind.Announcement -> labels.announcement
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
