package com.flare.im.ui

import androidx.compose.ui.graphics.Color
import java.util.Locale

// The message row's surface, the place its time and receipt take, and the receipt it draws
// (docs/message-surface-and-meta.md C1–C3). Every rule here is a pure function the four kits run against the
// same tables: spec/message-surface-vectors.json, spec/message-meta-placement-vectors.json and
// spec/message-receipt-vectors.json.

/**
 * The surface a timeline row draws its content on. Spec: dataTypes `MessageSurface`.
 *
 * - [Bubble]: the coloured bubble (incoming / outgoing surfaces, top corner by the sender).
 * - [BareMedia]: the media is the surface — no bubble background, padding or tail.
 * - [Card]: the content component's own shell is the surface (PluginView, RedPacketCard, a location or contact card…);
 *   [MessageBubble] draws no background, border, padding, tail or shadow around it.
 * - [Centered]: one centred notice line (system lines, recalls, deletions).
 */
enum class FlareMessageSurface(val wire: String) {
    Bubble("bubble"), BareMedia("bareMedia"), Card("card"), Centered("centered");

    companion object {
        fun fromWire(value: String?): FlareMessageSurface? = entries.firstOrNull { it.wire == value }
    }
}

/** Where a message's time, labels and receipt sit. Spec: dataTypes `MessageMetaPlacement`. */
enum class FlareMessageMetaPlacement(val wire: String) {
    /** After the text's last line inside the bubble; on its own trailing row when it does not fit beside it. */
    Inline("inline"),

    /** Its own trailing row inside the bubble, under the content. */
    BubbleFooter("bubbleFooter"),

    /** Under the surface (spacing xs), at the trailing edge, in the default palette. */
    Below("below"),

    /** No time and no status (centred notices). */
    None("none");

    companion object {
        fun fromWire(value: String?): FlareMessageMetaPlacement? = entries.firstOrNull { it.wire == value }
    }
}

/**
 * The core SDK's group read summary of the viewer's own message (`MessageReceiptView.readSummary`). Spec: dataTypes
 * `MessageReadSummary`. Absent in single chats, in groups above the large-group threshold and before the SDK has data.
 */
data class FlareMessageReadSummary(val readCount: Int, val unreadCount: Int, val total: Int) {
    /** Subtract after checking the bounds to avoid overflow on malformed summaries. */
    val valid: Boolean get() = readCount >= 0 && unreadCount >= 0 && total > 0 && readCount == total - unreadCount
}

/**
 * The facts [flareMessageSurface] reads. [contentType] is the spec vocabulary (`text`, `richText`, `image`,
 * `imageGroup`, `video`, `audio`, `file`, `location`, `card`, `linkCard`, `vote`, `task`, `schedule`, `announcement`,
 * `miniProgram`, `forward`, `thread`, `quote`, `custom`, `placeholder`, `system`, `notification`); [registered] is the
 * surface a host registered for the content's key ([FlareContentScope] `surfaces`).
 */
data class FlareMessageSurfaceInput(
    val contentType: String,
    val subtype: String? = null,
    val registered: FlareMessageSurface? = null,
    /** A text that is one emoji pack token or one emoji, with no mentions. */
    val loneEmoji: Boolean = false,
    /** The message replies to another one. */
    val hasQuote: Boolean = false,
    /** A video that carries a caption that is not blank. */
    val hasCaption: Boolean = false,
    val recalled: Boolean = false,
    val deleted: Boolean = false,
)

private val surfaceDefaults: Map<String, FlareMessageSurface> = buildMap {
    for (type in listOf("text", "richText", "audio", "imageGroup", "quote", "placeholder")) put(type, FlareMessageSurface.Bubble)
    for (type in listOf("image", "sticker", "emoji")) put(type, FlareMessageSurface.BareMedia)
    for (type in listOf("file", "location", "card", "linkCard", "vote", "task", "schedule", "announcement", "miniProgram", "forward", "thread", "custom")) {
        put(type, FlareMessageSurface.Card)
    }
    for (type in listOf("system", "notification")) put(type, FlareMessageSurface.Centered)
}

/**
 * The surface of one row (spec/message-surface-vectors.json `rules.order`), first match wins: a recall or a deletion is a
 * centred notice; so are system and notification lines; then the host's registration (bare media that quotes is a
 * bubble); a quote keeps a card a card and makes every other content a bubble; a video is bare without a caption; a text
 * is bare when it is a lone emoji; then the defaults table. A content type the kit does not know is a bubble.
 */
fun flareMessageSurface(input: FlareMessageSurfaceInput): FlareMessageSurface {
    if (input.recalled || input.deleted) return FlareMessageSurface.Centered
    if (input.contentType == "system" || input.contentType == "notification") return FlareMessageSurface.Centered
    input.registered?.let { registered ->
        return if (registered == FlareMessageSurface.BareMedia && input.hasQuote) FlareMessageSurface.Bubble else registered
    }
    val default = surfaceDefaults[input.contentType]
    if (input.hasQuote) return if (default == FlareMessageSurface.Card) FlareMessageSurface.Card else FlareMessageSurface.Bubble
    if (input.contentType == "video") return if (input.hasCaption) FlareMessageSurface.Bubble else FlareMessageSurface.BareMedia
    if (input.contentType == "text") return if (input.loneEmoji) FlareMessageSurface.BareMedia else FlareMessageSurface.Bubble
    return default ?: FlareMessageSurface.Bubble
}

/**
 * A kit content's type in the spec vocabulary, with its subtype: the kit's own classes by kind, and a
 * [FlareGenericContent] by its wire name (`rich_text`, `image_group`, `link_card`, `mini_program`, `merged_forward`…).
 * A wire type `custom.<subtype>` or `custom:<subtype>` is custom content of that subtype.
 */
fun flareMessageContentType(content: FlareMessageContent): Pair<String, String?> = when (content) {
    is FlareTextContent -> "text" to null
    is FlareRichTextContent -> "richText" to null
    is FlareImageContent -> "image" to null
    is FlareImageGroupContent -> "imageGroup" to null
    is FlareVideoContent -> "video" to null
    is FlareAudioContent -> "audio" to null
    is FlareFileContent -> "file" to null
    is FlareLocationContent -> "location" to null
    is FlareStickerContent -> "sticker" to null
    is FlareEmojiContent -> "emoji" to null
    is FlareCardContent -> "card" to null
    is FlareNotificationContent -> "notification" to null
    is FlarePlaceholderContent -> "placeholder" to null
    is FlarePollContent -> "vote" to null
    is FlareTaskContent -> "task" to null
    is FlareCalendarContent -> "schedule" to null
    is FlareMiniAppContent -> "miniProgram" to null
    is FlareAnnouncementContent -> "announcement" to null
    is FlareLinkCardContent -> "linkCard" to null
    is FlareGenericContent -> flareWireContentType(content.contentType, content.subtype)
    else -> flareWireContentType(content.type, null)
}

/** A wire content type (snake_case or camelCase, optionally `custom.<subtype>`) in the spec vocabulary. */
internal fun flareWireContentType(wire: String, subtype: String?): Pair<String, String?> {
    for (separator in listOf(".", ":")) {
        val prefix = "custom$separator"
        if (wire.startsWith(prefix) && wire.length > prefix.length) return "custom" to (subtype ?: wire.removePrefix(prefix))
    }
    val type = when (wire) {
        "rich_text" -> "richText"
        "image_group" -> "imageGroup"
        "link_card" -> "linkCard"
        "mini_program" -> "miniProgram"
        "merged_forward", "merge_forward", "mergedForward" -> "forward"
        "contact", "business_card" -> "card"
        "poll" -> "vote"
        "calendar" -> "schedule"
        else -> wire
    }
    return type to subtype
}

/**
 * The registration that applies to a content: `contentType:subtype` first, then the content's own key (what its
 * builder is registered under), then the spec content type.
 */
internal fun flareRegisteredSurface(
    surfaces: Map<String, FlareMessageSurface>,
    contentKey: String,
    contentType: String,
    subtype: String?,
): FlareMessageSurface? {
    if (surfaces.isEmpty()) return null
    if (subtype != null) surfaces["$contentType:$subtype"]?.let { return it }
    return surfaces[contentKey] ?: surfaces[contentType]
}

/**
 * The surface of [message]: its content's type, the host's [surfaces] registration, the quote, the recall and deletion
 * state, and whether a text is a lone emoji ([isKnownPackKey] answers for `[key]` pack tokens).
 */
fun flareMessageSurface(
    message: FlareMessageData,
    surfaces: Map<String, FlareMessageSurface> = emptyMap(),
    isKnownPackKey: (String) -> Boolean = { false },
): FlareMessageSurface {
    if (message.isSystem) return FlareMessageSurface.Centered
    val (type, subtype) = flareMessageContentType(message.content)
    val text = message.content as? FlareTextContent
    return flareMessageSurface(
        FlareMessageSurfaceInput(
            contentType = type,
            subtype = subtype,
            registered = flareRegisteredSurface(surfaces, message.content.type, type, subtype),
            loneEmoji = text != null && flareIsLoneEmojiText(text.text, text.mentions, isKnownPackKey),
            hasQuote = message.replyTo != null,
            hasCaption = message.content is FlareVideoContent && message.content.mediaCaption != null,
            recalled = message.isRecalled,
            deleted = message.isDeleted,
        ),
    )
}

// ── lone emoji ──────────────────────────────────────────────────────────────

private val loneBracketKey = Regex("^\\[([a-z][a-z0-9_]*)]$")

/**
 * A text that stands as one emoji: a single emoji pack token ([isKnownPackKey]) or a single emoji, without mentions.
 * Such a text is drawn large without a bubble (bareMedia).
 */
internal fun flareIsLoneEmojiText(text: String, mentions: List<FlareTextMentionSpan>, isKnownPackKey: (String) -> Boolean): Boolean {
    if (mentions.isNotEmpty()) return false
    val trimmed = text.trim()
    if (trimmed.isEmpty()) return false
    loneBracketKey.matchEntire(trimmed)?.let { return isKnownPackKey(it.groupValues[1]) }
    return flareIsSingleEmoji(trimmed)
}

/** Whether [cp] starts an emoji (Extended_Pictographic, as far as a table without ICU can tell). */
private fun isEmojiBase(cp: Int): Boolean =
    cp in 0x1F000..0x1FAFF || cp in 0x2600..0x27BF || cp in 0x2300..0x23FF || cp in 0x2B00..0x2BFF ||
        cp in 0x2190..0x21FF || cp in 0x25A0..0x25FF || cp in 0x2934..0x2935 ||
        cp == 0x00A9 || cp == 0x00AE || cp == 0x203C || cp == 0x2049 || cp == 0x2122 || cp == 0x2139 ||
        cp == 0x24C2 || cp == 0x3030 || cp == 0x303D || cp == 0x3297 || cp == 0x3299

/**
 * One emoji cluster: a pictograph with its variation selector, skin tone and tags, joined pictographs (ZWJ
 * sequences), a flag (two regional indicators) or a keycap.
 */
internal fun flareIsSingleEmoji(text: String): Boolean {
    var clusters = 0
    var joining = false
    var regional = 0
    var keycapBase = false
    var i = 0
    while (i < text.length) {
        val cp = text.codePointAt(i)
        i += Character.charCount(cp)
        when {
            cp == 0x200D -> { if (clusters == 0) return false; joining = true; continue }
            cp == 0xFE0F || cp == 0xFE0E || cp in 0x1F3FB..0x1F3FF || cp in 0xE0020..0xE007F -> { if (clusters == 0) return false; continue }
            cp == 0x20E3 -> { if (!keycapBase) return false; keycapBase = false; continue }
            cp in 0x1F1E6..0x1F1FF -> {
                regional++
                if (regional % 2 == 0) continue
                if (!joining) clusters++
            }
            cp in '0'.code..'9'.code || cp == '#'.code || cp == '*'.code -> {
                if (clusters > 0 || joining) return false
                clusters++
                keycapBase = true
            }
            isEmojiBase(cp) -> if (!joining) clusters++
            else -> return false
        }
        joining = false
        if (clusters > 1) return false
    }
    return clusters == 1 && !keycapBase
}

// ── meta placement ──────────────────────────────────────────────────────────

/** The colour family of the meta: the outgoing bubble's foreground, or the default palette. */
enum class FlareMessageMetaTone { Default, OnOutgoing }

/**
 * Where the meta of a row sits (spec/message-meta-placement-vectors.json `rules.placement`): a text bubble inline after
 * its last line, audio, bare media and cards below the surface, other bubbles in a footer, centred rows nowhere.
 */
fun flareMessageMetaPlacement(surface: FlareMessageSurface, contentType: String): FlareMessageMetaPlacement = when (surface) {
    FlareMessageSurface.Bubble -> when (contentType) {
        "text" -> FlareMessageMetaPlacement.Inline
        "audio" -> FlareMessageMetaPlacement.Below
        else -> FlareMessageMetaPlacement.BubbleFooter
    }
    FlareMessageSurface.BareMedia, FlareMessageSurface.Card -> FlareMessageMetaPlacement.Below
    FlareMessageSurface.Centered -> FlareMessageMetaPlacement.None
}

/**
 * How a bubble surface is painted (spec/message-surface-vectors.json `palette`): the incoming or outgoing palette by side,
 * and the failure surface for a failed outgoing message.
 */
enum class FlareMessageBubbleTone(val wire: String) {
    Incoming("incoming"), Outgoing("outgoing"), Failed("failed");
}

/** The tone of a bubble: [FlareMessageBubbleTone.Failed] only for an outgoing message that failed. */
fun flareMessageBubbleTone(self: Boolean, status: FlareMessageDeliveryStatus?): FlareMessageBubbleTone = when {
    !self -> FlareMessageBubbleTone.Incoming
    status == FlareMessageDeliveryStatus.Failed -> FlareMessageBubbleTone.Failed
    else -> FlareMessageBubbleTone.Outgoing
}

/** A bubble's fill, the foreground of its body, and its edge, which only the failure surface has. */
data class FlareMessageBubblePalette(val background: Color, val foreground: Color, val edge: Color?)

/** [tone] in [colors]: the message.incoming, message.outgoing or message.failed tokens. */
fun flareMessageBubblePalette(tone: FlareMessageBubbleTone, colors: FlareColors): FlareMessageBubblePalette = when (tone) {
    FlareMessageBubbleTone.Incoming -> FlareMessageBubblePalette(colors.messageIncomingBackground, colors.messageIncomingForeground, null)
    FlareMessageBubbleTone.Outgoing -> FlareMessageBubblePalette(colors.messageOutgoingBackground, colors.messageOutgoingForeground, null)
    FlareMessageBubbleTone.Failed ->
        FlareMessageBubblePalette(colors.messageFailedBackground, colors.messageFailedForeground, colors.messageFailedBorder)
}

/** The outgoing palette only inside an outgoing bubble that has not failed; everything else is the default palette. */
fun flareMessageMetaTone(placement: FlareMessageMetaPlacement, self: Boolean, status: FlareMessageDeliveryStatus): FlareMessageMetaTone =
    if (self && status != FlareMessageDeliveryStatus.Failed &&
        (placement == FlareMessageMetaPlacement.Inline || placement == FlareMessageMetaPlacement.BubbleFooter)
    ) FlareMessageMetaTone.OnOutgoing else FlareMessageMetaTone.Default

// ── receipt ─────────────────────────────────────────────────────────────────

/** The marks in spec/message-receipt-vectors.json. Failed belongs outside the message. */
enum class FlareMessageReceiptMark(val wire: String) {
    Dots("dots"), Clock("clock"), Check("check"), DoubleCheck("doubleCheck"), Failed("failed"), Ring("ring"),
}

/** A validated group receipt. Both the sector and its accessible name come from the same snapshot. */
class FlareMessageReadRing internal constructor(private val summary: FlareMessageReadSummary) {
    enum class State { None, Partial, All }

    val state = when {
        summary.readCount == 0 -> State.None
        summary.unreadCount == 0 -> State.All
        else -> State.Partial
    }
    val fraction: Float = summary.readCount.toFloat() / summary.total

    fun label(strings: FlareStrings): String = if (state == State.All) strings.messageReadSummaryAllRead
        else strings.messageReadRing
            .replace("{read}", summary.readCount.toString())
            .replace("{unread}", summary.unreadCount.toString())

    fun buttonLabel(strings: FlareStrings, locale: Locale): String =
        label(strings) + receiptSeparator(locale) + strings.messageReadRingOpen
}

private fun receiptSeparator(locale: Locale) = if (locale.language == "zh") "，" else ", "

/** No mark for an incoming message. Only a validated [ring] can open the group read list. */
class FlareMessageReceiptPresentation internal constructor(
    val mark: FlareMessageReceiptMark?,
    val ring: FlareMessageReadRing? = null,
) {
    /** A timeline row reserves the failure for its external retry control. */
    internal val metaMark: FlareMessageReceiptMark? get() = mark?.takeUnless { it == FlareMessageReceiptMark.Failed }

    fun label(strings: FlareStrings, resendDisabledReason: String? = null): String = when (mark) {
        null -> ""
        FlareMessageReceiptMark.Dots -> strings.messagePending
        FlareMessageReceiptMark.Clock -> strings.messageSending
        FlareMessageReceiptMark.Check -> strings.messageSent
        FlareMessageReceiptMark.DoubleCheck -> strings.messagePeerRead
        FlareMessageReceiptMark.Failed -> resendDisabledReason ?: strings.messageSendFailedRetry
        FlareMessageReceiptMark.Ring -> requireNotNull(ring).label(strings)
    }
}

/** A group without a usable summary cannot assert a peer read, even with a read status. */
fun flareMessageReceiptPresentation(
    conversationKind: FlareConversationKind,
    self: Boolean,
    status: FlareMessageDeliveryStatus,
    readSummary: FlareMessageReadSummary?,
): FlareMessageReceiptPresentation {
    if (!self) return FlareMessageReceiptPresentation(null)
    val group = conversationKind == FlareConversationKind.Group
    val mark = when (status) {
        FlareMessageDeliveryStatus.Pending -> FlareMessageReceiptMark.Dots
        FlareMessageDeliveryStatus.Sending -> FlareMessageReceiptMark.Clock
        FlareMessageDeliveryStatus.Failed -> FlareMessageReceiptMark.Failed
        FlareMessageDeliveryStatus.Sent, FlareMessageDeliveryStatus.Read -> when {
            group && readSummary?.valid == true -> return FlareMessageReceiptPresentation(
                FlareMessageReceiptMark.Ring, FlareMessageReadRing(readSummary),
            )
            !group && status == FlareMessageDeliveryStatus.Read -> FlareMessageReceiptMark.DoubleCheck
            else -> FlareMessageReceiptMark.Check
        }
    }
    return FlareMessageReceiptPresentation(mark)
}

/** One spoken name per message, using the same presentation as the visible mark. */
fun flareMessageAccessibilityLabel(
    sender: String,
    preview: String,
    time: String,
    self: Boolean,
    status: FlareMessageDeliveryStatus,
    strings: FlareStrings,
    locale: Locale,
    conversationKind: FlareConversationKind = FlareConversationKind.Single,
    readSummary: FlareMessageReadSummary? = null,
    resendDisabledReason: String? = null,
): String {
    val receipt = flareMessageReceiptPresentation(conversationKind, self, status, readSummary)
    return listOf(sender, preview, time, receipt.label(strings, resendDisabledReason))
        .map { it.trim() }.filter { it.isNotEmpty() }.joinToString(receiptSeparator(locale))
}
