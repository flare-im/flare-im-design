package com.flare.im.ui

import java.time.ZoneOffset
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Every independent message, local day label and unread boundary in the shared table. */
class MessageGroupingVectorsTest {
    private fun surface(name: String?) = FlareMessageSurface.fromWire(name) ?: error("unknown surface $name")

    @Test fun everyCaseFollowsTheTable() {
        val table = SpecTables.table("message-grouping-vectors.json")
        val now = table.long("nowMs")!!
        val zone = ZoneOffset.ofTotalSeconds(table.int("utcOffsetMinutes")!! * 60)
        val cases = table.items("cases")
        assertEquals(13, cases.size)
        for (case in cases) {
            val name = case.str("name")!!
            val me = case.str("currentUserId")!!
            val group = case.str("conversationKind") == "group"
            val options = case.obj("options")
            val source = case.items("messages")
            val items = source.map { m ->
                FlareMessageData(
                    id = m.str("id")!!, senderId = m.str("senderId")!!, senderName = "Ann",
                    sentAtMs = m.long("atMs")!!, content = FlareTextContent("text"),
                )
            }
            val surfaces = source.map { surface(it.str("surface")) }
            val rows = messageTimelineRows(items, case.str("unreadFromId"), zone, surfaces) { ms ->
                FlareTimeFormat.timelineDayKind(ms, now, zone).wire
            }
            val expected = case.items("rows")
            assertEquals(expected.size, rows.size, "$name: rows ${rows.map { it.key }}")
            for ((row, want) in rows.zip(expected)) {
                when (want.str("kind")) {
                    "date" -> assertEquals(want.str("label"), (row as MessageTimelineRow.Day).label, "$name date")
                    "unread" -> assertEquals("unread:${case.str("unreadFromId")}", (row as MessageTimelineRow.Unread).key, "$name unread")
                    "message" -> {
                        val message = row as MessageTimelineRow.Message
                        val id = want.str("id")!!
                        assertEquals(id, message.key, name)
                        val p = messageRowPresentation(
                            message = items[message.index],
                            surface = message.surface,
                            currentUserId = me,
                            groupConversation = group,
                            showIncomingAvatar = options?.bool("showIncomingAvatar") ?: true,
                            showSelfAvatar = options?.bool("showSelfAvatar") ?: true,
                            showGroupSenderName = options?.bool("showGroupSenderName") ?: true,
                        )
                        assertEquals(want.bool("showAvatar"), p.showAvatar, "$name $id avatar")
                        assertEquals(want.bool("showSenderName"), p.showSenderName, "$name $id name")
                        assertEquals(want.bool("reserveAvatarSpace"), p.reserveAvatarSpace, "$name $id gutter")
                        assertEquals(want.str("avatarPlacement"), p.avatarPlacement.name.lowercase(), "$name $id side")
                        assertEquals(want.bool("tail"), p.tail, "$name $id tail")
                    }
                    else -> error("$name: unknown row kind ${want.str("kind")}")
                }
            }
        }
    }

    @Test fun rowPresentationUsesItsDerivedSurface() {
        fun msg(id: String, content: FlareMessageContent, at: Long, lifecycle: FlareMessageLifecycle? = null) =
            FlareMessageData(id = id, senderId = "u1", senderName = "Ann", content = content, sentAtMs = at, lifecycle = lifecycle)
        val base = 1_792_632_600_000L
        val messages = listOf(
            msg("a", FlareTextContent("hi"), base),
            msg("b", FlareGenericContent("custom", "Poll", subtype = "flare.plugin.message.v1"), base + 60_000),
            msg("c", FlareTextContent("deleted"), base + 120_000, FlareMessageLifecycle(mutation = FlareMessageMutationState.Deleted)),
            msg("d", FlareImageContent("u"), base + 180_000),
            msg("e", FlareTextContent("again"), base + 240_000),
        )
        val rows = messages.map { messageRowPresentation(it, "me", groupConversation = true) }
        assertEquals(listOf(true, false, false, false, true), rows.map { it.tail })
        assertEquals(listOf(true, true, false, true, true), rows.map { it.showAvatar })
        assertEquals(rows.map { it.showAvatar }, rows.map { it.showSenderName })
        assertTrue(messageRowPresentation(messages.first(), "u1", groupConversation = true).showAvatar)
    }
}
