package com.flare.im.ui

import androidx.compose.ui.unit.dp
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.yield
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Group member intents carry the state the user asked for, read from the model the labels come from. */
class GroupDetailIntentTest {
    private val model = FlareGroupDetailModel(
        groupId = "g1",
        name = "设计评审组",
        members = listOf(Contact("me", "Me"), Contact("ann", "Ann"), Contact("bob", "Bob")),
        ownerId = "me",
        adminIds = listOf("ann"),
        mutedIds = listOf("bob"),
        capabilities = FlareGroupCapabilities(canManageInfo = true, canInvite = true),
    )

    @Test fun groupDefaultsAndTransferTemplatesUseTheKitStrings() {
        val zh = FlareGroupDetailLabels()
        assertEquals(flareGroupDetailLabels(FlareStrings()), zh)
        assertEquals("确定把群主转让给「林夏」？转让后你将成为普通成员，此操作不可撤销。", zh.transferDescription("林夏"))
        val en = flareGroupDetailLabels(flareStringsEnglish())
        assertEquals(
            "Transfer group ownership to \"Ann\"? You'll become a regular member. This can't be undone.",
            en.transferDescription("Ann"),
        )
        val custom = flareGroupDetailLabels(FlareStrings { groupDetailTransferConfirm = "{name} takes ownership" })
        assertEquals("A%{name} takes ownership", custom.transferDescription("A%{name}"))
    }

    @Test fun personalRowsPutEditsAboveSwitchesAndNeverImplyUnreadSettingsAreOff() {
        val labels = FlareGroupDetailLabels()
        val rows = groupPersonalRows(model.copy(myRemarkName = "", myNickname = "主持人"), labels, canRename = true, app = FlareAppStrings.zhCN)
        assertEquals(listOf("myRemarkName", "myNickname", "name", "notifyMode", "myPinned"), rows.map { it.key })
        assertEquals(listOf("edit", "edit", "edit", "mute", "pin"), rows.map { it.icon })
        assertEquals(listOf("群备注", "我的群昵称", "修改群名称", "通知方式", "置顶该群"), rows.map { it.label })
        assertEquals(labels.notSet, rows.first().detail)
        assertEquals("主持人", rows[1].detail)
        val missing = groupPersonalRows(model.copy(notifyMode = null, myPinned = null), labels, canRename = false, app = FlareAppStrings.zhCN)
        assertEquals(listOf("myNickname", "notifyMode", "myPinned"), missing.map { it.key })
        assertTrue(missing.takeLast(2).all { it.kind == FlareSettingKind.Value && it.detail == labels.settingUnavailable })
    }

    @Test fun announcementActionsAndCountsFollowTheSelectedLanguage() {
        val labels = announcementReadLabels(FlareStrings())
        assertEquals("标为已读", labels.confirmRead)
        assertEquals("0/2 人已读", labels.readCount(0, 2))
        val english = flareStringsEnglish()
        assertEquals("Mark as read", announcementReadLabels(english).confirmRead)
        assertEquals(english.announcementReadBarReadCount(76, 200), announcementReadLabels(english).readCount(76, 200))
    }

    @Test fun theRoleActionAsksForTheOppositeOfTheCurrentRole() {
        assertFalse(groupMemberAdminTarget(model, "ann"))
        assertTrue(groupMemberAdminTarget(model, "bob"))
    }

    @Test fun announcementNavigationIsIndependentOfTheEditPermission() {
        val labels = FlareGroupDetailLabels()
        val member = model.copy(capabilities = FlareGroupCapabilities.none)
        val full = "周五评审".repeat(10)
        for (viewer in listOf(member, model)) {
            val empty = groupAnnouncementRow(viewer, labels)
            assertTrue(settingsRowHasChevron(empty.kind))
            assertEquals(labels.notSet, empty.detail)
            val item = groupAnnouncementRow(viewer.copy(announcement = full), labels)
            assertTrue(settingsRowHasChevron(item.kind))
            assertEquals("announcement", item.icon)
            assertTrue(settingsRowStacked(item))
            assertEquals(full, item.detail)
        }
        assertFalse(FlareGroupManagementEntry.EditAnnouncement in groupManagementEntries(member.capabilities))
        assertTrue(FlareGroupManagementEntry.EditAnnouncement in groupManagementEntries(model.capabilities))
    }

    @Test fun leavingAndDissolvingAreCenteredDestructiveActions() {
        val labels = flareGroupDetailLabels(flareStringsEnglish())
        for (dissolve in listOf(true, false)) {
            val item = groupExitRow(labels, dissolve)
            assertEquals(if (dissolve) labels.dissolve else labels.leave, item.label)
            assertEquals(FlareSettingKind.Action, item.kind)
            assertTrue(item.danger && item.centered)
            assertNull(item.icon)
            assertFalse(settingsRowHasChevron(item.kind))
        }
        assertEquals(8.dp, FlareSizes.spacingSm)
    }

    @Test fun theMuteActionAsksForTheOppositeOfTheCurrentMute() {
        assertTrue(groupMemberMuteTarget(model, "ann"))
        assertFalse(groupMemberMuteTarget(model, "bob"))
    }

    @Test fun theJoinPolicyRowNamesEachPolicyAndSaysNotSetWhenUnknown() {
        val labels = FlareGroupDetailLabels()
        assertEquals(labels.joinOpen, groupJoinPolicyLabel(FlareGroupJoinPolicy.Open, labels))
        assertEquals(labels.joinApproval, groupJoinPolicyLabel(FlareGroupJoinPolicy.Approval, labels))
        assertEquals(labels.joinInvite, groupJoinPolicyLabel(FlareGroupJoinPolicy.Invite, labels))
        assertEquals(labels.notSet, groupJoinPolicyLabel(null, labels))
        // The model does not guess: a host that maps nothing leaves the policy unknown.
        assertNull(model.joinPolicy)
    }

    @Test fun discoverabilityDefaultsPrivateAndUsesTheSharedString() {
        assertFalse(model.discoverable)
        assertEquals(FlareStrings().groupDetailDiscoverable, flareGroupDetailLabels(FlareStrings()).discoverable)
    }

    @Test fun friendOnlyMemberNeedsTheHostPermissionAndHandler() {
        val m = model.copy(memberActions = mapOf("ann" to FlareMemberActions(canRequestFriend = true), "bob" to FlareMemberActions()))
        assertTrue(groupDetailMemberActions(m, "ann").isEmpty(), "friend-only does not need management rights")
        assertTrue(groupMemberCanRequestFriend(m, "ann", hasHandler = true))
        assertFalse(groupMemberCanRequestFriend(m, "ann", hasHandler = false))
        assertFalse(groupMemberCanRequestFriend(m, "bob", hasHandler = true))
        assertFalse(groupMemberCanRequestFriend(m, "missing", hasHandler = true))
        assertFalse(groupMemberCanRequestFriend(null, "ann", hasHandler = true))
        assertEquals("加好友", FlareStrings().groupDetailRequestFriend)
        assertEquals("Add friend", flareStringsEnglish().groupDetailRequestFriend)
    }

    @Test fun theGridPreviewsTwentyCellsWithTheAddTileWhenInviting() {
        val members = (1..500).map { Contact("u$it", "成员$it") }
        assertEquals(19, groupPreviewMembers(members, showAdd = true).size)
        assertEquals(20, groupPreviewMembers(members, showAdd = false).size)
        assertEquals(listOf("u1", "u2"), groupPreviewMembers(members.take(2), showAdd = true).map { it.id })
    }

    @Test fun theGridDrawsTheKeysThatFitOneLine() {
        // A 375 phone line (339 inside the insets) holds six 55-wide keys: five members and the add key.
        assertEquals(5, groupMemberKeysShown(339.dp, members = 19, showAdd = true))
        assertEquals(6, groupMemberKeysShown(339.dp, members = 19, showAdd = false))
        assertEquals(3, groupMemberKeysShown(339.dp, members = 3, showAdd = true))
        assertEquals(0, groupMemberKeysShown(0.dp, members = 3, showAdd = true))
    }

    @Test fun theModelSaysNothingUntilTheHostAnswers() {
        val bare = FlareGroupDetailModel(groupId = "g", name = "g")
        assertEquals(FlareGroupCapabilities.none, bare.capabilities)
        assertEquals(emptyList(), groupManagementEntries(bare.capabilities))
        assertEquals(emptyList(), groupDetailMemberActions(bare, "anyone"))
        // The add tile and dissolving follow their own capabilities only.
        assertEquals(
            listOf(FlareGroupManagementEntry.InviteLink, FlareGroupManagementEntry.InviteMembers),
            groupManagementEntries(FlareGroupCapabilities(canInvite = true)),
        )
        assertEquals(listOf(FlareGroupManagementEntry.Dissolve), groupManagementEntries(FlareGroupCapabilities(canDissolve = true)))
    }

    @Test fun theMembersSheetSearchMatchesNamesIgnoringCase() {
        assertEquals(listOf("ann"), groupMembersMatching(model.members, " an ").map { it.id })
        assertEquals(model.members, groupMembersMatching(model.members, ""))
        assertEquals(emptyList(), groupMembersMatching(model.members, "陈"))
    }

    @Test fun rosterAndSearchTrackSeparateOpaqueCursorsAndRetryWithoutLosingRows() = runBlocking {
        val roster = GroupMemberWindow(model.members, "opaque")
        val search = GroupMemberWindow(emptyList(), "")
        roster.load { error("offline") }
        assertTrue(roster.failed)
        assertEquals(model.members, roster.rows)
        search.load {
            assertEquals("", it)
            FlareGroupMemberPage(listOf(Contact("bob", "Robert")), "search-next")
        }
        roster.load {
            assertEquals("opaque", it)
            FlareGroupMemberPage(listOf(Contact("bob", "Robert"), Contact("new", "Guest")), it)
        }
        assertFalse(roster.failed)
        assertEquals("", roster.next)
        assertEquals(4, roster.rows.size)
        assertEquals("Robert", roster.rows.single { it.id == "bob" }.name)
        assertEquals("search-next", search.next)
        assertEquals(1, search.rows.size)
    }

    @Test fun notificationsDistinguishMentionsAndUnavailable() {
        for (app in listOf(FlareAppStrings.zhCN, FlareAppStrings.enUS)) {
            val modes = FlareGroupNotifyMode.entries.map {
                val view = model.copy(notifyMode = it, savingPreference = true)
                val row = groupPersonalRows(view, FlareGroupDetailLabels(), false, app).single { row -> row.key == "notifyMode" }
                assertTrue(row.disabled)
                row.detail
            }
            assertEquals(listOf(app.groupDetailNotifyAll, app.groupDetailNotifyMentions, app.groupDetailNotifyMuted), modes)
        }
    }

    @Test fun eachEditorOpensOnTheCurrentValueWithItsLimits() {
        val labels = FlareGroupDetailLabels()
        val m = model.copy(announcement = "周五评审", myNickname = "主持人")
        fun options(kind: FlareGroupDetailEditKind) = groupDetailEditPrompt(kind, m, labels) {}
        with(options(FlareGroupDetailEditKind.Name)) {
            assertEquals(listOf<Any?>(labels.editName, "设计评审组", 30, false, false, labels.save, labels.cancel), listOf(title, value, maxLength, multiline, allowEmpty, confirmText, cancelText))
        }
        with(options(FlareGroupDetailEditKind.Announcement)) {
            assertEquals(listOf<Any?>(labels.editAnnouncement, "周五评审", 200, true, true), listOf(title, value, maxLength, multiline, allowEmpty))
        }
        with(options(FlareGroupDetailEditKind.Nickname)) {
            assertEquals(listOf<Any?>(labels.myNickname, "主持人", labels.nicknamePlaceholder, 20, false, true), listOf(title, value, placeholder, maxLength, multiline, allowEmpty))
        }
        assertEquals("", groupDetailEditPrompt(FlareGroupDetailEditKind.Nickname, model, labels) {}.value)
    }

    @Test fun aConfirmedEditGoesToSubmitEditWhenThereIsOneOtherwiseToItsCallback() = runBlocking {
        val calls = mutableListOf<String>()
        val onName: (String) -> Unit = { calls += "name:$it" }
        val onAnnouncement: (String) -> Unit = { calls += "announcement:$it" }
        val onNickname: (String) -> Unit = { calls += "nickname:$it" }
        groupDetailSaveEdit(FlareGroupDetailEditKind.Name, "新名字", { kind, value -> calls += "submit:$kind:$value" }, onName, onAnnouncement, onNickname)
        groupDetailSaveEdit(FlareGroupDetailEditKind.Name, "新名字", null, onName, onAnnouncement, onNickname)
        groupDetailSaveEdit(FlareGroupDetailEditKind.Announcement, "周五评审", null, onName, onAnnouncement, onNickname)
        groupDetailSaveEdit(FlareGroupDetailEditKind.Nickname, "", null, onName, onAnnouncement, onNickname)
        assertEquals(listOf("submit:Name:新名字", "name:新名字", "announcement:周五评审", "nickname:"), calls)
    }

    @Test fun aFailedSubmitKeepsTheEditorOpenWithItsErrorUntilARetrySucceeds() = runBlocking {
        val editor = FlareDialogState()
        val submitted = mutableListOf<String>()
        val submitEdit: suspend (FlareGroupDetailEditKind, String) -> Unit = { _, value ->
            submitted += value
            if (submitted.size == 1) error("群聊名称保存失败，请重试。")
        }
        val saved = async {
            editor.prompt(groupDetailEditPrompt(FlareGroupDetailEditKind.Name, model, FlareGroupDetailLabels()) { value ->
                groupDetailSaveEdit(FlareGroupDetailEditKind.Name, value, submitEdit, {}, {}, {})
            })
        }
        withTimeout(2_000) { while (editor.request == null) yield() }
        // An empty name is not saved.
        editor.accept("  ")
        assertEquals(false, editor.request?.busy)
        editor.accept(" 设计评审群 ")
        withTimeout(2_000) { while (editor.request?.error == null) yield() }
        assertEquals("群聊名称保存失败，请重试。", editor.request?.error)
        editor.accept("设计评审群")
        assertEquals("设计评审群", saved.await())
        assertEquals(listOf("设计评审群", "设计评审群"), submitted)
        assertNull(editor.request)
    }
}
