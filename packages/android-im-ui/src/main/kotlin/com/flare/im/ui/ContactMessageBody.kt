package com.flare.im.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight

internal val FlareCardKind.width get() = when (this) {
    FlareCardKind.Personal, FlareCardKind.Group -> FlareSizes.componentPersonalCardWidth
    FlareCardKind.Generic -> FlareSizes.componentRichCardWidth
}

internal fun FlareCardKind.acceptsTap(userId: String?): Boolean = when (this) {
    FlareCardKind.Personal -> !userId.isNullOrBlank()
    FlareCardKind.Group -> false
    FlareCardKind.Generic -> true // A host can still handle an application card as media.
}

internal fun FlareCardKind.footer(strings: FlareStrings): String? = when (this) {
    FlareCardKind.Personal -> strings.cardPersonal
    FlareCardKind.Group -> strings.cardGroupReadOnly
    FlareCardKind.Generic -> null
}

/** Card images must already be absolute web URLs. Never turn a relative path into a host. */
internal fun cardAvatarUrl(raw: String?): String? =
    raw?.trim()?.takeIf { it.isNotEmpty() && safeExternalUrl(it) == it }

@Composable
internal fun ContactMessageBody(
    name: String, subtitle: String?, avatarUrl: String?, kind: FlareCardKind, open: (() -> Unit)?, modifier: Modifier,
) {
    val colors = flareColors()
    val footer = kind.footer(flareStrings())
    val interaction = if (open == null) Modifier.semantics(mergeDescendants = true) {}
        else Modifier.navigationFocusRing().clickable(role = Role.Button, onClick = open)
    Column(
        modifier.width(kind.width).then(interaction).padding(FlareSizes.spacingMd),
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        Row(
            Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingMd),
        ) {
            Box(Modifier.clearAndSetSemantics {}) {
                Avatar(
                    userId = "", displayName = name, avatarUrl = cardAvatarUrl(avatarUrl),
                    size = if (kind == FlareCardKind.Generic) FlareSizes.avatarSize else FlareSizes.componentPersonalCardAvatarSize,
                    group = kind == FlareCardKind.Group,
                )
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                Text(name, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl, fontWeight = FontWeight.SemiBold)
                if (!subtitle.isNullOrBlank()) {
                    Text(subtitle, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm)
                }
            }
        }
        if (footer != null) {
            HorizontalDivider(color = colors.borderSecondary)
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text(footer, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, modifier = Modifier.weight(1f))
                if (open != null) FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.textSecondary)
            }
        }
    }
}
