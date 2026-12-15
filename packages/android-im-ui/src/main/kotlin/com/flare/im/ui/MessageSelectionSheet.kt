package com.flare.im.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier

internal fun FlareMessageMenu?.allowsCopy(): Boolean = this?.actions?.any { it.id == "copy" && it.enabled } == true

/** Selection has its own surface so long presses in a bubble still open the message menu. */
@Composable
fun MessageSelectionSheet(content: FlareMessageContent?, menu: FlareMessageMenu?, onClose: () -> Unit) {
    val strings = flareStrings()
    BottomSheet(onClose = onClose, title = strings.messageActionSelectText, showClose = true) {
        val text = flareMessageCopyText(content)?.takeIf {
            menu.allowsCopy() && (content is FlareTextContent || content is FlareRichTextContent)
        }
        if (text == null) EmptyState(strings.messageTextUnavailable)
        else Column(Modifier.verticalScroll(rememberScrollState()).padding(FlareSizes.spacingLg)) {
            TextMessage(text, selectable = true, mentions = (content as? FlareTextContent)?.mentions.orEmpty())
        }
    }
}
