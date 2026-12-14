package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.IntRect

internal sealed interface ComposerPanel {
    /** Capture once on open, including when the host publishes a new history on every insertion. */
    class Emoji(keys: List<String>) : ComposerPanel {
        val recent = keys.toList()
    }

    data object More : ComposerPanel
    /** A null trigger means the mention key opened the picker. */
    data class Mention(val trigger: ComposerMentionTrigger?) : ComposerPanel
}

internal class ComposerPanels {
    var bounds by mutableStateOf(IntRect.Zero)
    val emoji = ComposerPanelAnchor()
    val more = ComposerPanelAnchor()
    var active by mutableStateOf<ComposerPanel?>(null)
    private var restore by mutableStateOf<ComposerPanelAnchor?>(null)

    fun dismiss() {
        restore = when (active) {
            is ComposerPanel.Emoji -> emoji
            ComposerPanel.More -> more
            else -> null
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
            if (target != null && shown == null && !disabled && (if (target === emoji) offersEmoji else offersMore)) {
                target.focus.requestFocus()
            }
        }
        return shown
    }
}

internal fun composerEmojiEdit(text: String, selection: Pair<Int, Int>, key: String, maxLength: Int?): ComposerMarkdownEdit? {
    val edit = composerInsertAtSelection(text, selection.first, selection.second, "[$key]")
    // Preserve both the token and the rest of the draft when a complete insertion would not fit.
    return edit.takeIf { maxLength == null || it.text.length <= maxLength }
}

@Composable
internal fun ComposerPanelHost(
    panels: ComposerPanels,
    shown: ComposerPanel?,
    compact: Boolean,
    actions: List<FlareComposerAction>,
    loading: Boolean,
    onAction: (FlareComposerAction) -> Unit,
    insertEmoji: (String) -> Unit,
    sendSticker: ((String, String) -> Unit)?,
    text: String,
    candidates: List<MentionCandidate>,
    everyone: Boolean,
    onMention: (ComposerPanel.Mention, MentionCandidate) -> Unit,
) {
    if (shown == null) return
    val inline = compact || shown is ComposerPanel.Mention
    FlareNativeBackEffect(enabled = inline, onBack = panels::dismiss)
    val latestMention by rememberUpdatedState(onMention)
    val content: @Composable () -> Unit = {
        when (shown) {
            is ComposerPanel.Emoji -> FlareEmojiStickerPicker(
                onDismiss = panels::dismiss,
                recentEmojiKeys = shown.recent,
                onInsertEmoji = insertEmoji,
                onSendSticker = sendSticker,
            )
            ComposerPanel.More -> ComposerActionGrid(
                actions, loading = loading,
                formFactor = if (compact) FlareComposerPanelFormFactor.Mobile else FlareComposerPanelFormFactor.Desktop,
                onAction = onAction,
                onDismiss = panels::dismiss,
            )
            is ComposerPanel.Mention -> MentionPicker(
                candidates = candidates, allowEveryone = everyone, framed = false,
                onSelect = { candidate -> latestMention(shown, candidate) },
                onClose = { panels.active = null },
                modifier = Modifier.background(flareColors().bgPrimary),
                resultsMaxHeight = if (compact) FlareSizes.controlHeightMd * 4 else FlareSizes.touchTargetMin * 6,
                editorQuery = shown.trigger?.query(text),
            )
        }
    }
    if (inline) {
        content()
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
