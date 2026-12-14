package com.flare.im.ui

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import java.util.Locale
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * The message surface, meta placement and receipt rules (docs/message-surface-and-meta.md C1–C3) against the
 * tables the four kits run: spec/message-surface-vectors.json, spec/message-meta-placement-vectors.json and
 * spec/message-receipt-vectors.json.
 */
class MessageSurfaceVectorsTest {
    private val zh = FlareStrings()

    private fun surface(name: String?): FlareMessageSurface =
        FlareMessageSurface.fromWire(name) ?: error("unknown surface $name")

    private fun status(name: String?): FlareMessageDeliveryStatus =
        FlareMessageDeliveryStatus.entries.first { it.name.equals(name, ignoreCase = true) }

    // ── C1 surface ──

    @Test fun everySurfaceCaseFollowsTheTable() {
        val table = SpecTables.table("message-surface-vectors.json")
        assertEquals(FlareMessageSurface.entries.map { it.wire }, table["surfaces"])
        val cases = table.items("cases")
        assertTrue(cases.size >= 40, "the shared table lost cases: ${cases.size}")
        for (case in cases) {
            val id = case.str("id")!!
            val input = case.obj("input")!!
            val got = flareMessageSurface(
                FlareMessageSurfaceInput(
                    contentType = input.str("contentType")!!,
                    subtype = input.str("subtype"),
                    registered = input.str("registered")?.let(::surface),
                    loneEmoji = input.bool("loneEmoji") ?: false,
                    hasQuote = input.bool("hasQuote") ?: false,
                    hasCaption = input.bool("hasCaption") ?: false,
                    recalled = input.bool("recalled") ?: false,
                    deleted = input.bool("deleted") ?: false,
                ),
            )
            assertEquals(surface(case.str("surface")), got, id)
        }
    }

    @Test fun theDefaultsTableIsTheKitsOwn() {
        val defaults = SpecTables.table("message-surface-vectors.json").obj("defaults")!!
        for ((wire, types) in defaults) {
            for (type in types as List<*>) {
                assertEquals(surface(wire as String), flareMessageSurface(FlareMessageSurfaceInput(contentType = type as String)), "$type")
            }
        }
    }

    @Test fun kitContentsMapOntoTheSpecVocabulary() {
        val expected = mapOf(
            FlareTextContent("hi") to "text",
            FlareRichTextContent("{}") to "richText",
            FlareImageContent("https://example.com/a.png") to "image",
            FlareImageGroupContent(emptyList()) to "imageGroup",
            FlareVideoContent("v") to "video",
            FlareAudioContent("a") to "audio",
            FlareFileContent("f.pdf", "u") to "file",
            FlareLocationContent("Here") to "location",
            FlareStickerContent() to "sticker",
            FlareEmojiContent("🎉") to "emoji",
            FlareCardContent("Ann") to "card",
            FlareNotificationContent("joined") to "notification",
            FlarePlaceholderContent("…") to "placeholder",
            FlarePollContent("p", "Lunch?") to "vote",
            FlareTaskContent("t", "Do") to "task",
            FlareCalendarContent("c", "Meet") to "schedule",
            FlareMiniAppContent("m", "App") to "miniProgram",
            FlareAnnouncementContent("a", "News") to "announcement",
            FlareLinkCardContent("u", "Link") to "linkCard",
            FlareGenericContent("rich_text", "") to "richText",
            FlareGenericContent("image_group", "") to "imageGroup",
            FlareGenericContent("link_card", "") to "linkCard",
            FlareGenericContent("mini_program", "") to "miniProgram",
            FlareGenericContent("merged_forward", "") to "forward",
            FlareGenericContent("forward", "") to "forward",
            FlareGenericContent("thread", "") to "thread",
            FlareGenericContent("quote", "") to "quote",
            FlareGenericContent("custom", "") to "custom",
        )
        for ((content, type) in expected) assertEquals(type, flareMessageContentType(content).first, content.toString())
        assertEquals("custom" to "plugin.redpacket.card", flareMessageContentType(FlareGenericContent("custom.plugin.redpacket.card", "")))
        assertEquals("custom" to "acme.gif", flareMessageContentType(FlareGenericContent("custom:acme.gif", "")))
        assertEquals("custom" to "flare.plugin.message.v1",
            flareMessageContentType(FlareGenericContent("custom", "", subtype = "flare.plugin.message.v1")))
    }

    private fun message(content: FlareMessageContent, replyTo: FlareReplyTarget? = null, lifecycle: FlareMessageLifecycle? = null) =
        FlareMessageData(id = "m", senderId = "u", senderName = "Ann", content = content, replyTo = replyTo, lifecycle = lifecycle)

    @Test fun singleMediaCaptionsAreTrimmedAndOnlyCaptionedVideosGainABubble() {
        val image = FlareImageContent("photo", alt = "  Morning light  ")
        val video = FlareVideoContent("clip", description = "  Evening light  ")
        assertEquals("Morning light", image.mediaCaption)
        assertEquals("Evening light", video.mediaCaption)
        assertEquals(FlareMessageSurface.BareMedia, flareMessageSurface(message(image)))
        assertEquals(FlareMessageSurface.Bubble, flareMessageSurface(message(video)))
        for (blank in listOf(null, "", " \n ")) {
            val picture = image.copy(alt = blank)
            val clip = video.copy(description = blank)
            assertNull(picture.mediaCaption)
            assertNull(clip.mediaCaption)
            assertEquals(FlareMessageSurface.BareMedia, flareMessageSurface(message(clip)))
            assertEquals(zh.previewImage, flareMessagePreviewText(picture, zh))
            assertEquals(zh.previewVideo, flareMessagePreviewText(clip, zh))
        }
    }

    /** The double layer of P0-1: every plugin card is a card, so the row draws no bubble around PluginView's shell. */
    @Test fun pluginAndRedPacketCardsAreCardsWithoutRegistering() {
        val plugin = message(FlareGenericContent("custom", "Poll", subtype = "flare.plugin.message.v1"))
        val packet = message(FlareGenericContent("custom.plugin.redpacket.card", "Red packet"))
        val bare = message(FlareGenericContent("custom", "Card"))
        for (m in listOf(plugin, packet, bare)) {
            assertEquals(FlareMessageSurface.Card, flareMessageSurface(m), m.content.type)
            assertNull(messageBubbleShape(flareMessageSurface(m), self = true))
        }
        val quoted = plugin.copy(replyTo = FlareReplyTarget(messageId = "m0", senderName = "Bo", summary = "hi"))
        assertEquals(FlareMessageSurface.Card, flareMessageSurface(quoted), "a quote goes inside the card's shell")
        assertEquals(FlareMessageSurface.Card, flareMessageSurface(message(FlareLocationContent("Here"))))
        assertEquals(FlareMessageSurface.Card, flareMessageSurface(message(FlareCardContent("Ann"))))
    }

    @Test fun everyBubbleUsesTheSmallTopCornerByTheSender() {
        assertEquals(RoundedCornerShape(4.dp, 14.dp, 14.dp, 14.dp), messageBubbleShape(FlareMessageSurface.Bubble, false))
        assertEquals(RoundedCornerShape(14.dp, 4.dp, 14.dp, 14.dp), messageBubbleShape(FlareMessageSurface.Bubble, true))
        assertNull(messageBubbleShape(FlareMessageSurface.BareMedia, false))
        val file = message(FlareFileContent("f.pdf", "u"))
        assertEquals(FlareMessageSurface.Card, flareMessageSurface(file))
        assertNull(messageBubbleShape(flareMessageSurface(file), false))
    }

    @Test fun registrationsAreLookedUpByKeySubtypeAndType() {
        val gif = message(FlareGenericContent("custom", "", subtype = "acme.gif"))
        assertEquals(FlareMessageSurface.BareMedia, flareMessageSurface(gif, mapOf("custom:acme.gif" to FlareMessageSurface.BareMedia)))
        assertEquals(FlareMessageSurface.Card, flareMessageSurface(gif, mapOf("custom:other" to FlareMessageSurface.BareMedia)))
        val weather = message(FlareGenericContent("acme.weather", "Sunny"))
        assertEquals(FlareMessageSurface.Bubble, flareMessageSurface(weather), "a type the kit does not know is a bubble")
        assertEquals(FlareMessageSurface.Card, flareMessageSurface(weather, mapOf("acme.weather" to FlareMessageSurface.Card)))
        val quoted = gif.copy(replyTo = FlareReplyTarget(messageId = "m0", senderName = "Bo", summary = "hi"))
        assertEquals(FlareMessageSurface.Bubble, flareMessageSurface(quoted, mapOf("custom:acme.gif" to FlareMessageSurface.BareMedia)))
    }

    @Test fun recallsDeletionsAndNoticesAreCentred() {
        assertEquals(FlareMessageSurface.Centered, flareMessageSurface(message(FlareTextContent("x"), lifecycle = FlareMessageLifecycle(mutation = FlareMessageMutationState.Deleted))))
        assertEquals(FlareMessageSurface.Centered, flareMessageSurface(message(FlareTextContent("x"), lifecycle = FlareMessageLifecycle(mutation = FlareMessageMutationState.Recalled))))
        assertEquals(FlareMessageSurface.Centered, flareMessageSurface(message(FlareNotificationContent("joined"))))
        val deleted = message(FlareImageContent("u"), lifecycle = FlareMessageLifecycle(mutation = FlareMessageMutationState.Deleted))
        assertTrue(deleted.isDeleted)
        assertEquals("消息已删除", messageNoticeText(deleted, self = false, FlareConversationKind.Group, zh))
    }

    @Test fun aLoneEmojiIsBareMedia() {
        val known = { key: String -> key == "smile" }
        assertTrue(flareIsLoneEmojiText("[smile]", emptyList(), known))
        assertFalse(flareIsLoneEmojiText("[nope]", emptyList(), known), "an unknown pack key stays text")
        assertTrue(flareIsLoneEmojiText(" 😀 ", emptyList(), known))
        assertTrue(flareIsLoneEmojiText("👨‍👩‍👧", emptyList(), known), "a ZWJ family is one emoji")
        assertTrue(flareIsLoneEmojiText("🇨🇳", emptyList(), known), "a flag is one emoji")
        assertTrue(flareIsLoneEmojiText("👍🏽", emptyList(), known), "a skin tone joins its emoji")
        assertTrue(flareIsLoneEmojiText("1️⃣", emptyList(), known), "a keycap")
        assertFalse(flareIsLoneEmojiText("😀😀", emptyList(), known))
        assertFalse(flareIsLoneEmojiText("hi 😀", emptyList(), known))
        assertFalse(flareIsLoneEmojiText("1", emptyList(), known))
        assertFalse(flareIsLoneEmojiText("😀", listOf(FlareTextMentionSpan(0, 2)), known), "mentions make it text")
        assertEquals(FlareMessageSurface.BareMedia, flareMessageSurface(message(FlareTextContent("😀"))))
        assertEquals(FlareMessageSurface.Bubble, flareMessageSurface(message(FlareTextContent("😀"), replyTo = FlareReplyTarget(messageId = "m0", senderName = "Bo", summary = "hi"))))
    }

    // ── C2 meta placement ──

    @Test fun metaPlacementToneAndFailedBadgeFollowTheTable() {
        val table = SpecTables.table("message-meta-placement-vectors.json")
        assertEquals(FlareMessageMetaPlacement.entries.map { it.wire }, table["placements"])
        val cases = table.items("cases")
        assertTrue(cases.size >= 17)
        for (case in cases) {
            val id = case.str("id")!!
            val placement = flareMessageMetaPlacement(surface(case.str("surface")), case.str("contentType")!!)
            val expect = case.obj("expect")!!
            assertEquals(expect.str("placement"), placement.wire, "$id placement")
            val self = case.bool("self")!!
            val st = status(case.str("status"))
            val tone = when (flareMessageMetaTone(placement, self, st)) {
                FlareMessageMetaTone.Default -> "default"
                FlareMessageMetaTone.OnOutgoing -> "onOutgoing"
            }
            assertEquals(expect.str("tone"), tone, "$id tone")
            // Placement and tone remain C2. P5 draws the failure badge outside the message.
            val receipt = flareMessageReceiptPresentation(FlareConversationKind.Single, self, st, null)
            if (expect.bool("failedBadge")!!) {
                assertEquals(FlareMessageReceiptMark.Failed, receipt.mark, "$id external badge")
                assertNull(receipt.metaMark, "$id no retry inside the metadata")
            } else {
                assertFalse(receipt.mark == FlareMessageReceiptMark.Failed, "$id no badge")
                assertEquals(receipt.mark, receipt.metaMark, "$id metadata")
            }
        }
        assertEquals("发送失败，重试", zh.messageSendFailedRetry)
        assertEquals(SpecTables.copy("messageSendFailedRetry", "zh"), zh.messageSendFailedRetry)
    }

    // ── bubble palette ──

    /** A token path of the shared table in [colors]. */
    private fun token(path: String?, colors: FlareColors): androidx.compose.ui.graphics.Color? = when (path) {
        null -> null
        "message.incoming.background" -> colors.messageIncomingBackground
        "message.incoming.foreground" -> colors.messageIncomingForeground
        "message.outgoing.background" -> colors.messageOutgoingBackground
        "message.outgoing.foreground" -> colors.messageOutgoingForeground
        "message.failed.background" -> colors.messageFailedBackground
        "message.failed.foreground" -> colors.messageFailedForeground
        "message.failed.border" -> colors.messageFailedBorder
        else -> error("unknown token $path")
    }

    @Test fun theBubblePaletteFollowsTheTable() {
        val palette = SpecTables.table("message-surface-vectors.json").obj("palette")!!
        val tones = palette.obj("tones")!!
        assertEquals(FlareMessageBubbleTone.entries.map { it.wire }.toSet(), tones.keys)
        val cases = palette.items("cases")
        assertTrue(cases.size >= 8, "the shared table lost cases: ${cases.size}")
        for (case in cases) {
            val id = case.str("id")!!
            val tone = flareMessageBubbleTone(case.bool("self")!!, status(case.str("status")))
            assertEquals(case.str("tone"), tone.wire, id)
        }
        for (colors in listOf(FlareColors.Light, FlareColors.Dark, FlareColors.resolve(FlareBrandTheme.Ocean, false))) {
            for (tone in FlareMessageBubbleTone.entries) {
                val expected = tones.obj(tone.wire)!!
                val got = flareMessageBubblePalette(tone, colors)
                assertEquals(token(expected.str("background"), colors), got.background, "${tone.wire} background")
                assertEquals(token(expected.str("foreground"), colors), got.foreground, "${tone.wire} foreground")
                assertEquals(token(expected.str("edge"), colors), got.edge, "${tone.wire} edge")
            }
        }
    }

    /** The chat canvas (`palette.canvas`): the incoming bubble stands off message.canvas in every brand and both modes. */
    @Test fun theIncomingBubbleStandsOffTheChatCanvas() {
        val canvas = SpecTables.table("message-surface-vectors.json").obj("palette")!!.obj("canvas")!!
        assertEquals("message.canvas", canvas.str("background"))
        val minimum = (canvas["minIncomingContrast"] as Number).toDouble()
        for (brand in FlareBrandTheme.entries) {
            for (dark in listOf(false, true)) {
                val colors = FlareColors.resolve(brand, dark)
                val (a, b) = colors.messageIncomingBackground.luminance().toDouble() to colors.messageCanvas.luminance().toDouble()
                val ratio = (maxOf(a, b) + 0.05) / (minOf(a, b) + 0.05)
                assertTrue(ratio >= minimum, "$brand dark=$dark: $ratio")
            }
        }
    }

    // ── C3 receipt ──

    private fun readSummary(raw: Map<*, *>?): FlareMessageReadSummary? =
        raw?.let { FlareMessageReadSummary(it.int("readCount")!!, it.int("unreadCount")!!, it.int("total")!!) }

    private fun kind(name: String?): FlareConversationKind =
        if (name == "group") FlareConversationKind.Group else FlareConversationKind.Single

    private val english = flareStringsEnglish()
    private val receipts by lazy { SpecTables.table("message-receipt-vectors.json") }

    @Test fun receiptMarksAndReadRingsFollowTheTable() {
        val rules = receipts.obj("markRules")!!
        for (rule in listOf("mark", "ring", "ringLabel", "labels")) assertTrue(!rules.str(rule).isNullOrBlank(), rule)
        val marks = receipts.items("marks")
        assertEquals(20, marks.size)
        assertEquals(FlareMessageDeliveryStatus.entries.toSet(), marks.map { status(it.str("status")) }.toSet())
        for (case in marks) {
            val id = case.str("id")!!
            val summary = readSummary(case.obj("readSummary"))
            val receipt = flareMessageReceiptPresentation(
                kind(case.str("conversationKind")), case.bool("self")!!, status(case.str("status")), summary,
            )
            val expect = case.obj("expect")!!
            assertEquals(expect.str("mark"), receipt.mark?.wire, "$id mark")
            val ring = expect.obj("ring")
            if (ring == null) {
                assertNull(receipt.ring, "$id ring")
                continue
            }
            val shown = requireNotNull(receipt.ring) { id }
            assertEquals(ring.str("state"), shown.state.name.lowercase(), "$id state")
            assertEquals((ring["fraction"] as Number).toFloat(), shown.fraction, "$id fraction")
            for ((locale, strings) in listOf(Locale.CHINA to zh, Locale.US to english)) {
                assertEquals(ring.obj("label")!!.str(locale.language), shown.label(strings), "$id $locale label")
                assertEquals(ring.obj("button")!!.str(locale.language), shown.buttonLabel(strings, locale), "$id $locale button")
            }
        }
    }

    @Test fun theRowReadsAsOneUnit() {
        val labels = receipts.items("labels")
        assertEquals(12, labels.size)
        for (case in labels) {
            val locale = Locale.forLanguageTag(case.str("locale")!!)
            val strings = if (locale.language == "zh") zh else english
            val label = flareMessageAccessibilityLabel(
                sender = case.str("sender")!!, preview = case.str("preview")!!, time = case.str("time")!!,
                self = case.bool("self")!!, status = status(case.str("status")), strings = strings, locale = locale,
                conversationKind = kind(case.str("conversationKind")), readSummary = readSummary(case.obj("readSummary")),
            )
            assertEquals(case.str("expect"), label, case.str("id"))
        }
    }

    @Test fun theNewCopyMatchesTheSharedSource() {
        for ((key, value) in listOf(
            "messagePeerRead" to zh.messagePeerRead,
            "messageReadRing" to zh.messageReadRing,
            "messageReadRingOpen" to zh.messageReadRingOpen,
            "messageReadSummaryAllRead" to zh.messageReadSummaryAllRead,
            "messageSendFailedRetry" to zh.messageSendFailedRetry,
        )) assertEquals(SpecTables.copy(key, "zh"), value, key)
    }

    @Test fun readProgressUsesOnlyConsistentCounts() {
        for (read in 0..4) {
            val summary = FlareMessageReadSummary(read, 4 - read, 4)
            assertTrue(summary.valid)
            val receipt = flareMessageReceiptPresentation(FlareConversationKind.Group, true, FlareMessageDeliveryStatus.Sent, summary)
            assertEquals(read / 4f, receipt.ring?.fraction)
        }
        assertFalse(FlareMessageReadSummary(2, -1, 1).valid)
        assertFalse(FlareMessageReadSummary(Int.MAX_VALUE, Int.MAX_VALUE, -2).valid)
        assertTrue(FlareMessageReadSummary(Int.MAX_VALUE, 0, Int.MAX_VALUE).valid)
    }

    @Test fun ringUsesTheBubbleForegroundOrTheSurfaceReadAccent() {
        for (brand in FlareBrandTheme.entries) {
            for (dark in listOf(false, true)) {
                val colors = FlareColors.resolve(brand, dark)
                val outgoing = messageMetaPalette(colors, FlareMessageMetaTone.OnOutgoing)
                val surface = messageMetaPalette(colors, FlareMessageMetaTone.Default)
                assertEquals(colors.messageOutgoingForeground, outgoing.text)
                assertEquals(colors.messageOutgoingForeground, outgoing.read)
                assertEquals(colors.messageOutgoingForeground, outgoing.glyph)
                assertEquals(colors.messageMetaForeground, surface.text)
                assertEquals(colors.messageOutgoingForeground, outgoing.ring)
                assertEquals(colors.messageOutgoingBackground, outgoing.ringCheck)
                assertEquals(colors.messageStatusRead, surface.ring)
                assertEquals(colors.bgPrimary, surface.ringCheck)
            }
        }
    }

    @Test fun offlineSpeechDoesNotOfferRetryEvenIfACallbackRemains() {
        val status = FlareMessageDeliveryStatus.Failed
        val reason = zh.presenceOffline
        assertFalse(messageStatusResendable(status, hasOnResend = true, disabledReason = reason))
        val label = flareMessageAccessibilityLabel("", " ", "", true, status, zh, Locale.CHINA, resendDisabledReason = reason)
        assertEquals(reason, label)
        assertTrue(messageStatusResendable(status, hasOnResend = true))
    }

    @Test fun theBubbleCapsAgainstThePaneNotTheScreen() {
        assertEquals(294.4f, flareBubbleMaxWidth(390.dp, compact = true).value, 0.01f)
        assertEquals(382.4f, flareBubbleMaxWidth(500.dp, compact = true).value, 0.01f)
        assertEquals(0.dp, flareBubbleMaxWidth(20.dp, compact = true))
        // A two-pane tablet: the timeline pane is narrower than the rail breakpoint, so it takes the compact share.
        assertEquals(FlareSizes.componentBubbleMaxWidthRatioCompact * 500, flareBubbleMaxWidth(500.dp, compact = false).value, 0.01f)
        assertEquals(FlareSizes.componentBubbleMaxWidthRatioRegular * 800, flareBubbleMaxWidth(800.dp, compact = false).value, 0.01f)
        assertEquals(FlareSizes.bubbleMaxWidth, flareBubbleMaxWidth(2000.dp, compact = false))
        assertEquals(880.dp, FlareSizes.messageTimelineContentMaxWidth - messageRowInset(compact = false) * 2)
    }

    @Test fun wideEditedMetaWrapsUnderTheFullPhoneTextWidth() = with(Density(1f)) {
        val bubble = flareBubbleMaxWidth(390.dp, compact = true).roundToPx()
        val body = bubble - 2 * FlareSizes.componentBubblePaddingX.roundToPx()
        val gap = FlareSizes.spacingSm.roundToPx()
        // Reserve a meta slot as wide as the pin, timestamp and edited label together.
        val meta = 103.dp.roundToPx()
        assertEquals(294, bubble)
        assertEquals(266, body)
        assertNull(inlineMetaEnd(body, gap, meta, body))
        assertNull(inlineMetaEnd(156, gap, meta, body))
        assertEquals(body, inlineMetaEnd(155, gap, meta, body))
        assertNull(inlineMetaEnd(-1, gap, meta, body))
    }

    @Test fun imagesUseAtMostThreeQuartersOfThePaneAndCapAt290() {
        assertEquals(240.dp, timelineImageWidth(320.dp))
        assertEquals(290.dp, timelineImageWidth(390.dp))
        assertEquals(290.dp, timelineImageWidth(912.dp))
    }

    @Test fun fileSizesSpeakTheKitLocale() {
        assertEquals("512 B", flareFileSize(512, zh, Locale.CHINA))
        assertEquals("2.0 KB", flareFileSize(2048, zh, Locale.US))
        assertEquals("1,5 MB", flareFileSize(1_572_864, zh, Locale.GERMANY))
        assertEquals("1.0 GB", flareFileSize(1L shl 30, zh, Locale.UK))
        assertEquals("3 Bytes", flareFileSize(3, FlareStrings { fileSizeBytes = "{n} Bytes" }, Locale.US))
    }
}
