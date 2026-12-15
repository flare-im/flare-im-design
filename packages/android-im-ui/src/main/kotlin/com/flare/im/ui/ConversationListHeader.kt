package com.flare.im.ui

import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

internal fun conversationScopeChoices(scope: ConversationScope, label: (ConversationScope) -> String) =
    ConversationScope.entries.map { choice ->
        val icon = when (choice) {
            ConversationScope.All -> "chats"
            ConversationScope.Direct -> "user-round"
            ConversationScope.Groups -> "people"
            ConversationScope.Muted -> "mute"
        }
        FlareActionItem(choice.name, label(choice), icon = icon, pressed = choice == scope)
    }

/** [menuLabel] names each choice. [activeLabel] names the applied filter, or is null for all chats. */
@Composable
fun ConversationScopeMenu(
    scope: ConversationScope,
    title: String,
    menuLabel: (ConversationScope) -> String,
    activeLabel: String?,
    onSelect: (ConversationScope) -> Unit,
) {
    var expanded by remember { mutableStateOf(false) }
    val phone = flareCompactOverlays()
    val colors = flareColors()
    val choices = conversationScopeChoices(scope, menuLabel)
    val keySize = pageIconSize(phone)
    val choose = { id: String -> onSelect(ConversationScope.valueOf(id)) }
    Box {
        Row(
            Modifier.heightIn(min = keySize.height).clip(RoundedCornerShape(FlareSizes.radiusMd))
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = if (phone && expanded) null else LocalIndication.current,
                    role = Role.Button,
                ) { expanded = true }
                .semantics {
                    contentDescription = title
                    if (activeLabel != null) stateDescription = activeLabel
                },
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (activeLabel != null) Text(
                activeLabel, Modifier.weight(1f, fill = false), color = colors.primaryText,
                fontSize = FlareSizes.fontSizeLg, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Box(Modifier.size(keySize), contentAlignment = Alignment.Center) {
                FlareIcon("list-filter", size = controlIconSize(phone), tint = if (activeLabel != null) colors.primaryText else colors.textSecondary)
            }
        }
        if (phone) {
            if (expanded) ActionMenuSheet(choices, title, onDismiss = { expanded = false }, onSelect = choose)
        } else ActionMenu(expanded, choices, onDismiss = { expanded = false }, onSelect = choose, label = title)
    }
}

@Composable
fun ConversationSyncStatus(text: String, rail: Boolean = false) {
    val colors = flareColors()
    val row = if (rail) Modifier.fillMaxWidth().background(colors.bgSecondary)
        .padding(horizontal = FlareSizes.spacingLg, vertical = FlareSizes.spacing2xs)
    else Modifier.padding(end = FlareSizes.spacing2xs)
    Row(row, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
        BusySpinner(FlareSizes.iconSizeXs, colors.primary, track = colors.bgSelected)
        Text(text, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
