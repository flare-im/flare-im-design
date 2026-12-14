package com.flare.im.ui

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue

data class FlareCommandPaletteCommand(
    val id: String,
    val label: String,
    val description: String? = null,
    val keywords: List<String> = emptyList(),
    val shortcut: String? = null,
    val disabled: Boolean = false,
)

data class FlareCommandPaletteGroup(
    val id: String,
    val label: String,
    val commands: List<FlareCommandPaletteCommand>,
)

internal sealed interface PaletteLine {
    data class Heading(val group: FlareCommandPaletteGroup) : PaletteLine
    data class Choice(val command: FlareCommandPaletteCommand, val item: SettingsItem) : PaletteLine
}

/** The keyboard, scroll position and click handlers all address the same list, including its headings. */
internal class CommandPaletteResults(groups: List<FlareCommandPaletteGroup>, query: String, busy: Boolean) {
    val lines = buildList<PaletteLine> {
        val term = query.trim()
        for (group in groups) {
            val matches = group.commands.filter { command ->
                command.label.contains(term, ignoreCase = true) ||
                    command.description?.contains(term, ignoreCase = true) == true ||
                    command.keywords.any { it.contains(term, ignoreCase = true) }
            }
            if (matches.isEmpty()) continue
            add(PaletteLine.Heading(group))
            for (command in matches) {
                val item = SettingsItem(
                    key = command.id, label = command.label, kind = FlareSettingKind.Action,
                    description = command.description, detail = command.shortcut, disabled = busy || command.disabled,
                )
                add(PaletteLine.Choice(command, item))
            }
        }
    }
    private val selectable = lines.indices.filter { (lines[it] as? PaletteLine.Choice)?.command?.disabled == false }

    fun active(selectedId: String?): Int? =
        selectable.firstOrNull { (lines[it] as PaletteLine.Choice).command.id == selectedId } ?: selectable.firstOrNull()

    fun command(index: Int?): FlareCommandPaletteCommand? {
        val row = index?.let { lines.getOrNull(it) } as? PaletteLine.Choice ?: return null
        return row.command.takeUnless { row.item.disabled }
    }

    fun keyTarget(key: Key, active: Int?, composing: Boolean): Int? {
        if (composing || command(active) == null) return null
        return when (key) {
            Key.Enter, Key.NumPadEnter -> active
            else -> verticalFocusTarget(key, selectable, active ?: return null)
        }
    }
}

/** Searchable command surface. The host owns command execution and open state. */
@Composable
fun CommandPalette(
    open: Boolean,
    query: String,
    groups: List<FlareCommandPaletteGroup>,
    label: String,
    placeholder: String,
    emptyText: String,
    onQueryChange: (String) -> Unit,
    onInvoke: (FlareCommandPaletteCommand) -> Unit,
    onClose: () -> Unit,
    busy: Boolean = false,
    selectedId: String? = null,
    onSelectedIdChange: ((String) -> Unit)? = null,
) {
    if (!open) return
    val results = remember(groups, query, busy) { CommandPaletteResults(groups, query, busy) }
    var internalSelectedId by remember { mutableStateOf<String?>(null) }
    val active = results.active(selectedId ?: internalSelectedId)
    // Busy prevents command execution but Escape and Back must still close the palette.
    Modal(
        onClose = onClose, label = label, showClose = false, scrollable = false,
        width = FlareSizes.componentCommandPaletteMaxWidth, maxHeight = FlareSizes.componentCommandPaletteMaxHeight,
    ) {
        val field = remember { FocusRequester() }
        val scroll = rememberLazyListState()
        var draft by remember { mutableStateOf(TextFieldValue(query, TextRange(query.length))) }
        val value = if (draft.text == query) draft else TextFieldValue(query, TextRange(query.length))
        LaunchedEffect(busy) { if (!busy) field.requestFocus() }
        val keys = Modifier.focusRequester(field).onPreviewKeyEvent { event ->
            val target = results.keyTarget(event.key, active, value.composition != null) ?: return@onPreviewKeyEvent false
            if (event.type == KeyEventType.KeyDown) {
                val command = results.command(target) ?: return@onPreviewKeyEvent false
                if (event.key == Key.Enter || event.key == Key.NumPadEnter) {
                    onInvoke(command)
                } else {
                    internalSelectedId = command.id
                    onSelectedIdChange?.invoke(command.id)
                    val layout = scroll.layoutInfo
                    val row = layout.visibleItemsInfo.firstOrNull { it.index == target }
                    if (row == null || row.offset < layout.viewportStartOffset || row.offset + row.size > layout.viewportEndOffset) {
                        scroll.requestScrollToItem(target)
                    }
                }
            }
            true
        }
        SearchBar(
            value = value, placeholder = placeholder, inputModifier = keys, onEscape = LocalFlareOverlayFinish.current,
            loading = busy, readOnly = busy, onSubmit = { results.command(active)?.let(onInvoke) },
            onValueChange = {
                draft = it
                if (it.text != query) onQueryChange(it.text)
            },
        )
        val colors = flareColors()
        HorizontalDivider(color = colors.borderPrimary)
        if (results.lines.isEmpty()) {
            Text(emptyText, color = colors.textSecondary, fontSize = FlareSizes.fontSizeLg, modifier = Modifier.padding(FlareSizes.spacingXl))
        } else LazyColumn(state = scroll) {
            items(results.lines.size) { index ->
                when (val line = results.lines[index]) {
                    is PaletteLine.Heading -> Text(
                        line.group.label, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs,
                        modifier = Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm)
                            .semantics { heading() },
                    )
                    is PaletteLine.Choice -> SettingsRow(
                        item = line.item, current = index == active,
                        onSelect = { results.command(index)?.let(onInvoke) },
                    )
                }
            }
        }
    }
}
