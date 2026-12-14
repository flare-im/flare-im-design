package com.flare.im.ui

import kotlin.test.Test
import kotlin.test.assertEquals

/** A contact profile offers an intent only when the host handles it, so a stranger gets no friend-only actions. */
class ContactDetailIntentTest {
    private val labels = FlareContactDetailLabels()
    private val lin = Contact(id = "u_lin", name = "林夏")

    @Test fun theActionRowHoldsOnlyTheHandledIntents() {
        assertEquals(listOf(ContactDetailAction.Message), contactDetailActions(handlesMessage = true, handlesCall = false, handlesVideo = false))
        assertEquals(
            listOf(ContactDetailAction.Message, ContactDetailAction.Call, ContactDetailAction.Video),
            contactDetailActions(handlesMessage = true, handlesCall = true, handlesVideo = true),
        )
        assertEquals(emptyList(), contactDetailActions(handlesMessage = false, handlesCall = false, handlesVideo = false))
    }

    @Test fun aStrangerHasNoPrivateRemarkOrEditor() {
        assertEquals(null, contactRemarkAndTagsItem("备注与标签", handled = false))
    }

    @Test fun theFlareIdIsThePublicHandleAndNeverTheAccountId() {
        assertEquals(null, contactAccountLine(lin, "账号"))
        assertEquals(null, contactAccountLine(lin.copy(flareId = "  "), "账号"))
        assertEquals("账号　linxia", contactAccountLine(lin.copy(flareId = "linxia"), "账号"))
        // The mini profile card follows the same rule.
        assertEquals("", profileCardMeta(lin))
        assertEquals("上海", profileCardMeta(lin.copy(region = "上海")))
        assertEquals("Flare ID · linxia · 上海", profileCardMeta(lin.copy(flareId = "linxia", region = "上海")))
    }

    @Test fun aFriendGetsOneLinkWithoutDuplicatingThePrivateRemark() {
        for (app in listOf(FlareAppStrings.zhCN, FlareAppStrings.enUS)) {
            val title = app.contactDetailRemarkAndTags
            val item = checkNotNull(contactRemarkAndTagsItem(title, handled = true))
            assertEquals("remarkAndTags", item.key)
            assertEquals(title, item.label)
            assertEquals("edit", item.icon)
            assertEquals(FlareSettingKind.Navigation, item.kind)
            assertEquals(null, item.detail)
        }
    }

    @Test fun reportOpensItsOwnGroupAndOnlyRemoveIsDestructive() {
        val extras = listOf(FlareDetailExtraAction("report", "Report", icon = "warning"))
        val menu = contactDetailMoreItems(labels, true, true, extras)
        assertEquals(listOf("Report", labels.block, labels.remove), menu.map { it.label })
        assertEquals(listOf("warning", "block", "delete"), menu.map { it.icon })
        assertEquals(listOf(false, false, true), menu.map { it.danger })
        assertEquals(listOf(false, true, false), actionMenuRows(menu).map { it.separatorBefore })
    }

    @Test fun moreNeverOffersUnhandledIntentsAndHostKeysCannotTriggerBuiltIns() {
        assertEquals(emptyList(), contactDetailMoreItems(labels, false, false, emptyList()))
        val report = FlareDetailExtraAction("block", "Report", danger = true)
        val menu = contactDetailMoreItems(labels, true, false, listOf(report))
        assertEquals(listOf("extra:block", "block"), menu.map { it.id })
        assertEquals(listOf(labels.remove), contactDetailMoreItems(labels, false, true, emptyList()).map { it.label })
    }
}
