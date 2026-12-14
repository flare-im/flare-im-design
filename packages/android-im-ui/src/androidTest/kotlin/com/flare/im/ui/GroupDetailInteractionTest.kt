package com.flare.im.ui

import android.view.KeyEvent
import androidx.test.platform.app.InstrumentationRegistry
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.click
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertLeftPositionInRootIsEqualTo
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isDialog
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * Group management as a host wires it: target-state member intents, header actions, host-confirmed
 * leave and removal, kit-confirmed ownership transfer, the page slots, the message button rule and
 * an unknown join policy.
 */
class GroupDetailInteractionTest {
    @get:Rule val compose = createComposeRule()

    private val labels = FlareGroupDetailLabels()
    private val strings = FlareStrings()

    private val model = FlareGroupDetailModel(
        groupId = "g1",
        name = "设计评审组",
        memberCount = 3,
        members = listOf(Contact("me", "Me"), Contact("ann", "Ann"), Contact("bob", "Bob")),
        ownerId = "me",
        adminIds = listOf("ann"),
        mutedIds = listOf("bob"),
        // What the host's permission source answered for the owner, and for each member it shows.
        capabilities = FlareGroupCapabilities(
            canManageInfo = true, canManageJoinSettings = true, canManageJoinRequests = true, canInvite = true, canDissolve = true,
        ),
        memberActions = (listOf("ann", "bob") + (1..27).map { "m$it" }).associateWith {
            FlareMemberActions(canRemove = true, canMute = true, canChangeRole = true, canTransferOwner = true)
        },
    )

    private val inviteQrLabel = "${strings.qrCode}, ${model.name}"

    private fun closeSheet() {
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
        compose.waitForIdle()
    }

    @Test fun pickerUsesOneCheckboxTargetIncludingTheMarkAndTheFarEdge() {
        var picked by mutableStateOf(false)
        compose.setContent { MaterialTheme {
            ContactList(
                items = listOf(Contact("ann", "Ann")), indexed = false,
                selectable = true, selectedIds = if (picked) setOf("ann") else emptySet(),
                onToggleSelect = { picked = !picked },
            )
        } }
        // 18 inset + 20 checkbox + 12 gap + 35 avatar + 10 gap.
        compose.onNodeWithText("Ann", useUnmergedTree = true).assertLeftPositionInRootIsEqualTo(95.dp)
        val row = compose.onNodeWithContentDescription("Ann")
        row.assertIsOff().performTouchInput { click(Offset(28.dp.toPx(), center.y)) }
        row.assertIsOn().performTouchInput { click(Offset(width - 4.dp.toPx(), center.y)) }
        row.assertIsOff()
    }

    @Test fun theInviteSheetRendersTheHostUrlButCopiesOnlyTheCode() {
        val shortCode = "AAAAAAAAAAAAAAAAAAAAAA"
        val payload = "https://scan.flare.test/g/$shortCode"
        var code by mutableStateOf<String?>(null)
        var loading by mutableStateOf(true)
        var reads = 0
        lateinit var clipboard: androidx.compose.ui.platform.ClipboardManager
        compose.setContent { MaterialTheme {
            clipboard = androidx.compose.ui.platform.LocalClipboardManager.current
            FlareGroupDetail(model = model, invite = code?.let { FlareGroupInvite(it, payload) }, loadingInviteLink = loading, onEnsureInviteLink = { reads++ })
        } }
        compose.onNode(hasText(labels.inviteLink) and androidx.compose.ui.test.hasClickAction()).performScrollTo().performClick()
        compose.onNodeWithContentDescription(inviteQrLabel).assertDoesNotExist()
        compose.onNodeWithText(labels.copyCode).assertDoesNotExist()
        compose.runOnIdle { code = shortCode; loading = false }
        val frame = compose.onNodeWithContentDescription(inviteQrLabel).performScrollTo().assertIsDisplayed()
            .assert(androidx.compose.ui.test.SemanticsMatcher.expectValue(androidx.compose.ui.semantics.SemanticsProperties.Role, androidx.compose.ui.semantics.Role.Image))
        // Actual shared-frame pixels bind to the supplied URL, including its quiet zone.
        val pixels = frame.captureToImage().toPixelMap()
        val symbol = QrEncoder.encodeText(payload)!!
        val quiet = QrEncoder.QUIET_ZONE
        val count = symbol.size + 2 * quiet
        val inset = with(compose.density) { FlareSizes.radiusLg.toPx() } * (1 - kotlin.math.sqrt(0.5f))
        val module = kotlin.math.floor((minOf(pixels.width, pixels.height) - 2 * inset) / count)
        val left = kotlin.math.floor((pixels.width - module * count) / 2)
        val top = kotlin.math.floor((pixels.height - module * count) / 2)
        for (y in 0 until count) for (x in 0 until count) {
            val inside = x in quiet until quiet + symbol.size && y in quiet until quiet + symbol.size
            val dark = inside && symbol.isDark(x - quiet, y - quiet)
            assertEquals(if (dark) FlareColors.Light.textPrimary else FlareColors.Light.bgPrimary,
                pixels[(left + (x + 0.5f) * module).toInt(), (top + (y + 0.5f) * module).toInt()])
        }
        compose.onNodeWithText(shortCode).performScrollTo().assertIsDisplayed()
        compose.onNodeWithText(labels.copyCode).assertIsEnabled().performClick()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle { assertEquals(1, reads); assertEquals(shortCode, clipboard.getText()?.text) }
    }

    @Test fun anUnavailableInviteHasNoStaleQrAndCanBeClosed() {
        var code by mutableStateOf<String?>("AAAAAAAAAAAAAAAAAAAAAA")
        compose.setContent { MaterialTheme { FlareGroupDetail(model = model, invite = code?.let { FlareGroupInvite(it, "https://scan.flare.test/g/$it") }) } }
        compose.onNode(hasText(labels.inviteLink) and androidx.compose.ui.test.hasClickAction()).performScrollTo().performClick()
        compose.onNodeWithContentDescription(inviteQrLabel).performScrollTo().assertIsDisplayed()
        compose.runOnIdle { code = null }
        compose.onNodeWithContentDescription(inviteQrLabel).assertDoesNotExist()
        compose.onNodeWithText(labels.cannotGenerate).assertIsDisplayed()
        compose.onNodeWithText(labels.copyCode).assertDoesNotExist()
        closeSheet()
        compose.onNode(isDialog()).assertDoesNotExist()
    }

    @Test fun memberIntentsCarryTheStateTheirActionOffered() {
        val roles = mutableListOf<Pair<String, Boolean>>()
        val mutes = mutableListOf<Pair<String, Boolean>>()
        var leaves = 0
        compose.setContent { MaterialTheme {
            FlareGroupDetail(
                model = model,
                headerActions = { Text("更多操作") },
                onPromoteMember = { id, admin -> roles += id to admin },
                onMuteMember = { id, muted -> mutes += id to muted },
                onLeave = { leaves++ },
            )
        } }
        compose.onNodeWithText("更多操作").assertIsDisplayed()
        compose.onNodeWithText("Ann").performClick()
        compose.onNodeWithText(labels.unsetAdmin).performClick()
        compose.onNodeWithText("Bob").performClick()
        compose.onNodeWithText(labels.setAdmin).performClick()
        compose.onNodeWithText("Bob").performClick()
        compose.onNodeWithText(labels.unmute).performClick()
        // Leaving is the host's to confirm: the tap is the intent.
        compose.onNodeWithText(labels.dissolve).performScrollTo().performClick()
        compose.runOnIdle {
            assertEquals(listOf("ann" to false, "bob" to true), roles)
            assertEquals(listOf("bob" to false), mutes)
            assertEquals(1, leaves)
        }
    }

    @Test fun removingIsEmittedAsTappedWhileTransferAsksFirst() {
        val removed = mutableListOf<String>()
        val transferred = mutableListOf<String>()
        compose.setContent { MaterialTheme {
            FlareGroupDetail(
                model = model,
                onRemoveMember = { removed += it },
                onTransferOwner = { transferred += it },
            )
        } }
        // Removing is the host's to confirm (DangerConfirm): the tap is the intent.
        compose.onNodeWithText("Bob").performClick()
        compose.onNodeWithText(labels.removeMember).performClick()
        compose.onAllNodesWithText(labels.confirmTransfer).assertCountEquals(0)
        compose.runOnIdle { assertEquals(listOf("bob"), removed) }
        // Transferring ownership is confirmed here, from the member sheet it starts in.
        compose.onNodeWithText("Ann").performClick()
        compose.onNodeWithText(labels.transferOwner).performClick()
        compose.onNodeWithText(labels.transferConfirm.replace("{name}", "Ann")).assertIsDisplayed()
        compose.runOnIdle { assertEquals(emptyList<String>(), transferred) }
        compose.onNodeWithText(labels.confirmTransfer).performClick()
        compose.runOnIdle { assertEquals(listOf("ann"), transferred) }
    }

    @Test fun memberActionsWithoutHandlersAreNotOffered() {
        compose.setContent { MaterialTheme { FlareGroupDetail(model = model) } }
        compose.onAllNodesWithText(FlareAppStrings.zhCN.chatSearchHistory).assertCountEquals(0)
        compose.onNodeWithText("Ann").performClick()
        compose.onNodeWithText(labels.removeMember).assertIsDisplayed()
        compose.onAllNodesWithText(labels.unsetAdmin).assertCountEquals(0)
        compose.onAllNodesWithText(labels.mute).assertCountEquals(0)
    }

    @Test fun findFollowsTheAnnouncementAndTheReportActionPrecedesLeave() {
        val events = mutableListOf<String>()
        compose.setContent { MaterialTheme {
            FlareGroupDetail(
                model = model.copy(announcement = "周五评审", myNickname = "主持人"),
                afterInfo = { Text("公告 2/3 人已读", Modifier.testTag("afterInfo")) },
                onSearchHistory = { events += "find" },
                extraActions = listOf(FlareDetailExtraAction("report", "举报群聊", icon = "report")),
                onExtraAction = { events += it },
                onOpenChat = { _, _ -> },
            )
        } }
        val afterInfo = compose.onNodeWithTag("afterInfo").performScrollTo().assertIsDisplayed()
        afterInfo.assertLeftPositionInRootIsEqualTo(pageInset)
        val afterInfoBounds = afterInfo.getUnclippedBoundsInRoot()
        val announcement = compose.onNode(hasText(labels.announcement) and hasText("周五评审")).getUnclippedBoundsInRoot()
        val find = compose.onNodeWithText(FlareAppStrings.zhCN.chatSearchHistory)
        val findBounds = find.getUnclippedBoundsInRoot()
        assertTrue("find follows the announcement", findBounds.top >= announcement.bottom)
        assertTrue("read status follows group info", afterInfoBounds.top >= findBounds.bottom)
        find.performScrollTo().performClick()
        val report = compose.onNodeWithText("举报群聊").performScrollTo().performClick()
        val leave = compose.onNodeWithText(labels.dissolve).performScrollTo().getUnclippedBoundsInRoot()
        val message = compose.onNodeWithText(labels.message).getUnclippedBoundsInRoot()
        val gap = leave.top - report.getUnclippedBoundsInRoot().bottom
        assertEquals((FlareSizes.spacingSm + FlareSizes.spacingXs).value, gap.value, 0.5f)
        assertTrue("the message button sits under the page", message.top >= leave.bottom)
        compose.runOnIdle { assertEquals(listOf("find", "report"), events) }
    }

    @Test fun membersCanReadTheAnnouncementAndOnlyManagersCanEditIt() {
        var viewer by mutableStateOf(model.copy(announcement = "周五评审", capabilities = FlareGroupCapabilities.none))
        compose.setContent { MaterialTheme { FlareGroupDetail(model = viewer) } }
        compose.onNodeWithText(labels.announcement).performScrollTo().performClick()
        compose.onNode(hasText("周五评审") and hasAnyAncestor(isDialog())).assertIsDisplayed()
        compose.onNodeWithText(labels.editAnnouncement).assertDoesNotExist()
        closeSheet()
        compose.onNodeWithText(labels.leave).performScrollTo().assertIsDisplayed()
        compose.runOnIdle { viewer = viewer.copy(capabilities = model.capabilities) }
        compose.onNodeWithText(labels.announcement).performScrollTo().performClick()
        compose.onNodeWithText(labels.editAnnouncement).performClick()
        compose.onNode(hasSetTextAction() and hasText("周五评审")).assertIsDisplayed()
    }

    @Test fun theMessageButtonIsDrawnOnlyWhenTheHostOpensChats() {
        val opened = mutableListOf<Pair<List<String>, String>>()
        var handlesChats by mutableStateOf(false)
        compose.setContent { MaterialTheme {
            FlareGroupDetail(
                model = model,
                onOpenChat = if (handlesChats) { ids, name -> opened += ids to name } else null,
            )
        } }
        compose.onNodeWithText(labels.dissolve).performScrollTo().assertIsDisplayed()
        compose.onAllNodesWithText(labels.message).assertCountEquals(0)
        handlesChats = true
        // Pinned under the page, the button is on screen without scrolling.
        compose.onNodeWithText(labels.message).assertIsDisplayed().performClick()
        compose.runOnIdle { assertEquals(listOf(listOf("me", "ann", "bob") to "设计评审组"), opened) }
    }

    @Test fun anUnknownJoinPolicyReadsNotSetAndOpensWithNothingSelected() {
        val chosen = mutableListOf<FlareGroupJoinPolicy>()
        var current by mutableStateOf(model.copy(announcement = "周五评审", myNickname = "主持人", joinPolicy = null))
        compose.setContent { MaterialTheme {
            FlareGroupDetail(
                model = current,
                onSetJoinPolicy = { policy -> chosen += policy; current = current.copy(joinPolicy = policy) },
            )
        } }
        compose.onNode(hasText(labels.joinMode) and hasText(labels.notSet)).performScrollTo().performClick()
        listOf(labels.joinOpen, labels.joinApproval, labels.joinInvite).forEach { compose.onNode(hasText(it) and isSelectable()).assertIsNotSelected() }
        compose.onNodeWithText(labels.save).assertIsNotEnabled()
        compose.onNode(hasText(labels.joinApproval) and isSelectable()).performClick()
        compose.onNodeWithText(labels.save).assertIsEnabled().performClick()
        compose.runOnIdle { assertEquals(listOf(FlareGroupJoinPolicy.Approval), chosen) }
        // The host's confirmed value is what the row and the picker show next.
        compose.onNode(hasText(labels.joinMode) and hasText(labels.joinApproval)).performScrollTo().performClick()
        compose.onNode(hasText(labels.joinApproval) and isSelectable()).assertIsSelected()
        compose.onNode(hasText(labels.joinOpen) and isSelectable()).assertIsNotSelected()
    }

    @Test fun withoutAJoinPolicyHandlerTheRowOpensNoPicker() {
        compose.setContent { MaterialTheme { FlareGroupDetail(model = model.copy(joinPolicy = FlareGroupJoinPolicy.Invite)) } }
        // Since Round 5 a row nobody can change is a value, not a disabled button: no click action at all.
        compose.onNode(hasText(labels.joinMode) and hasText(labels.joinInvite)).performScrollTo().assertHasNoClickAction().performClick()
        compose.onAllNodesWithText(labels.save).assertCountEquals(0)
    }

    @Test fun theMembersRowOpensASearchableSheetWhoseMembersOpenTheSameActions() {
        val big = model.copy(memberCount = 30, members = model.members + (1..27).map { Contact("m$it", "成员$it") })
        val roles = mutableListOf<Pair<String, Boolean>>()
        compose.setContent { MaterialTheme { FlareGroupDetail(model = big, onPromoteMember = { id, admin -> roles += id to admin }) } }
        // The preview is one line. Member 27 is only in the sheet.
        compose.onAllNodesWithText("成员27").assertCountEquals(0)
        for (heading in listOf(labels.members, strings.memberCount(30), strings.groupDetailInfoSection,
                strings.groupDetailMyInGroupSection, strings.groupDetailManageSection, strings.groupDetailPermsSection)) {
            compose.onAllNodesWithText(heading).assertCountEquals(0)
        }
        compose.onNodeWithText(big.name).performScrollTo().performSemanticsAction(SemanticsActions.OnClick)
        compose.onNodeWithText(strings.groupDetailMembersTitle(30)).assertIsDisplayed()
        compose.onNode(androidx.compose.ui.test.hasSetTextAction()).performTextInput("成员27")
        // The member row, not the search field that now holds the same text.
        compose.onNode(hasText("成员27") and androidx.compose.ui.test.hasClickAction() and !androidx.compose.ui.test.hasSetTextAction()).performClick()
        compose.onNodeWithText(labels.setAdmin).performClick()
        compose.runOnIdle { assertEquals(listOf("m27" to true), roles) }
    }

    @Test fun aSearchWithoutMatchesSaysSo() {
        compose.setContent { MaterialTheme { FlareGroupDetail(model = model) } }
        compose.onNodeWithText(model.name).performScrollTo().performSemanticsAction(SemanticsActions.OnClick)
        compose.onNode(androidx.compose.ui.test.hasSetTextAction()).performTextInput("陈")
        compose.onNodeWithText(strings.groupDetailNoMatchingMembers).assertIsDisplayed()
    }

    @Test fun aLongJoinRequestListScrollsInsideItsSheet() {
        val requests = (1..30).map { FlareGroupJoinRequestView(requestId = "r$it", applicantId = "u$it", applicantName = "申请人$it") }
        val answered = mutableListOf<Pair<String, Boolean>>()
        compose.setContent { MaterialTheme {
            FlareGroupDetail(model = model, joinRequests = requests, onRespondRequest = { id, approve -> answered += id to approve })
        } }
        compose.onNode(hasText(labels.joinRequests) and androidx.compose.ui.test.hasClickAction()).performScrollTo().performClick()
        // The sheet is capped and its list scrolls: the last request is reachable, not cut off below the sheet.
        compose.onNode(isDialog()).assertExists()
        compose.onNode(hasScrollToIndexAction()).performScrollToIndex(requests.lastIndex)
        compose.onNodeWithText("申请人30").assertIsDisplayed()
        compose.onAllNodesWithText(labels.approve).onLast().performScrollTo().performClick()
        compose.runOnIdle { assertEquals(listOf("r30" to true), answered) }
    }

    @Test fun theTransferConfirmationIsTheKitDangerConfirmNamedByItsTitle() {
        compose.setContent { MaterialTheme { FlareGroupDetail(model = model) } }
        compose.onNodeWithText("Ann").performClick()
        compose.onNodeWithText(labels.transferOwner).performClick()
        compose.onNode(androidx.compose.ui.test.SemanticsMatcher.expectValue(androidx.compose.ui.semantics.SemanticsProperties.PaneTitle, labels.transferOwner)).assertExists()
        compose.onNodeWithText(labels.cancel).performClick()
        compose.waitForIdle()
        compose.onNode(isDialog()).assertDoesNotExist()
    }

    @Test fun aSubmitEditKeepsTheEditorOpenWithTheDraftAndTheErrorUntilItSucceeds() {
        val submitted = mutableListOf<Pair<FlareGroupDetailEditKind, String>>()
        var fail = true
        compose.setContent { MaterialTheme {
            FlareGroupDetail(model = model, submitEdit = { kind, value ->
                submitted += kind to value
                if (fail) error("群聊名称保存失败，请重试。")
            })
        } }
        // Rename is one row after the personal nickname. The header only opens the roster.
        compose.onNodeWithContentDescription(labels.editName).assertDoesNotExist()
        compose.onNodeWithText(labels.editName).performScrollTo().performClick()
        compose.onNode(hasSetTextAction()).performTextReplacement("设计评审群")
        compose.onNodeWithText(labels.save).performClick()
        compose.onNodeWithText("群聊名称保存失败，请重试。").assertIsDisplayed()
        compose.onNode(hasSetTextAction() and hasText("设计评审群")).assertExists()
        fail = false
        compose.onNodeWithText(strings.retry).performClick()
        compose.waitForIdle()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle { assertEquals(List(2) { FlareGroupDetailEditKind.Name to "设计评审群" }, submitted) }
    }

    @Test fun withoutSubmitEditTheUpdateCallbackFiresAndTheEditorCloses() {
        val nicknames = mutableListOf<String>()
        compose.setContent { MaterialTheme { FlareGroupDetail(model = model, onUpdateMyNickname = { nicknames += it }) } }
        compose.onNode(hasText(labels.myNickname) and hasText(labels.notSet)).performScrollTo().performClick()
        compose.onNode(hasSetTextAction()).performTextInput(" 主持人 ")
        compose.onNodeWithText(labels.save).performClick()
        compose.waitForIdle()
        compose.onNode(isDialog()).assertDoesNotExist()
        compose.runOnIdle { assertEquals(listOf("主持人"), nicknames) }
    }

    @Test fun aMemberOpensOnlyTheActionsTheHostAllowsAndNoSheetWithoutThem() {
        // An admin who may only mute: mute for Bob, nothing for the peer admin Ann.
        val admin = model.copy(
            capabilities = FlareGroupCapabilities.none,
            memberActions = mapOf("bob" to FlareMemberActions(canMute = true), "ann" to FlareMemberActions()),
        )
        val mutes = mutableListOf<Pair<String, Boolean>>()
        compose.setContent { MaterialTheme { FlareGroupDetail(model = admin, onMuteMember = { id, muted -> mutes += id to muted }) } }
        compose.onNodeWithText("Ann").performClick()
        compose.onAllNodesWithText(labels.removeMember).assertCountEquals(0)
        compose.onNodeWithText("Bob").performClick()
        compose.onAllNodesWithText(labels.removeMember).assertCountEquals(0)
        compose.onAllNodesWithText(labels.setAdmin).assertCountEquals(0)
        compose.onNodeWithText(labels.unmute).performClick()
        compose.runOnIdle { assertEquals(listOf("bob" to false), mutes) }
        // No capability: no management section, and leaving instead of dissolving.
        compose.onAllNodesWithText(labels.joinMode).assertCountEquals(0)
        compose.onAllNodesWithText(labels.onlyAdminPin).assertCountEquals(0)
        compose.onNodeWithText(labels.editName).assertDoesNotExist()
        compose.onNodeWithText(labels.leave).performScrollTo().assertIsDisplayed()
    }
}
