package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

/** A feed moment's text folds past this many characters or [MOMENT_FOLD_LINES] lines. */
internal const val MOMENT_FOLD_CHARS = 280
internal const val MOMENT_FOLD_LINES = 6

internal fun momentTextFolds(text: String): Boolean =
    text.length > MOMENT_FOLD_CHARS || text.count { it == '\n' } >= MOMENT_FOLD_LINES

/**
 * Moments feed card. Spec: Moments/MomentCard.
 *
 * People and comments are controls only when the host does something with them: the author's name (and avatar) with
 * [onSelectAuthor], each liker with [onSelectLiker], each comment with [onSelectComment] ([CommentThread]); otherwise
 * they are plain text. The avatar repeats the name, so it is hidden from accessibility when the name is a control.
 * Names read in the accessible primary text colour.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MomentCard(
    moment: Moment,
    canDelete: Boolean = false,
    canReport: Boolean = false,
    /** Body or image-only timestamp. Image tiles keep their independent [onOpenImage] action. */
    onOpen: (() -> Unit)? = null,
    onShare: (() -> Unit)? = null,
    onLike: (() -> Unit)? = null,
    onComment: (() -> Unit)? = null,
    onDelete: (() -> Unit)? = null,
    onReport: (() -> Unit)? = null,
    onOpenImage: ((Int) -> Unit)? = null,
    onSelectAuthor: ((String) -> Unit)? = null,
    onSelectLiker: ((String) -> Unit)? = null,
    onSelectComment: ((MomentComment) -> Unit)? = null,
    /**
     * The detail appearance (a moment opened from the activity inbox): the text never folds, comments fold after 5
     * lines instead of 3, and the comments carry a 评论 N heading, or 还没有评论.
     */
    detail: Boolean = false,
    /** The comment the reader was sent to, marked and brought into view ([CommentThread]). */
    highlightCommentId: String? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val feed = if (detail) Modifier else Modifier.background(colors.bgPrimary)
        .drawBehind { drawLine(colors.borderPrimary, Offset(0f, size.height - 0.5.dp.toPx()), Offset(size.width, size.height - 0.5.dp.toPx()), 1.dp.toPx()) }
    Column(
        Modifier.fillMaxWidth().then(feed)
            .padding(horizontal = FlareSizes.spacingLg + FlareSizes.spacing3xs, vertical = FlareSizes.spacingXl),
    ) {
        MomentHeader(
            moment, onSelectAuthor, onOpen, onShare,
            onDelete.takeIf { canDelete }, onReport.takeIf { !canDelete && canReport },
        )
        moment.text?.takeIf { it.isNotEmpty() }?.let { text ->
            var expanded by remember(moment.id) { mutableStateOf(false) }
            val fold = !detail && momentTextFolds(text)
            Text(
                text, color = colors.textPrimary, fontSize = FlareSizes.fontSize2xl, lineHeight = FlareSizes.fontSize2xl * 1.7f,
                maxLines = if (fold && !expanded) MOMENT_FOLD_LINES else Int.MAX_VALUE, overflow = TextOverflow.Ellipsis,
                modifier = openMomentTarget(onOpen).fillMaxWidth().padding(top = FlareSizes.spacing2md, bottom = 13.dp),
            )
            if (fold) Box(
                Modifier.clickable(role = Role.Button) { expanded = !expanded }.heightIn(min = FlareSizes.touchTargetMin),
                contentAlignment = Alignment.CenterStart,
            ) {
                Text(if (expanded) strings.collapse else strings.expand, color = colors.primaryText, fontSize = FlareSizes.fontSizeMd)
            }
        }
        if (moment.images.isNotEmpty()) {
            Box(Modifier.padding(top = if (moment.text.isNullOrEmpty()) 13.dp else 0.dp)) {
                ImageGrid(images = moment.images, onOpen = onOpenImage)
            }
        }
        moment.location?.takeIf { it.isNotEmpty() }?.let {
            Row(Modifier.padding(top = FlareSizes.spacingSm), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Outlined.LocationOn, contentDescription = null, tint = colors.primaryText.copy(alpha = 0.8f), modifier = Modifier.size(13.dp))
                Spacer(Modifier.width(3.dp))
                Text(it, color = colors.primaryText.copy(alpha = 0.8f), fontSize = FlareSizes.fontSizeSm)
            }
        }
        if (onLike != null || onComment != null) {
            FlowRow(Modifier.fillMaxWidth().padding(top = FlareSizes.spacingSm), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
                if (onLike != null) MomentAction(
                    if (moment.likedBySelf) strings.momentLiked else strings.like,
                    flareIconVector("heart"),
                    onLike, active = moment.likedBySelf,
                )
                if (onComment != null) MomentAction(strings.comment, quickMenuIcon("comment"), onComment)
            }
        }
        if (detail || moment.likes.isNotEmpty() || moment.comments.isNotEmpty()) {
            MomentEngagement(moment, detail, highlightCommentId, onSelectLiker, onSelectAuthor, onSelectComment)
        }
    }
}

private fun openMomentTarget(open: (() -> Unit)?) =
    if (open == null) Modifier else Modifier.clickable(role = Role.Button, onClick = open)

@Composable
private fun MomentHeader(
    moment: Moment, onSelectAuthor: ((String) -> Unit)?, onOpen: (() -> Unit)?,
    onShare: (() -> Unit)?, onDelete: (() -> Unit)?, onReport: (() -> Unit)?,
) {
    val colors = flareColors()
    val authorSize = if (flareCompactOverlays()) FlareSizes.fontSize2xl else FlareSizes.fontSizeXl
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm)) {
        Box(if (onSelectAuthor != null) Modifier.clearAndSetSemantics {}.clickable { onSelectAuthor(moment.author.id) } else Modifier) {
            Avatar(moment.author.id, moment.author.name, size = FlareSizes.componentListAvatarSize, avatarUrl = moment.author.avatarUrl, localPath = moment.author.avatarLocalPath)
        }
        Column(Modifier.weight(1f)) {
            Text(
                moment.author.name, color = colors.primaryText, fontWeight = FontWeight.SemiBold, fontSize = authorSize,
                modifier = if (onSelectAuthor != null) Modifier.clickable(role = Role.Button) { onSelectAuthor(moment.author.id) } else Modifier,
            )
            moment.time?.let {
                Text(
                    it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd,
                    modifier = openMomentTarget(if (moment.text.isNullOrEmpty()) onOpen else null),
                )
            }
        }
        androidx.compose.runtime.key(moment.id) {
            MomentActionPopover(onShare = onShare, onDelete = onDelete, onReport = onReport)
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun MomentEngagement(
    moment: Moment, detail: Boolean, highlightCommentId: String?,
    onSelectLiker: ((String) -> Unit)?, onSelectAuthor: ((String) -> Unit)?,
    onSelectComment: ((MomentComment) -> Unit)?,
) {
    val colors = flareColors()
    val strings = flareStrings()
    Column(
        Modifier.fillMaxWidth().padding(top = FlareSizes.spacingXs)
            .drawBehind { drawLine(colors.borderPrimary, Offset(0f, 0.5.dp.toPx()), Offset(size.width, 0.5.dp.toPx()), 1.dp.toPx()) }
            .padding(top = FlareSizes.spacingSm),
    ) {
        if (moment.likes.isNotEmpty()) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Outlined.FavoriteBorder, contentDescription = null, tint = colors.errorText, modifier = Modifier.size(FlareSizes.iconSizeXs))
                Spacer(Modifier.width(FlareSizes.spacing2xs))
                // Each liker is its own control when the host opens people; otherwise the names are text.
                FlowRow {
                    moment.likes.forEachIndexed { i, l ->
                        val separator = if (i < moment.likes.size - 1) ", " else ""
                        if (onSelectLiker != null) {
                            Text(l.name, color = colors.primaryText, fontSize = FlareSizes.fontSizeMd,
                                modifier = Modifier.clickable(role = Role.Button) { onSelectLiker(l.id) })
                            if (separator.isNotEmpty()) Text(separator, color = colors.primaryText, fontSize = FlareSizes.fontSizeMd)
                        } else {
                            Text(l.name + separator, color = colors.primaryText, fontSize = FlareSizes.fontSizeMd)
                        }
                    }
                }
            }
        }
        if (moment.likes.isNotEmpty() && (detail || moment.comments.isNotEmpty())) {
            Box(Modifier.fillMaxWidth().padding(vertical = 7.dp).height(1.dp).background(colors.textTertiary.copy(alpha = 0.22f)))
        }
        if (detail) {
            Text(
                if (moment.comments.isEmpty()) strings.momentNoComments else "${strings.momentCommentsTitle} ${moment.comments.size}",
                color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, fontWeight = FontWeight.SemiBold,
                modifier = Modifier.padding(bottom = FlareSizes.spacing2xs),
            )
        }
        if (moment.comments.isNotEmpty()) {
            CommentThread(
                comments = moment.comments, onSelect = onSelectComment, onSelectAuthor = onSelectAuthor,
                foldLines = if (detail) 5 else 3, highlightId = highlightCommentId,
            )
        }
    }
}

@Composable
private fun MomentAction(label: String, icon: androidx.compose.ui.graphics.vector.ImageVector, onClick: () -> Unit, active: Boolean = false) {
    val tint = if (active) flareColors().primaryText else flareColors().textSecondary
    val hint = if (active) flareStrings().unlike else null
    Row(
        Modifier.heightIn(min = FlareSizes.touchTargetMin).clip(RoundedCornerShape(FlareSizes.radiusMd))
            .clickable(role = Role.Button, onClickLabel = hint, onClick = onClick).padding(horizontal = FlareSizes.spacing2sm),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp),
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(18.dp))
        Text(label, fontWeight = FontWeight.Medium, color = tint, fontSize = FlareSizes.fontSize2xl)
    }
}
