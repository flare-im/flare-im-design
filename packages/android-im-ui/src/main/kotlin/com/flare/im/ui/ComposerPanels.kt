package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.HorizontalDivider
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntRect

internal sealed interface ComposerPanel {
    /** Capture once on open, including when the host publishes a new history on every insertion. */
    class Emoji(keys: List<String>) : ComposerPanel {
        val recent = keys.toList()
    }

    data object More : ComposerPanel
    /** A null trigger means the mention key opened the picker. */
    data class Mention(val trigger: ComposerMentionTrigger?) : ComposerPanel

    // The host's paged-panel override only applies to emoji and attachments.
    fun docked(compact: Boolean, pagedInline: Boolean): Boolean = if (this is Mention) compact else pagedInline
}

internal class ComposerPanels {
    var bounds by mutableStateOf(IntRect.Zero)
    val emoji = ComposerPanelAnchor()
    val mention = ComposerPanelAnchor()
    val more = ComposerPanelAnchor()
    var active by mutableStateOf<ComposerPanel?>(null)
    private var restore by mutableStateOf<ComposerPanelAnchor?>(null)

    fun typedMention(previous: String, next: String) {
        val at = composerTypedMentionAt(previous, next) ?: return
        active = ComposerPanel.Mention(ComposerMentionTrigger(next.take(at + 1), next.drop(at + 1)))
    }

    fun dismiss() {
        restore = when (active) {
            is ComposerPanel.Emoji -> emoji
            is ComposerPanel.Mention -> mention
            ComposerPanel.More -> more
            null -> null
        }
        active = null
    }

    @Composable
    fun visible(
        disabled: Boolean,
        offersEmoji: Boolean,
        offersMore: Boolean,
        offersMentions: Boolean,
        text: String,
    ): ComposerPanel? {
        val shown = active?.takeIf { panel ->
            !disabled && when (panel) {
                is ComposerPanel.Emoji -> offersEmoji
                ComposerPanel.More -> offersMore
                is ComposerPanel.Mention -> offersMentions && (panel.trigger == null || panel.trigger.query(text) != null)
            }
        }
        LaunchedEffect(active, shown, restore) {
            if (shown == null) active = null
            val target = restore
            restore = null
            val available = when (target) {
                emoji -> offersEmoji
                mention -> offersMentions
                else -> offersMore
            }
            if (target != null && shown == null && !disabled && available) {
                target.focus.requestFocus()
            }
        }
        return shown
    }
}

/** A sticker is an immediate send, while an emoji only edits the draft. */
internal fun composerStickerSender(
    disabled: Boolean,
    sendBlocked: Boolean,
    onSend: ((String, String) -> Unit)?,
): ((String, String) -> Unit)? = onSend.takeUnless { disabled || sendBlocked }

internal fun composerEmojiEdit(text: String, selection: Pair<Int, Int>, key: String, maxLength: Int?): ComposerMarkdownEdit? {
    val edit = composerInsertAtSelection(text, selection.first, selection.second, "[$key]")
    // Preserve both the token and the rest of the draft when a complete insertion would not fit.
    return edit.takeIf { maxLength == null || it.text.length <= maxLength }
}

@Composable
internal fun ComposerPanelHost(
    panels: ComposerPanels,
    shown: ComposerPanel?,
    inline: Boolean,
    actions: List<FlareComposerAction>,
    loading: Boolean,
    onAction: (FlareComposerAction) -> Unit,
    insertEmoji: (String) -> Unit,
    sendSticker: ((String, String) -> Unit)?,
    disabledReason: String?,
    text: String,
    maxLength: Int?,
    candidates: List<MentionCandidate>,
    everyone: Boolean,
    onMention: (text: String, caret: Int, everyone: Boolean) -> Unit,
) {
    if (shown == null) return
    FlareNativeBackEffect(enabled = inline, onBack = panels::dismiss)
    val everyoneName = flareStrings().everyone.takeIf { everyone }
    // A retained click must see the current roster, even when the popup outlives a member.
    val latestMention by rememberUpdatedState { panel: ComposerPanel.Mention, picked: MentionCandidate ->
        if (panel !== shown || panels.active !== panel) return@rememberUpdatedState
        val name = if (picked.isEveryone) everyoneName else candidates.firstOrNull { it.id == picked.id }?.name
        if (name == null) return@rememberUpdatedState
        val start = panel.trigger?.start
        val count = panel.trigger?.query(text)?.length ?: 0
        val next = composerTextWithinLimit(composerTextWithMention(text, name, start, count), maxLength)
        val caret = if (start == null) next.length else (start + name.length + 2).coerceAtMost(next.length)
        panels.active = null
        onMention(next, caret, picked.isEveryone)
    }
    val content: @Composable () -> Unit = {
        when (shown) {
            is ComposerPanel.Emoji -> FlareEmojiStickerPicker(
                onDismiss = panels::dismiss,
                recentEmojiKeys = shown.recent,
                onInsertEmoji = insertEmoji,
                onSendSticker = sendSticker,
                stickerDisabledReason = disabledReason,
            )
            ComposerPanel.More -> ComposerActionGrid(
                actions, loading = loading,
                formFactor = if (inline) FlareComposerPanelFormFactor.Mobile else FlareComposerPanelFormFactor.Desktop,
                onAction = onAction,
                onDismiss = panels::dismiss,
            )
            is ComposerPanel.Mention -> MentionPicker(
                candidates = candidates, allowEveryone = everyone, framed = !inline, docked = inline,
                onSelect = { candidate -> latestMention(shown, candidate) },
                onClose = panels::dismiss,
                editorQuery = if (inline) null else shown.trigger?.query(text),
            )
        }
    }
    if (inline && shown == ComposerPanel.More) {
        content()
    } else if (inline) {
        val colors = flareColors()
        Column(Modifier.fillMaxWidth().height(FlareSizes.componentEmojiPanelHeight).background(colors.bgPrimary)) {
            HorizontalDivider(color = colors.borderPrimary)
            content()
        }
    } else if (shown is ComposerPanel.Mention) {
        // A typed query still belongs to the editor. A modal would take its keyboard.
        val margin = with(LocalDensity.current) { FlareSizes.spacing2sm.roundToPx() }
        val label = flareStrings().composerMention
        AnchoredMenuPopup(
            position = ActionMenuPositionProvider(shadowRoom = 0, edgeMargin = margin),
            onDismiss = panels::dismiss,
            focusable = shown.trigger == null,
        ) {
            androidx.compose.foundation.layout.Box(Modifier.semantics { paneTitle = label }) { content() }
        }
    } else {
        val emoji = shown is ComposerPanel.Emoji
        val strings = flareStrings()
        ComposerPanelOverlay(
            composer = panels.bounds,
            emoji = emoji,
            label = if (emoji) strings.composerEmoji else strings.composerToolsTitle,
            onDismiss = panels::dismiss,
            content = content,
        )
    }
}
