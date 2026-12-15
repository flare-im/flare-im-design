package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconToggleButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.collapse
import androidx.compose.ui.semantics.expand
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

internal data class ComposerToolColors(val glyph: Color, val fill: Color)

internal fun composerToolColors(key: FlareIconControlSpec, compact: Boolean, colors: FlareColors): ComposerToolColors {
    val open = !compact && key.enabled && key.checked == true &&
        (key.id == "emoji" || key.id == "more" || key.id == "richText")
    val glyph = when {
        !key.enabled -> colors.textDisabled
        !open && ((key.checked == true && key.id != "more") || key.icon == "collapse") -> colors.primary
        else -> colors.textSecondary
    }
    return ComposerToolColors(glyph, if (open) colors.bgHover else Color.Transparent)
}

@Composable
internal fun ComposerTool(
    key: FlareIconControlSpec,
    compact: Boolean,
    modifier: Modifier = Modifier,
    action: () -> Unit,
) {
    val colors = composerToolColors(key, compact, flareColors())
    val glyph: @Composable () -> Unit = {
        Icon(composerToolIcon(key.icon), key.label, Modifier.size(controlIconSize(compact)), tint = colors.glyph)
    }
    val button = modifier.composerKeySize().background(colors.fill, RoundedCornerShape(FlareSizes.radiusSm))
    val checked = key.checked
    if (checked == null) IconButton(onClick = action, enabled = key.enabled, modifier = button, content = glyph)
    else IconToggleButton(checked, { action() }, modifier = button, enabled = key.enabled, content = glyph)
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun ComposerTools(
    compact: Boolean,
    inline: Boolean,
    panels: ComposerPanels,
    keys: List<FlareIconControlSpec>,
    recentEmojiKeys: List<String>,
    onEmoji: (() -> Unit)?,
    onImage: (() -> Unit)?,
    onAttach: (() -> Unit)?,
    onActionsOpen: (() -> Unit)?,
    voice: InlineVoice?,
    onRichText: () -> Unit,
    onTypeAt: () -> Unit,
    canSend: Boolean,
    editing: Boolean,
    disabledReason: String?,
    onSend: () -> Unit,
) {
    val view = LocalView.current
    val keyboard = LocalSoftwareKeyboardController.current
    val focusManager = LocalFocusManager.current
    val blocked by rememberUpdatedState(disabledReason != null)
    fun dismissKeyboard() {
        keyboard?.hide()
        // Clearing a focused toolbar button can give focus back to the native editor and close the new panel.
        val editor = view.findFocus() as? android.widget.EditText ?: return
        editor.clearFocus()
        focusManager.clearFocus()
    }
    val typed = (panels.active as? ComposerPanel.Mention)?.trigger
    if (compact && typed != null) LaunchedEffect(typed) { dismissKeyboard() }
    fun leaveEditor(block: (() -> Unit)?) {
        dismissKeyboard()
        panels.active = null
        block?.invoke()
    }
    fun toggle(key: FlareIconControlSpec, panel: ComposerPanel) {
        if (inline || panel is ComposerPanel.Mention) dismissKeyboard()
        if (key.checked == true) panels.dismiss() else panels.active = panel
    }
    val row: @Composable () -> Unit = {
        keys.forEach { key ->
            when (key.id) {
                "emoji" -> ComposerTool(key, compact, panels.emoji.modifier(key.enabled)) {
                    if (onEmoji == null) toggle(key, ComposerPanel.Emoji(recentEmojiKeys)) else leaveEditor(onEmoji)
                }
                "mention" -> if (key.checked != null) {
                    val trigger = panels.mention.modifier(key.enabled).semantics {
                        if (key.enabled) {
                            if (key.checked) collapse { panels.dismiss(); true }
                            else expand { toggle(key, ComposerPanel.Mention(null)); true }
                        }
                    }
                    ComposerTool(key, compact, trigger) { toggle(key, ComposerPanel.Mention(null)) }
                } else {
                    ComposerTool(key, compact) {
                        panels.active = null
                        onTypeAt()
                    }
                }
                "voice" -> if (voice != null) {
                    ComposerTool(key, compact, Modifier.voiceInput(voice, compact, key.enabled)) { voice.start(null) }
                }
                "image" -> ComposerTool(key, compact, Modifier.composerDisabledReason(disabledReason)) {
                    if (!blocked) leaveEditor(onImage ?: onAttach)
                }
                "richText" -> ComposerTool(key, compact) { panels.active = null; onRichText() }
                "more" -> ComposerTool(
                    key, compact, panels.more.modifier(key.enabled).composerDisabledReason(disabledReason.takeUnless { key.enabled }),
                ) {
                    if (key.checked == null) {
                        if (!blocked) leaveEditor(onAttach)
                    } else {
                        if (!key.checked) onActionsOpen?.invoke()
                        toggle(key, ComposerPanel.More)
                    }
                }
            }
        }
        FlareComposerSendButton(
            active = canSend, label = if (editing) flareStrings().composerSaveEdit else null,
            disabledReason = disabledReason, onSend = onSend,
        )
    }
    if (compact) {
        FlowRow(
            Modifier.fillMaxWidth(),
            horizontalArrangement = if (keys.isEmpty()) Arrangement.End else Arrangement.SpaceBetween,
        ) { row() }
    } else {
        Row(Modifier.horizontalScroll(rememberScrollState()), verticalAlignment = Alignment.CenterVertically) { row() }
    }
}
