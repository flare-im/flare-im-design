package com.flare.im.ui

import androidx.compose.ui.unit.dp
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class MessageActionSheetTest {
    private val strings = FlareStrings()
    private val reply = FlareMessageMenuEntry("reply", strings.messageActionReply, "reply")
    private val pin = FlareMessageMenuEntry("pin", strings.messageActionPin, "pin")
    private val delete = FlareMessageMenuEntry("deleteSelf", strings.messageActionDeleteSelf, "delete", enabled = false)

    @Test fun sectionsFollowPriorityWhilePreservingEntryState() {
        val sections = messageMenuSections(listOf(delete, pin, reply))
        assertEquals(listOf(reply, pin), sections.quick)
        assertTrue(sections.list.isEmpty())
        assertEquals(listOf(delete), sections.danger)
        assertEquals(listOf(pin), messageMenuSections(listOf(pin)).quick)
        assertTrue(messageMenuSections(emptyList()).isEmpty)
    }

    @Test fun entryDefaultsToEnabledAndSheetHasAccessibleDefaults() {
        assertTrue(pin.enabled)
        assertEquals("暂无可用操作", FlareStrings().messageActionSheetEmpty)
        assertEquals("消息操作", FlareStrings().messageActionSheetLabel)
    }

    private val everything = FlareMessageActionAvailability(
        canReply = true, canForward = true, canCopy = true, canEdit = true, canDelete = true, canRecall = true,
        canPin = true, canUnpin = true, canReact = true, canMultiSelect = true, canSave = true, canResend = true,
    )

    private val text = FlareTextContent("明天十点开会")

    private fun ids(availability: FlareMessageActionAvailability, hidden: Set<String> = emptySet(), content: FlareMessageContent? = text) =
        messageMenuActions(availability, FlareStrings(), hidden, content).map { it.id }

    @Test fun standardActionsIncludeOnlyWhatTheCoreAllows() {
        assertEquals(
            listOf("reply", "forward", "recall", "resend", "multiSelect", "mark", "pin", "pinSelf", "unpin", "copy", "preview", "save", "edit", "deleteSelf").sorted(),
            ids(everything).sorted(),
        )
        assertTrue(ids(FlareMessageActionAvailability()).isEmpty())
    }

    @Test fun eachStandardActionHangsOnItsCoreFlag() {
        assertEquals(listOf("mark", "deleteSelf"), ids(FlareMessageActionAvailability(canDelete = true)))
        assertEquals(listOf("pin", "pinSelf"), ids(FlareMessageActionAvailability(canPin = true)))
        assertEquals(listOf("multiSelect", "preview"), ids(FlareMessageActionAvailability(canMultiSelect = true)))
        assertEquals(listOf("unpin"), ids(FlareMessageActionAvailability(canUnpin = true)))
        assertEquals(listOf("resend"), ids(FlareMessageActionAvailability(canResend = true)))
        assertTrue(ids(FlareMessageActionAvailability(canReact = true)).isEmpty())
    }

    @Test fun groupsAndLabelsBelongToTheKit() {
        val entries = messageMenuActions(everything, FlareStrings(), content = text)
        val sections = messageMenuSections(entries)
        assertEquals(listOf("resend", "reply", "forward", "save"), sections.quick.map { it.id })
        assertEquals(listOf("edit", "copy", "multiSelect", "preview", "mark", "pin", "pinSelf", "unpin"), sections.list.map { it.id })
        assertEquals(listOf("recall", "deleteSelf"), sections.danger.map { it.id })
        assertEquals(strings.messageActionDeleteSelf, sections.danger.last().label)
        assertEquals("撤回", entries.single { it.id == "recall" }.label)
        val english = FlareStrings { messageActionRecall = "Recall" }
        assertEquals("Recall", messageMenuActions(everything, english, content = text).single { it.id == "recall" }.label)
    }

    @Test fun copyNeedsTextToCopyEvenWhenTheCoreAllowsIt() {
        // The core's canCopy counts a media preview token as text; an image, voice or file message has nothing to copy.
        val copyOnly = FlareMessageActionAvailability(canCopy = true)
        assertEquals(listOf("copy"), ids(copyOnly))
        for (media in listOf<FlareMessageContent>(
            FlareImageContent("https://example.invalid/a.jpg"), FlareAudioContent("https://example.invalid/a.m4a", 3),
            FlareFileContent("spec.pdf", "https://example.invalid/spec.pdf"), FlareVideoContent("https://example.invalid/v.mp4"),
        )) assertTrue(ids(copyOnly, content = media).isEmpty(), "${media.type} offers no Copy")
        assertTrue(ids(copyOnly, content = FlareTextContent("   ")).isEmpty(), "blank text offers no Copy")
        assertTrue(ids(copyOnly, content = null).isEmpty(), "an unknown message offers no Copy")
        assertEquals("明天十点开会", flareMessageCopyText(text))
        assertEquals(null, flareMessageCopyText(FlareImageContent("https://example.invalid/a.jpg")))
    }

    @Test fun hiddenActionsAreLeftOut() {
        val shown = ids(everything, hidden = setOf("multiSelect", "preview"))
        assertTrue("multiSelect" !in shown && "preview" !in shown)
        assertEquals(12, shown.size)
    }

    @Test fun availabilityReadsTheCoreJson() {
        val parsed = FlareMessageActionAvailability.fromJson(
            mapOf("canReply" to true, "canPin" to false, "canCopy" to "true", "canDelete" to 1, "unknown" to true),
        )
        assertEquals(FlareMessageActionAvailability(canReply = true), parsed)
        assertEquals(FlareMessageActionAvailability(), FlareMessageActionAvailability.fromJson(emptyMap()))
    }

    @Test fun standardActionsNameTheRegistryIconForTheirConcept() {
        val icons = messageMenuActions(everything, FlareStrings(), content = text).associate { it.id to it.icon }
        val registry = mapOf(
            "reply" to "reply", "forward" to "forward", "recall" to "recall", "resend" to "refresh",
            "multiSelect" to "multi-select", "mark" to "mark", "pin" to "pin", "unpin" to "unpin",
            "copy" to "copy", "preview" to "eye", "save" to "download", "edit" to "edit", "deleteSelf" to "delete",
        )
        for ((id, name) in registry) assertEquals(name, icons[id], "$id draws `$name`")
        // Every name is one the registry really has, so no standard action draws the fallback glyph.
        for (name in icons.values) assertTrue(name in flareIconNames, "`$name` is a registry name")
        // Recall is not reply, and unpin is not pin.
        assertTrue(icons["recall"] != icons["reply"])
        assertTrue(icons["unpin"] != icons["pin"])
    }

    @Test fun hostActionsKeepTheirLabelsAndFollowTheSharedLayout() {
        val extras = FlareMessageHostAction.entries.reversed().map { it.entry(strings) }
        val menu = messageMenuSections(extras + listOf(delete, reply))
        assertEquals(listOf(reply), menu.quick)
        assertEquals(listOf("scan", "report"), menu.list.map { it.id })
        assertEquals("flag", menu.list.single { it.id == "report" }.icon)
        assertEquals(listOf(strings.messageActionScan, strings.report), menu.list.map { it.label })
        assertEquals(listOf("deleteSelf", "deleteForMembers"), menu.danger.map { it.id })
        assertEquals(strings.messageActionDeleteForMembers, menu.danger.last().label)
        for (entry in extras) assertTrue(entry.icon in flareIconNames)
    }

    @Test fun repeatedExtrasDoNotAddRowsOrReenableAnAction() {
        val plugin = FlareMessageMenuEntry("plugin.test.save", strings.messageActionSave, "download")
        val menu = messageMenuSections(listOf(plugin, delete, plugin, delete.copy(enabled = true)))
        assertEquals(listOf(plugin), menu.list)
        assertEquals(listOf(delete), menu.danger)
        assertEquals(listOf(plugin.id), flareLayoutMessageMenu(listOf(plugin.id, plugin.id)).list)
    }

    @Test fun aSavedFileReplacesSaveWithLocateOnlyWhenAllowed() {
        val allowed = FlareMessageActionAvailability(canSave = true)
        val entries = messageMenuActions(allowed, strings, mediaSaved = true)
        assertEquals(listOf(FlareMessageMenuEntry("locate", strings.messageActionLocate, "folder")), entries)
        assertTrue(messageMenuActions(allowed, strings, hidden = setOf("locate"), mediaSaved = true).isEmpty())
        assertTrue(messageMenuActions(FlareMessageActionAvailability(), strings, mediaSaved = true).isEmpty())
    }

    @Test fun sixReactionCellsFitThePhoneAndRetainATouchTargetAtNarrowWidths() {
        val count = flareQuickReactions.size
        val padding = FlareSizes.spacing2md * 2
        assertEquals(6, count)
        assertEquals(2.dp, messageReactionGap)
        val width = messageReactionCellWidth(390.dp - padding, count)
        assertEquals(58.dp, width)
        assertEquals(358.dp, width * count + messageReactionGap * (count - 1))
        assertEquals(278.dp / count, messageReactionCellWidth(316.dp - padding, count))
        assertEquals(44.dp, messageReactionCellWidth(302.dp - padding, count))
        assertEquals(44.dp, messageReactionCellWidth(260.dp - padding, count))
        assertEquals(44.dp, FlareSizes.touchTargetMin)
        assertEquals(46.dp, FlareSizes.componentMessageReactionHitHeight)
    }

    @Test fun sheetListDividersStartUnderTheLabels() {
        assertEquals(50.dp, messageActionLabelInset)
        assertEquals(64.dp, FlareSizes.spacing2md + messageActionLabelInset)
        assertEquals(52.dp, FlareSizes.componentMessageListRowMinHeight)
    }

    @Test fun quickColumnsRespectTextSizeAndSpaceForAnIcon() {
        val width = FlareSizes.componentMessageSheetMaxWidth
        val usual = FlareSizes.fontSizeMd.value.dp
        for (count in 1..4) assertEquals(count, messageQuickColumns(count, usual, width))
        assertEquals(2, messageQuickColumns(4, FlareSizes.fontSize2xl.value.dp, width))
        assertEquals(1, messageQuickColumns(4, usual, FlareSizes.componentMessageQuickBlockSize))
        assertEquals(1, messageQuickColumns(4, usual, 97.dp))
        assertEquals(2, messageQuickColumns(4, usual, 98.dp))
    }

    @Test fun messagePanelsStayAtTheBottomOnWideScreensAndHonorTheHeightCap() {
        val available = FlareSizes.componentMessageSheetMaxWidth
        val cap = available * FlareSizes.componentMessageSheetMaxHeightRatio
        for (compact in listOf(true, false)) {
            assertEquals(FlareResolvedOverlay.Sheet, resolveOverlayPresentation(FlareSheetPresentation.Message, compact))
        }
        assertEquals(cap, flareSheetHeightCap(null, available))
        assertEquals(cap, flareSheetHeightCap(available, available))
        assertEquals(FlareSizes.headerHeight, flareSheetHeightCap(FlareSizes.headerHeight, available))
    }
}
