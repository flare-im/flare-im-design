package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.font.FontWeight

/**
 * Directory row — avatar, name, first tag and presence.
 * Spec: Contacts/ContactItem (`ContactItem`).
 *
 * [selectable] adds a leading checkbox showing [selected]: tapping the row then runs
 * [onToggleSelect] (never [onSelect]) and the row reads as one checkbox named by the
 * contact. Both the checkbox and the directory avatar align with the letter above.
 * [trailing] sits at the row end; controls in it keep their own focus and taps.
 */
@Composable
fun ContactItem(
    item: Contact,
    showPresence: Boolean = true,
    onSelect: (() -> Unit)? = null,
    selectable: Boolean = false,
    selected: Boolean = false,
    onToggleSelect: (() -> Unit)? = null,
    trailing: (@Composable () -> Unit)? = null,
    /** The row whose details are shown beside the list (Vue `active-id`): drawn selected. */
    active: Boolean = false,
    /** A group matched alongside people uses its rounded-square avatar. */
    group: Boolean = false,
) {
    val colors = flareColors()
    val role = listRowRole()
    Row(
        Modifier.fillMaxWidth().heightIn(min = FlareSizes.componentListRowMinHeight)
            .then(if (active) Modifier.background(colors.bgSelected).semantics { this.selected = true } else Modifier)
            .then(
                when {
                    selectable -> Modifier
                        .toggleable(value = selected, enabled = onToggleSelect != null, role = Role.Checkbox) { onToggleSelect?.invoke() }
                        .semantics { contentDescription = item.name }
                    onSelect != null -> Modifier.clickable { onSelect() }
                    else -> Modifier
                },
            )
            .padding(horizontal = pageInset, vertical = FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (selectable) {
            FlareCheckboxMark(selected)
            Spacer(Modifier.width(FlareSizes.spacingMd))
        }
        Avatar(
            userId = item.id, displayName = item.name, size = FlareSizes.componentListAvatarSize,
            avatarUrl = item.avatarUrl, localPath = item.avatarLocalPath, group = group, presence = if (showPresence) item.presence else null,
        )
        Spacer(Modifier.width(FlareSizes.spacing2sm))
        Text(
            item.name, color = if (active) colors.primaryText else colors.textPrimary,
            fontWeight = if (active) FontWeight.SemiBold else role.fontWeight, fontSize = role.fontSize,
            lineHeight = role.fontSize * role.lineHeight, maxLines = 1, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        if (trailing == null) {
            contactRowHint(item)?.let {
                Spacer(Modifier.width(FlareSizes.spacingSm))
                Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, maxLines = 1,
                    textAlign = TextAlign.End, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(0.8f))
            }
            if (!selectable && onSelect != null) {
                FlareIcon("chevron-right", size = FlareSizes.iconSizeSm, tint = colors.textSecondary)
            }
        }
        if (trailing != null) {
            Spacer(Modifier.width(FlareSizes.spacingSm))
            trailing()
        }
    }
}

/** The hint is the first tag. A private remark never appears in the hint slot. */
internal fun contactRowHint(contact: Contact): String? =
    contact.tags.firstOrNull()?.trim()?.takeIf { it.isNotEmpty() }
