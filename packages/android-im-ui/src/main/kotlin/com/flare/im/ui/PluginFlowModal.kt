package com.flare.im.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier

enum class FlarePluginFlowOpen { Opened, Duplicate, Unavailable }

@Stable
class FlarePluginFlowStack<T> {
    data class Entry<T>(val id: String, val content: T)

    private val stack = mutableStateListOf<Entry<T>>()
    val entries: List<Entry<T>> get() = stack.toList()

    fun open(id: String, parent: String?, content: T): FlarePluginFlowOpen {
        if (stack.any { it.id == id }) return FlarePluginFlowOpen.Duplicate
        if (stack.size == 3 || stack.lastOrNull()?.id != parent) return FlarePluginFlowOpen.Unavailable
        stack.add(Entry(id, content))
        return FlarePluginFlowOpen.Opened
    }

    /** Closing a provider also dismisses the layers it opened. */
    fun close(id: String): T? {
        val index = stack.indexOfFirst { it.id == id }
        if (index < 0) return null
        val content = stack[index].content
        stack.subList(index, stack.size).clear()
        return content
    }

    fun clear() = stack.clear()
}

/** A provider layer. Keeping each covered layer mounted preserves its caller. */
@Composable
fun FlarePluginFlowModal(
    providerName: String,
    providerIcon: String?,
    onClose: () -> Unit,
    content: @Composable () -> Unit,
) {
    val strings = flareStrings()
    Modal(label = providerName, titleHidden = true, showClose = false, fill = true, scrollable = false, onClose = onClose) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            FlareIcon(flareIconNameOrFallback(providerIcon) ?: "plugin")
            Text(providerName, Modifier.weight(1f), maxLines = 2)
            IconButton(icon = "close", contentDescription = strings.close, onClick = onClose)
        }
        Box(Modifier.weight(1f).fillMaxWidth()) { content() }
    }
}
