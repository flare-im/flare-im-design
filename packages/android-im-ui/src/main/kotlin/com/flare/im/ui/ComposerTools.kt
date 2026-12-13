package com.flare.im.ui

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconToggleButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.unit.dp

@Composable
internal fun ComposerTool(
    key: FlareIconControlSpec,
    compact: Boolean,
    modifier: Modifier = Modifier,
    action: () -> Unit,
) {
    val colors = flareColors()
    val glyph: @Composable () -> Unit = {
        val size = if (compact) FlareSizes.iconSizeLg else FlareSizes.iconSizeMd
        val tint = when {
            !key.enabled -> colors.textDisabled
            key.checked == true -> colors.primaryText
            else -> colors.textSecondary
        }
        Icon(flareIconVector(key.icon), key.label, Modifier.size(size), tint = tint)
    }
    val button = modifier.size(if (compact) FlareSizes.touchTargetMin else FlareSizes.componentComposerToolbarIcon)
    val checked = key.checked
    if (checked == null) IconButton(onClick = action, enabled = key.enabled, modifier = button, content = glyph)
    else IconToggleButton(checked, { action() }, modifier = button, enabled = key.enabled, content = glyph)
}

@Composable
internal fun ComposerTools(
    compact: Boolean,
    panels: ComposerPanels,
    keys: List<FlareIconControlSpec>,
    recentEmojiKeys: List<String>,
    onEmoji: (() -> Unit)?,
    onImage: (() -> Unit)?,
    onAttach: (() -> Unit)?,
    onActionsOpen: (() -> Unit)?,
    onVoice: () -> Unit,
    onRichText: () -> Unit,
    onTypeAt: () -> Unit,
    canSend: Boolean,
    editing: Boolean,
    onSend: () -> Unit,
) {
    val view = LocalView.current
    val keyboard = LocalSoftwareKeyboardController.current
    val focusManager = LocalFocusManager.current
    fun dismissKeyboard() {
        keyboard?.hide()
        (view.findFocus() as? android.widget.EditText)?.clearFocus()
        focusManager.clearFocus()
    }
    fun leaveEditor(block: (() -> Unit)?) {
        dismissKeyboard()
        panels.active = null
        block?.invoke()
    }
    fun toggle(key: FlareIconControlSpec, panel: ComposerPanel) {
        if (compact || panel is ComposerPanel.Mention) dismissKeyboard()
        if (key.checked == true) panels.dismiss() else panels.active = panel
    }
    val row: @Composable () -> Unit = {
        keys.forEach { key ->
            when (key.id) {
                "emoji" -> ComposerTool(key, compact, panels.emoji.modifier(key.enabled)) {
                    if (onEmoji == null) toggle(key, ComposerPanel.Emoji(recentEmojiKeys)) else leaveEditor(onEmoji)
                }
                "mention" -> ComposerTool(key, compact) {
                    if (key.checked != null) toggle(key, ComposerPanel.Mention(null))
                    else {
                        panels.active = null
                        onTypeAt()
                    }
                }
                "voice" -> ComposerTool(key, compact) { leaveEditor(onVoice) }
                "image" -> ComposerTool(key, compact) { leaveEditor(onImage ?: onAttach) }
                "richText" -> ComposerTool(key, compact) { panels.active = null; onRichText() }
                "more" -> ComposerTool(key, compact, panels.more.modifier(key.enabled)) {
                    if (key.checked == null) leaveEditor(onAttach)
                    else {
                        if (!key.checked) onActionsOpen?.invoke()
                        toggle(key, ComposerPanel.More)
                    }
                }
            }
        }
        FlareComposerSendButton(active = canSend, label = if (editing) flareStrings().composerSaveEdit else null, onSend = onSend)
    }
    if (compact) {
        BoxWithConstraints(Modifier.fillMaxWidth()) {
            val free = maxWidth - FlareSizes.touchTargetMin * (keys.size + 1)
            val inset = (free / 2).coerceIn(0.dp, FlareSizes.spacing2sm)
            Row(
                Modifier.fillMaxWidth().padding(horizontal = inset),
                horizontalArrangement = if (keys.isEmpty()) Arrangement.End else Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) { row() }
        }
    } else {
        Row(Modifier.horizontalScroll(rememberScrollState()), verticalAlignment = Alignment.CenterVertically) { row() }
    }
}
