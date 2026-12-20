package com.flare.im.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** One member key's width and height (prototype 55 x 61). */
internal val GROUP_MEMBER_KEY_WIDTH = 55.dp
private val GROUP_MEMBER_KEY_HEIGHT = 61.dp

/** The members a line [lineWidth] wide shows: the keys that fit, less one for the add key. */
internal fun groupMemberKeysShown(lineWidth: Dp, members: Int, showAdd: Boolean): Int {
    val fit = (lineWidth / GROUP_MEMBER_KEY_WIDTH).toInt().coerceAtLeast(1)
    return minOf(members, (if (showAdd) fit - 1 else fit).coerceAtLeast(0))
}

/**
 * Group members: a section heading (the title, the count and, with [onViewAll], a chevron that opens the roster)
 * over one line of member keys, the add-member key last. [members] may be longer than one line holds; the keys
 * that fit are drawn. [total] is the count when [members] is a preview. Spec: Group/GroupMemberGrid.
 */
@Suppress("NAME_SHADOWING")
@Composable
fun GroupMemberGrid(
    members: List<Contact>,
    showAdd: Boolean = true,
    onSelect: ((String) -> Unit)? = null,
    onAddMember: (() -> Unit)? = null,
    title: String? = null,
    addLabel: String? = null,
    memberCountText: ((Int) -> String)? = null,
    total: Int? = null,
    onViewAll: (() -> Unit)? = null,
) {
    val strings = flareStrings()
    val title = title ?: strings.groupMembers
    val addLabel = addLabel ?: strings.addMember
    val memberCountText = memberCountText ?: strings.memberCount
    val colors = flareColors()
    val memberCount = memberCountText(total ?: members.size)
    Column(Modifier.fillMaxWidth()) {
        val action = if (onViewAll != null) {
            Modifier.clickable(role = Role.Button, onClickLabel = strings.groupMembers, onClick = onViewAll)
                .semantics { if (memberCount.isEmpty()) stateDescription = strings.memberCount(total ?: members.size) }
        } else Modifier
        Row(
            Modifier.fillMaxWidth().heightIn(min = 34.dp).then(action)
                .padding(start = pageInset, end = pageInset, top = FlareSizes.spacingSm, bottom = 5.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(title, color = colors.textSecondary, fontWeight = FlareTextRoles.Section.fontWeight,
                fontSize = FlareTextRoles.Section.fontSize, maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f).semantics { heading() })
            if (memberCount.isNotEmpty()) {
                Text(memberCount, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd)
                if (onViewAll != null) FlareIcon("chevron-right", tint = colors.textSecondary, size = FlareSizes.iconSizeSm)
            }
        }
        if (members.isNotEmpty() || showAdd) {
            BoxWithConstraints(Modifier.fillMaxWidth().padding(start = pageInset, end = pageInset, bottom = FlareSizes.spacingSm)) {
                val shown = groupMemberKeysShown(maxWidth, members.size, showAdd)
                Row {
                    for (member in members.take(shown)) {
                        MemberCell(member.name, onSelect?.let { { it(member.id) } }, member)
                    }
                    if (showAdd) MemberCell(addLabel, onAddMember, null)
                }
            }
        }
    }
}

@Composable
private fun MemberCell(label: String, onClick: (() -> Unit)?, member: Contact?) {
    val colors = flareColors()
    Column(
        Modifier.width(GROUP_MEMBER_KEY_WIDTH).height(GROUP_MEMBER_KEY_HEIGHT)
            .then(if (onClick != null) Modifier.clickable(role = Role.Button, onClick = onClick) else Modifier),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs, Alignment.CenterVertically),
    ) {
        if (member != null) {
            Avatar(member.id, member.name, size = FlareSizes.componentListAvatarSize, avatarUrl = member.avatarUrl, localPath = member.avatarLocalPath)
        } else {
            Box(
                Modifier.size(FlareSizes.componentListAvatarSize).clip(CircleShape).drawBehind {
                    val stroke = 1.dp.toPx()
                    drawCircle(colors.borderHover, radius = size.minDimension / 2f - stroke / 2f,
                        style = Stroke(stroke, pathEffect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 4.dp.toPx()))))
                },
                contentAlignment = Alignment.Center,
            ) { FlareIcon("add", tint = colors.textTertiary, size = FlareSizes.iconSizeMd) }
        }
        Text(label, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
