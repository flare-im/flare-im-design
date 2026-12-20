package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withLink
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage

// MARK: - TopicChip

/** Inline #topic hashtag. Spec: Moments/TopicChip. */
@Composable
fun TopicChip(topic: String, onTap: (() -> Unit)? = null) {
    val colors = flareColors()
    Text(
        "#$topic",
        color = colors.primaryText,
        fontWeight = FontWeight.Medium,
        modifier = if (onTap != null) Modifier.clickable { onTap() } else Modifier,
    )
}

// MARK: - CommentThread

/**
 * Comment list under a moment. Spec: Moments/CommentThread.
 *
 * A comment row is a control only when the host replies to it ([onSelect]), named "回复 {name}：{text}"
 * ([FlareStrings.momentReplyToComment]); otherwise it is plain text. Inside such a row, a tap on the author's name
 * opens the author when [onSelectAuthor] is handled — a pointer shortcut, since a control cannot hold another one.
 * Names read in the accessible primary text colour.
 *
 * With [foldLines] above 0 a longer comment folds to that many lines behind 展开 / 收起. [highlightId] marks the
 * comment a reader was sent to (the moment's detail from the activity inbox) and brings it into view once.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun CommentThread(
    comments: List<MomentComment>,
    onSelect: ((MomentComment) -> Unit)? = null,
    onSelectAuthor: ((String) -> Unit)? = null,
    foldLines: Int = 0,
    highlightId: String? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val nameStyle = SpanStyle(color = colors.primaryText, fontWeight = FontWeight.Medium)
    Column {
        comments.forEach { c -> androidx.compose.runtime.key(c.id) {
            val authorShortcut = if (onSelect != null) onSelectAuthor else null
            val line = buildAnnotatedString {
                if (authorShortcut != null) {
                    withLink(LinkAnnotation.Clickable("author:${c.author.id}", TextLinkStyles(nameStyle)) { authorShortcut(c.author.id) }) { append(c.author.name) }
                } else {
                    withStyle(nameStyle) { append(c.author.name) }
                }
                if (c.replyToName != null) {
                    withStyle(SpanStyle(color = colors.textTertiary)) { append(" ${strings.momentReplyTo} ") }
                    withStyle(nameStyle) { append(c.replyToName) }
                }
                withStyle(SpanStyle(color = colors.textTertiary)) { append("：") }
                withStyle(SpanStyle(color = colors.textPrimary)) { append(c.text) }
            }
            val row = if (onSelect != null) {
                Modifier.clearAndSetSemantics {
                    contentDescription = strings.momentReplyToComment(c.author.name, c.text)
                    role = Role.Button
                    onClick { onSelect(c); true }
                }.clickable { onSelect(c) }
            } else Modifier
            var expanded by remember { mutableStateOf(false) }
            var overflows by remember { mutableStateOf(false) }
            val folded = foldLines > 0 && !expanded
            val highlighted = c.id == highlightId
            val requester = remember { BringIntoViewRequester() }
            if (highlighted) LaunchedEffect(highlightId) { requester.bringIntoView() }
            Text(
                line, fontSize = FlareSizes.fontSizeMd,
                maxLines = if (folded) foldLines else Int.MAX_VALUE,
                overflow = TextOverflow.Ellipsis,
                onTextLayout = { if (folded) overflows = it.hasVisualOverflow },
                modifier = Modifier.fillMaxWidth()
                    .then(if (highlighted) Modifier.bringIntoViewRequester(requester).clip(RoundedCornerShape(FlareSizes.radiusSm))
                        .background(colors.bgSelected).semantics { stateDescription = strings.momentLocatedComment } else Modifier)
                    .then(row).padding(vertical = 3.dp),
            )
            if (foldLines > 0 && (overflows || expanded)) {
                Text(
                    if (expanded) strings.collapse else strings.expand, color = colors.primaryText, fontSize = FlareSizes.fontSizeSm,
                    modifier = Modifier.clickable(role = Role.Button) { expanded = !expanded }.padding(vertical = FlareSizes.spacing3xs),
                )
            }
        } }
    }
}

// MARK: - MomentsCoverHeader

/**
 * How the moments cover looks: with a cover image, the tall photo under a brand placeholder and a bottom scrim, with
 * the name and signature in white with soft shadows.
 *
 * Without one there is **no band to reserve** ([height] = 0): the header is a compact identity row read left to
 * right — avatar, then name and signature — on the tertiary surface, in the normal text colours and no shadows.
 * It used to keep the photo geometry (a 140dp band with the name right-aligned and pulled up onto where the scrim
 * would be), but right alignment, the overlap and the overhang only mean something with a photo under them; with
 * no photo they left ~110dp of empty band above a name glued to its bottom-right corner.
 */
internal data class MomentsCoverLook(val height: Dp, val photo: Boolean) {
    val brandPlaceholder: Boolean get() = photo
    val scrim: Boolean get() = photo
    val textShadows: Boolean get() = photo
}

internal fun momentsCoverLook(coverUrl: String?): MomentsCoverLook =
    if (coverUrl.isNullOrBlank()) MomentsCoverLook(height = 0.dp, photo = false) else MomentsCoverLook(height = 240.dp, photo = true)

/**
 * Profile cover header with overlapping avatar. Spec: Moments/MomentsCoverHeader.
 *
 * Without a cover image it stays quiet ([momentsCoverLook]). 换封面 and the cover itself open the cover editor only
 * when [onEditCover] is handled, and the avatar is a control only with [onAvatar].
 */
@Composable
fun MomentsCoverHeader(
    userId: String,
    name: String,
    coverUrl: String? = null,
    avatarUrl: String? = null,
    signature: String? = null,
    onEditCover: (() -> Unit)? = null,
    onAvatar: (() -> Unit)? = null,
    avatarLocalPath: String? = null,
) {
    val colors = flareColors()
    val look = momentsCoverLook(coverUrl)
    // White text over a photo — legible on any image. A soft shadow lifts each glyph off it.
    val titleShadow = Shadow(color = Color(0x73000000), offset = Offset(0f, 1f), blurRadius = 6f)
    val sigShadow = Shadow(color = Color(0x66000000), offset = Offset(0f, 1f), blurRadius = 4f)
    Column(Modifier.fillMaxWidth().then(if (look.photo) Modifier.padding(bottom = FlareSizes.spacingXl) else Modifier)) {
        if (look.photo) Box(
            Modifier.fillMaxWidth().height(look.height)
                .then(
                    // Theme-aware placeholder behind a photo that is still loading; a quiet band without one.
                    if (look.brandPlaceholder) Modifier.background(Brush.linearGradient(listOf(colors.primaryActive, colors.primary, colors.primaryHover)))
                    else Modifier.background(colors.bgTertiary),
                )
                .then(if (onEditCover != null) Modifier.clickable(onClickLabel = flareStrings().changeCover, onClick = onEditCover) else Modifier),
        ) {
            if (look.photo) {
                AsyncImage(model = transientImageRequest(coverUrl), contentDescription = null,
                    modifier = Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
            }
            if (look.scrim) {
                // Bottom scrim so the name + signature stay legible over any cover image.
                Box(
                    Modifier.fillMaxSize().background(
                        Brush.verticalGradient(
                            0.45f to Color.Transparent,
                            1f to Color(0x6B0F0C19),
                        ),
                    ),
                )
            }
            // 换封面 — top-right, clear of the avatar. Its own tap target over the whole-cover click.
            if (onEditCover != null) {
                val hint = Color.White.copy(alpha = 0.92f)
                Row(
                    Modifier.align(Alignment.TopEnd).padding(FlareSizes.spacing2md)
                        .clip(RoundedCornerShape(FlareSizes.radiusFull))
                        .background(Color(0x520F0C19))
                        .clickable(onClick = onEditCover)
                        .padding(horizontal = 11.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(flareIconVector("image"), contentDescription = null, tint = hint, modifier = Modifier.size(FlareSizes.iconSizeXs))
                    Spacer(Modifier.width(FlareSizes.spacingXs))
                    Text(flareStrings().changeCover, color = hint, fontSize = FlareSizes.fontSizeSm)
                }
            }
        }
        Row(
            if (look.photo) {
                Modifier.fillMaxWidth().offset(y = (-30).dp).padding(horizontal = FlareSizes.spacingLg)
            } else {
                // Nothing here is positioned relative to a picture that does not exist: no overhang, no
                // right alignment. Vue's `--empty`: the page surface, a hairline under it, lg padding.
                Modifier.fillMaxWidth().background(colors.bgPrimary)
                    .drawBehind { drawLine(colors.borderPrimary, Offset(0f, size.height - 0.5.dp.toPx()), Offset(size.width, size.height - 0.5.dp.toPx()), 1.dp.toPx()) }
                    .padding(FlareSizes.spacingLg)
            },
            horizontalArrangement = if (look.photo) Arrangement.End else Arrangement.Start,
            verticalAlignment = if (look.photo) Alignment.Bottom else Alignment.CenterVertically,
        ) {
            if (!look.photo) {
                // A plain 48 circle beside the name, no lift (Vue `--empty`).
                Box(Modifier.clip(CircleShape).then(if (onAvatar != null) Modifier.clickable(onClick = onAvatar) else Modifier)) {
                    Avatar(userId = userId, displayName = name, avatarUrl = avatarUrl, localPath = avatarLocalPath, size = 48.dp)
                }
                Spacer(Modifier.width(FlareSizes.spacingMd))
            }
            Column(
                horizontalAlignment = if (look.photo) Alignment.End else Alignment.Start,
                modifier = Modifier.weight(1f).then(if (look.photo) Modifier.padding(bottom = FlareSizes.spacing2xs) else Modifier),
            ) {
                Text(name, color = if (look.photo) Color.White else colors.textPrimary, fontWeight = FontWeight.Bold, fontSize = if (look.photo) FlareSizes.fontSize3xl else FlareSizes.fontSizeLg,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                    style = if (look.textShadows) TextStyle(shadow = titleShadow) else TextStyle.Default)
                signature?.let {
                    Text(it, color = if (look.photo) Color.White.copy(alpha = 0.88f) else colors.textSecondary, fontSize = 12.5.sp, maxLines = 1,
                        overflow = TextOverflow.Ellipsis, style = if (look.textShadows) TextStyle(shadow = sigShadow) else TextStyle.Default,
                        modifier = Modifier.padding(top = FlareSizes.spacingXs))
                }
            }
            if (look.photo) {
                Spacer(Modifier.width(FlareSizes.spacingMd))
                CoverAvatar(userId, name, avatarUrl, avatarLocalPath, onAvatar)
            } else if (onEditCover != null) {
                // Without a photo the affordance has no photo to sit on top of: it ends the identity row
                // instead of floating over a blank band.
                // Vue's quiet text key: no pill and no glyph, the touch target around the words.
                Spacer(Modifier.width(FlareSizes.spacingSm))
                Text(
                    flareStrings().changeCover, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm,
                    modifier = Modifier.heightIn(min = FlareSizes.touchTarget).clip(RoundedCornerShape(FlareSizes.radiusMd))
                        .clickable(role = Role.Button, onClick = onEditCover).wrapContentHeight()
                        .padding(horizontal = FlareSizes.spacingSm, vertical = FlareSizes.spacingXs),
                )
            }
        }
    }
}

/** Borderless cover avatar — a soft shadow + rounded square lifts it off the cover (no white frame). */
@Composable
private fun CoverAvatar(userId: String, name: String, avatarUrl: String?, avatarLocalPath: String?, onAvatar: (() -> Unit)?) {
    Box(
        Modifier.shadow(10.dp, RoundedCornerShape(15.dp), clip = false)
            .clip(RoundedCornerShape(15.dp))
            .then(if (onAvatar != null) Modifier.clickable(onClick = onAvatar) else Modifier),
    ) {
        Avatar(userId = userId, displayName = name, avatarUrl = avatarUrl, localPath = avatarLocalPath, size = 66.dp)
    }
}
