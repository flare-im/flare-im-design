package com.flare.im.ui

import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.material3.HorizontalDivider
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.roundToIntRect
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * The icon keys of the composer's tool row, in order: registry glyph, the name TalkBack reads, and
 * whether each is enabled. Rich text is a toggle that is checked while rich mode is on; more opens and
 * closes the action panel and draws `close` while the panel is open. The send key follows them.
 * [capabilities] leaves out each key the host does not offer ([FlareComposerCapabilities.availableToolIds];
 * the more key is the `attachments` tool).
 */
internal fun composerToolKeys(
    strings: FlareStrings,
    disabled: Boolean,
    canEmoji: Boolean,
    canVoice: Boolean,
    canImage: Boolean,
    canMore: Boolean,
    richMode: Boolean,
    panelOpen: Boolean?,
    /** Null where the host owns the panel: the key is then a plain button with no state to report. */
    emojiOpen: Boolean? = null,
    capabilities: FlareComposerCapabilities = FlareComposerCapabilities(),
    mentionOpen: Boolean? = null,
    editing: Boolean = false,
    sendBlocked: Boolean = false,
): List<FlareIconControlSpec> = buildList {
    val allows = capabilities::allowsTool
    if (allows("emoji")) add(FlareIconControlSpec("emoji", "emoji", strings.composerEmoji, !disabled && canEmoji, checked = emojiOpen))
    if (allows("mention")) add(FlareIconControlSpec("mention", "mention", strings.composerMention, !disabled, checked = mentionOpen))
    if (canVoice && allows("voice")) add(FlareIconControlSpec("voice", "mic", strings.composerVoice, !disabled))
    if (allows("image")) add(FlareIconControlSpec("image", "image", strings.actionImage, !disabled && canImage && !sendBlocked))
    if (!editing && allows("richText")) add(FlareIconControlSpec("richText", "rich-text", strings.composerRichText, !disabled, checked = richMode))
    // "+" with nothing to open or attach is hidden, not drawn disabled.
    if (allows("attachments") && canMore) add(FlareIconControlSpec(
        "more", if (panelOpen == true) "close" else "add", strings.composerMore,
        !disabled && (panelOpen != null || !sendBlocked), checked = panelOpen,
    ))
}

/**
 * Whether a "+" tile opens the composer's own recorder: the voice tile does whenever the voice key could, so both reach
 * the same recorder (as on Flutter) and a host never has to recreate the composer's voice mode. The host still gets the
 * recording through `onVoiceSend`; without a recorder the tile goes to the host's `onAction`.
 */
internal fun composerPanelTileOpensRecorder(action: FlareComposerAction, offersVoice: Boolean): Boolean =
    action.id == "voice" && offersVoice

/** The key beside the text field that grows the input and shrinks it back, named for what it does next. */
internal fun composerExpandKey(strings: FlareStrings, disabled: Boolean, expanded: Boolean): FlareIconControlSpec =
    if (expanded) FlareIconControlSpec("expand", "collapse", strings.composerCollapseInput, !disabled)
    else FlareIconControlSpec("expand", "expand", strings.composerExpandInput, !disabled)

/**
 * A quoted message: the reply strip above the composer input, and the quote at the top
 * of a replying message's bubble. [messageId] is the quoted message's **core id** — the id the core knows
 * it by, which a host has for every quote it maps, loaded original or not. Set it to make the bubble quote
 * locate the original: the list matches it against both ids of each row ([FlareMessageData.id] and
 * [FlareMessageData.serverId]), so a host never converts it to a row id.
 */
data class FlareReplyTarget(
    val senderName: String,
    val summary: String,
    val messageId: String? = null,
    /** The quoted message's sender id: with no name, the quote reads 「用户 9876」 by its tail ([flareQuoteSenderText]). */
    val senderId: String? = null,
    /** The core's projected name for the quoted message's sender; written before [senderName] when given. */
    val sender: FlareDisplayName? = null,
)

/**
 * The message input — plain or rich text, attach, emoji, send, optional reply
 * strip. Spec: Composer/Composer (`Composer`). Send is optimistic: [onSend]
 * fires immediately; the host owns local echo and persistence.
 *
 * A non-null [value] makes the text controlled — a draft the host keeps, e.g. per
 * conversation: the field shows [value] and every edit, including the clear after a
 * send, arrives through [onValueChange]. With a null [value] the composer keeps its
 * own text per [conversationKey] and [onValueChange] only observes it.
 *
 * Phones replace the keyboard with the panel below the tools. On wider windows the emoji and
 * action panels open above their triggers in a kit overlay, leaving the message viewport intact.
 * Picking a mention or choosing a reply returns focus to the editor.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun Composer(
    modifier: Modifier = Modifier,
    value: String? = null,
    onValueChange: ((String) -> Unit)? = null,
    /**
     * Every edit the person makes to the text — not the clear after a send, and not a text the host sets.
     * Hosts drive the typing signal ([FlareTypingSignal]) from this, never from [onValueChange], which also
     * reports the composer's own clear.
     */
    onUserInput: ((String) -> Unit)? = null,
    rich: Boolean = false,
    placeholder: String? = null,
    disabled: Boolean = false,
    replyTo: FlareReplyTarget? = null,
    /** Prefix on the reply strip above the input, e.g. "Reply Ivy". */
    replyLabel: String? = null,
    maxLength: Int? = null,
    /** Optional brand accent for the active send button (e.g. a gradient). Defaults to `primary`. */
    sendAccent: androidx.compose.ui.graphics.Brush? = null,
    onSend: ((String) -> Unit)? = null,
    onAttach: (() -> Unit)? = null,
    onImage: (() -> Unit)? = null,
    onSendRich: ((String) -> Unit)? = null,
    onEmoji: (() -> Unit)? = null,
    /** A sticker the person picked in the composer's own panel (FR-097): the host sends it. */
    onSendSticker: ((packageId: String, stickerId: String) -> Unit)? = null,
    onCancelReply: (() -> Unit)? = null,
    actions: List<FlareComposerAction>? = null,
    capabilities: FlareComposerCapabilities = FlareComposerCapabilities(),
    onAction: ((FlareComposerAction) -> Unit)? = null,
    enableVoice: Boolean = false,
    conversationKey: String = "",
    onVoiceSend: (suspend (String, Int) -> Boolean)? = null,
    /** Hold-to-talk labels — forwarded to [FlareVoiceHoldButton] so hosts can localize them. */
    voiceLabel: String? = null,
    voiceRecordingLabel: String? = null,
    voiceCancelLabel: String? = null,
    onVoiceStart: (() -> Unit)? = null,
    onVoiceEnd: (() -> Unit)? = null,
    onVoiceCancel: (() -> Unit)? = null,
    /**
     * Members to mention. Typing "@" at the start of a word or tapping the mention key opens a
     * [MentionPicker] in the phone's emoji slot or a wide-screen popup. A pick replaces that token or writes
     * "@name " at the end of the draft when the mention key opened the picker.
     */
    mentionCandidates: List<MentionCandidate> = emptyList(),
    /** The picker offers everyone first (a group where the viewer may mention all members). */
    mentionEveryone: Boolean = false,
    /**
     * Editing one of the user's messages (Vue `editing`): an edit strip stands where the reply strip would and reads
     * the original [editPreview] if supplied. A controlled edit keeps its text until its host changes it. [onClearEdit]
     * is the strip's ×. The host routes the send to its edit.
     */
    editing: Boolean = false,
    editPreview: String? = null,
    onClearEdit: (() -> Unit)? = null,
    /** Offline: keep editing and local recording available, explain why sends and attachment actions must wait. */
    sendBlocked: Boolean = false,
    /** Why the composer is read-only, in a warning line above the input (Vue `statusHint`). */
    statusHint: String? = null,
    /** The "+" panel opened: a host reads its menu again (Vue reads the composer menu as the panel opens). */
    onActionsOpen: (() -> Unit)? = null,
    /** The "+" panel's plugin items are still being read: skeleton tiles hold their places (4.1). */
    actionsLoading: Boolean = false,
    /** Snapshotted on open. Each complete insertion is reported to the same account. */
    emojiRecents: FlareEmojiRecents? = null,
    /** The conversation's list, so recording and preview are exclusive with message playback. */
    messageListState: FlareMessageListState? = null,
    /** Native mobile hosts keep the paged panels inline even on wide screens. */
    panelFormFactor: FlareComposerPanelFormFactor? = null,
    controller: FlareComposerController? = null,
    /** Invoked only on an explicit Paste, leaving text-only clipboards to EditText. */
    onPasteImage: ((android.net.Uri) -> Unit)? = null,
    onBurnAfterRead: (() -> Unit)? = null,
) {
    val strings = flareStrings()
    val compact = flareCompactOverlays()
    val inline = panelFormFactor?.let { it == FlareComposerPanelFormFactor.Mobile } ?: compact
    val panels = remember(conversationKey) { ComposerPanels() }
    val draft = remember(conversationKey, controller) { ComposerDraft(controller) }
    val text = value ?: draft.local
    androidx.compose.runtime.SideEffect { controller?.change(text) }
    fun update(next: String, user: Boolean = true, start: Int? = null, end: Int? = null, focus: Boolean = false) {
        controller?.change(next)
        draft.replacement = start?.let { ComposerReplacement(next, it, end ?: it, focus) }
        if (value == null) draft.local = next
        onValueChange?.invoke(next)
        if (user) onUserInput?.invoke(next)
    }

    val disabledReason = composerSendDisabledReason(disabled, statusHint, sendBlocked, strings)
    val choices = if (actions != null && onBurnAfterRead != null && !editing && !sendBlocked) {
        actions + FlareComposerAction("burnAfterRead", strings.messageBurnText, "clock")
    } else actions
    val resolved = resolveComposerActions(defaultComposerActions(), capabilities, choices).withComposerRestriction(disabledReason)
    val latestActions by rememberUpdatedState(resolved)
    val blocked by rememberUpdatedState(disabled || sendBlocked)
    val hasActions = onAction != null && resolved.isNotEmpty()
    val allows = capabilities::allowsTool
    val offersVoice = !editing && enableVoice && onVoiceSend != null && allows("voice")
    val hasMentions = mentionCandidates.isNotEmpty() || mentionEveryone
    var voiceMode by remember(conversationKey, offersVoice) { mutableStateOf(false) }
    var expanded by remember(conversationKey) { mutableStateOf(false) }
    // A plain-text edit overlays the draft. Its lifetime must not reset the draft's format.
    var richDraft by remember(conversationKey) { mutableStateOf(rich) }
    val richMode = !editing && allows("richText") && richDraft
    val shown = panels.visible(
        disabled, allows("emoji") && onEmoji == null, allows("attachments") && hasActions,
        allows("mention") && hasMentions, text,
    )
    val canSend = text.isNotBlank() && !disabled && !sendBlocked && (onSend != null || onSendRich != null)
    fun send() {
        if (!canSend || blocked) return
        if (richMode && onSendRich != null) onSendRich(text.trim()) else onSend?.invoke(text.trim())
        if (panels.active is ComposerPanel.Mention) panels.active = null
        // A controlled edit stays visible until its host confirms the save.
        if (!editing || value == null) update("", user = false)
    }
    val keys = composerToolKeys(
        strings, disabled, canEmoji = true, canVoice = offersVoice, editing = editing, sendBlocked = sendBlocked,
        canImage = onImage != null || onAttach != null, canMore = hasActions || onAttach != null,
        richMode = richMode, panelOpen = if (hasActions) shown == ComposerPanel.More else null,
        emojiOpen = if (onEmoji == null) shown is ComposerPanel.Emoji else null,
        capabilities = capabilities, mentionOpen = if (hasMentions) shown is ComposerPanel.Mention else null,
    )

    Column(
        modifier.fillMaxWidth().composerSurface(draft.metrics)
            .onGloballyPositioned { panels.bounds = it.boundsInWindow().roundToIntRect() }
            .padding(top = 1.dp),
    ) {
        val hint = if (voiceMode) null else disabledReason ?: statusHint
        ComposerContext(compact, hint, editing, editPreview?.trim()?.ifEmpty { null } ?: text, onClearEdit, replyTo, replyLabel, onCancelReply)
        if (voiceMode && offersVoice) {
            Box(if (compact) Modifier.padding(start = FlareSizes.spacingSm, end = FlareSizes.spacingSm, top = FlareSizes.spacingXs) else Modifier) {
                InlineVoiceComposer(
                    conversationKey, disabled, onKeyboard = { voiceMode = false }, onSend = onVoiceSend,
                    autoSendAtLimit = true, sendBlocked = sendBlocked, messageListState = messageListState,
                )
            }
            return@Column
        }
        if (richMode) ComposerFormatting(
            compact, disabled, text, draft.selection, maxLength, allows("image"), onImage, disabledReason,
        ) { next, start, end ->
            update(next, start = start, end = end)
        }
        ComposerInputLayout(
            compact, draft.metrics, '\n' in text || '\r' in text,
            editor = {
                val hint = placeholder ?: if (editing) strings.composerEditingPlaceholder else strings.composerPlaceholder
                ComposerEditor(
                    draft, text, hint, disabled, expanded, if (editing) editPreview.orEmpty() else null,
                    replyKey = replyTo?.messageId.orEmpty().takeIf { !editing && replyTo != null },
                    onPasteImage = onPasteImage.takeIf { !disabled && !editing && !sendBlocked && allows("image") },
                    onSubmit = ::send, onFocus = { panels.active = null },
                ) {
                    val next = composerTextWithinLimit(it, maxLength)
                    update(next)
                    if (hasMentions && !richMode && allows("mention")) panels.typedMention(text, next)
                }
            },
            expand = { ComposerTool(composerExpandKey(strings, disabled, expanded), compact) { expanded = !expanded } },
            tools = {
                ComposerTools(
                    compact, inline, panels, keys, emojiRecents?.keys.orEmpty(), onEmoji, onImage, onAttach, onActionsOpen,
                    onVoice = { expanded = false; voiceMode = true }, onRichText = { richDraft = !richDraft },
                    onTypeAt = {
                        val next = composerTextWithinLimit(text + "@", maxLength)
                        update(next, start = next.length, focus = true)
                    },
                    canSend = canSend, editing = editing, disabledReason = disabledReason, onSend = ::send,
                )
            },
        )
        ComposerPanelHost(
            panels, shown, shown?.docked(compact, inline) == true, resolved, actionsLoading,
            onAction = { action ->
                if (blocked || !allows("attachments") || !action.enabled || action !in latestActions) return@ComposerPanelHost
                panels.active = null
                if (action.id == "burnAfterRead" && onBurnAfterRead != null) {
                    onBurnAfterRead()
                } else if (composerPanelTileOpensRecorder(action, offersVoice)) {
                    voiceMode = true
                    expanded = false
                } else onAction?.invoke(action)
            },
            insertEmoji = { key ->
                composerEmojiEdit(text, draft.selection, key, maxLength)?.let { edit ->
                    update(edit.text, start = edit.selectionStart)
                    emojiRecents?.onUse?.invoke(key)
                }
            },
            sendSticker = composerStickerSender(disabled, sendBlocked, onSendSticker),
            disabledReason = disabledReason,
            text = text, maxLength = maxLength, candidates = mentionCandidates, everyone = mentionEveryone,
            onMention = { next, caret, everyone ->
                update(next, start = caret, focus = true)
                if (everyone) controller?.pickedEveryone("@${strings.everyone} ", caret)
            },
        )
    }
}

@Composable
private fun Modifier.composerSurface(metrics: ComposerEditorMetrics): Modifier {
    val colors = flareColors()
    val focus = metrics.focus
    val edge = composerEdge(focus, colors)
    val stroke = with(LocalDensity.current) { edge.width.toPx() }
    val y = stroke / 2
    val surface = background(colors.bgPrimary)
    return if (focus == ComposerFocus.None) {
        surface.drawBehind { drawLine(colors.borderPrimary, Offset(0f, y), Offset(size.width, y), stroke) }
    } else {
        surface.drawBehind { drawRect(edge.color, size = Size(size.width, stroke)) }
    }
}

private class ComposerDraft(val controller: FlareComposerController?) {
    val metrics = ComposerEditorMetrics()
    var local by mutableStateOf("")
    var replacement by mutableStateOf(controller?.selection?.let { ComposerReplacement(it.text, it.start, it.end) })
    var selection by mutableStateOf(0 to 0)
}

@Composable
private fun ComposerEditor(
    draft: ComposerDraft,
    text: String,
    placeholder: String,
    disabled: Boolean,
    expanded: Boolean,
    editPreview: String?,
    replyKey: String?,
    onPasteImage: ((android.net.Uri) -> Unit)?,
    onSubmit: () -> Unit,
    onFocus: () -> Unit,
    onEdit: (String) -> Unit,
) {
    val colors = flareColors()
    val edit = draft.replacement?.takeIf { it.text == text }
    FlareComposerEmojiEditText(
        value = text, onValueChange = onEdit, enabled = !disabled,
        placeholder = placeholder, onFocus = onFocus, expanded = expanded,
        textColor = colors.textPrimary, hintColor = colors.textSecondary,
        fontWeight = FontWeight.Normal, fontStyle = FontStyle.Normal, textDecoration = TextDecoration.None,
        replacement = edit, onSubmit = onSubmit, editPreview = editPreview, replyKey = replyKey,
        onPasteImage = onPasteImage,
        onSelectionChange = { a, b ->
            if (a >= 0 && b >= 0) {
                draft.selection = minOf(a, b) to maxOf(a, b)
                draft.controller?.let { it.selection = it.selection.copy(start = a, end = b) }
            }
        },
        metrics = draft.metrics, modifier = Modifier.fillMaxWidth(),
    )
}

@Composable
private fun ComposerContext(
    compact: Boolean,
    statusHint: String?,
    editing: Boolean,
    text: String,
    onClearEdit: (() -> Unit)?,
    replyTo: FlareReplyTarget?,
    replyLabel: String?,
    onCancelReply: (() -> Unit)?,
) {
    val strings = flareStrings()
    val colors = flareColors()
    statusHint?.takeIf { it.isNotBlank() }?.let { hint ->
        Row(
            Modifier.fillMaxWidth().heightIn(min = FlareSizes.controlHeightSm + FlareSizes.spacingXs)
                .padding(horizontal = if (compact) FlareSizes.spacingLg else FlareSizes.spacingSm, vertical = FlareSizes.spacingXs),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(FlareSizes.spacingSm).clip(RoundedCornerShape(FlareSizes.radiusFull)).background(colors.warning))
            Spacer(Modifier.width(FlareSizes.spacingSm))
            Text(
                hint, color = colors.warningText, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.SemiBold,
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
            )
        }
        HorizontalDivider(color = colors.borderPrimary)
    }
    if (editing) ReplyStrip(strings.composerEditingMessage, text, strings.composerCancelEdit, colors, onClearEdit, compact)
    else replyTo?.let {
        val label = replyLabel ?: strings.composerReply
        ReplyStrip("$label ${flareQuoteSenderText(it, strings)}", it.summary, strings.cancelReply, colors, onCancelReply, compact)
    }
}

/** The untouched parts of the draft anchor the query and prevent replacing unrelated text. */
internal data class ComposerMentionTrigger(val prefix: String, val suffix: String) {
    val start: Int get() = prefix.length - 1

    fun query(text: String): String? {
        val end = text.length - suffix.length
        if (end < prefix.length || !text.startsWith(prefix) || !text.endsWith(suffix)) return null
        return text.substring(prefix.length, end).takeIf { it.length <= 40 && '\n' !in it && '\r' !in it }
    }
}

/** A format key's edit (Vue `useMarkdownShortcuts`): the new text and the range left selected. */
internal data class ComposerMarkdownEdit(val text: String, val selectionStart: Int, val selectionEnd: Int)

/** [before] and [after] around the selection [start]..[end] of [text], or around [sample] when nothing is selected; the selection (or sample) stays selected. */
internal fun composerWrapSelection(text: String, start: Int, end: Int, before: String, after: String, sample: String): ComposerMarkdownEdit {
    val s = start.coerceIn(0, text.length)
    val e = end.coerceIn(s, text.length)
    val selected = text.substring(s, e).ifEmpty { sample }
    val at = s + before.length
    return ComposerMarkdownEdit(text.substring(0, s) + before + selected + after + text.substring(e), at, at + selected.length)
}

/** [marker] at the start of the line the selection starts on; the selection moves with it. */
internal fun composerPrefixLine(text: String, start: Int, end: Int, marker: String): ComposerMarkdownEdit {
    val s = start.coerceIn(0, text.length)
    val e = end.coerceIn(s, text.length)
    val lineStart = text.lastIndexOf('\n', maxOf(0, s - 1)) + 1
    return ComposerMarkdownEdit(text.substring(0, lineStart) + marker + text.substring(lineStart), s + marker.length, e + marker.length)
}

/** [insertion] in place of the selection, the caret after it. */
internal fun composerInsertAtSelection(text: String, start: Int, end: Int, insertion: String): ComposerMarkdownEdit {
    val s = start.coerceIn(0, text.length)
    val e = end.coerceIn(s, text.length)
    return ComposerMarkdownEdit(text.replaceRange(s, e, insertion), s + insertion.length, s + insertion.length)
}

/**
 * Where the user just typed "@" at the start of a word, as a pure one-character insertion from [previous] to
 * [next] (a keystroke or a commit); null otherwise. An "@" inside a word, such as an email address, is plain text.
 */
internal fun composerTypedMentionAt(previous: String, next: String): Int? {
    if (next.length != previous.length + 1) return null
    var at = 0
    while (at < previous.length && next[at] == previous[at]) at++
    if (next[at] != '@' || next.regionMatches(at + 1, previous, at, previous.length - at).not()) return null
    return at.takeIf { it == 0 || next[it - 1].isWhitespace() }
}

/**
 * [text] with "@[name] " written for a pick: in place of the token typed at [typedAt] when it is still there,
 * otherwise at the end (after a space when the text does not end in one).
 */
internal fun composerTextWithMention(text: String, name: String, typedAt: Int?, queryLength: Int = 0): String {
    val mention = "@$name "
    if (typedAt != null && text.getOrNull(typedAt) == '@') {
        val end = typedAt + 1 + queryLength
        if (end in (typedAt + 1)..text.length) return text.replaceRange(typedAt, end, mention)
    }
    val separator = if (text.isEmpty() || text.last().isWhitespace()) "" else " "
    return text + separator + mention
}

/** The strip above the input: [heading] (回复 + who, or 编辑消息) over [summary], and its × named [cancelLabel]. */
@Composable
internal fun ReplyStrip(
    heading: String,
    summary: String,
    cancelLabel: String,
    colors: FlareColors,
    onCancel: (() -> Unit)?,
    band: Boolean = false,
) {
    val shape = RoundedCornerShape(FlareSizes.radiusMd)
    val inset = if (band) FlareSizes.spacingLg else FlareSizes.spacingSm
    Row(
        Modifier.fillMaxWidth().height(IntrinsicSize.Min)
            .then(if (band) Modifier else Modifier.padding(bottom = FlareSizes.spacingSm).clip(shape))
            .background(colors.messageReplyBackground),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.width(3.dp).fillMaxHeight().background(colors.messageReplyBorder))
        Column(Modifier.weight(1f).padding(start = inset)) {
            Text(heading, color = colors.primaryText, fontSize = FlareSizes.fontSizeXs, fontWeight = FontWeight.SemiBold)
            Text(summary, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        FlareIconControl(label = cancelLabel, onClick = onCancel, minSize = FlareSizes.touchTargetMin) {
            FlareIcon("close", size = 18.dp, tint = colors.textTertiary)
        }
    }
    if (band) HorizontalDivider(color = colors.borderPrimary)
}
