package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.outlined.ChatBubbleOutline
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.LocationOn
import androidx.compose.material.icons.outlined.Public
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
import androidx.compose.ui.graphics.SolidColor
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

/** More only holds actions concerning this post. Likes and comments stay on the feed. */
internal fun momentOption(strings: FlareStrings, delete: Boolean, report: Boolean): FlareActionItem? = when {
    delete -> FlareActionItem("delete", strings.delete, icon = "delete", danger = true)
    report -> FlareActionItem("report", strings.report, icon = "flag")
    else -> null
}

@Composable
fun MomentActionPopover(onDelete: (() -> Unit)? = null, onReport: (() -> Unit)? = null) {
    val strings = flareStrings()
    val item = momentOption(strings, onDelete != null, onReport != null) ?: return
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusMd)
    Box(Modifier.shadow(12.dp, shape).background(colors.bgPrimary, shape).border(1.dp, colors.borderSecondary, shape)) {
        Button(
            variant = FlareButtonVariant.Quiet, size = FlareControlSize.Sm, maintainTouchTarget = true,
            onClick = if (item.id == "delete") onDelete else onReport,
        ) {
            val tone = if (item.danger) colors.errorText else colors.textPrimary
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
                Icon(flareIconVector(requireNotNull(item.icon)), null, Modifier.size(FlareSizes.iconSizeSm), tint = tone)
                Text(item.label, color = tone, fontSize = FlareSizes.fontSizeMd)
            }
        }
    }
}

@Composable
private fun MomentAction(label: String, icon: androidx.compose.ui.graphics.vector.ImageVector, onClick: () -> Unit, active: Boolean = false) {
    val tint = if (active) flareColors().errorText else flareColors().textSecondary
    Row(
        Modifier.heightIn(min = FlareSizes.touchTargetMin).clip(RoundedCornerShape(FlareSizes.radiusMd))
            .clickable(role = Role.Button, onClick = onClick).padding(horizontal = FlareSizes.spacing2sm),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp),
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(18.dp))
        Text(label, fontWeight = FontWeight.Medium, color = flareColors().textSecondary, fontSize = FlareSizes.fontSize2xl)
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
                AsyncImage(model = coverUrl, contentDescription = null,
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
                    Avatar(userId = userId, displayName = name, avatarUrl = avatarUrl, size = 48.dp)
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
                CoverAvatar(userId, name, avatarUrl, onAvatar)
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
private fun CoverAvatar(userId: String, name: String, avatarUrl: String?, onAvatar: (() -> Unit)?) {
    Box(
        Modifier.shadow(10.dp, RoundedCornerShape(15.dp), clip = false)
            .clip(RoundedCornerShape(15.dp))
            .then(if (onAvatar != null) Modifier.clickable(onClick = onAvatar) else Modifier),
    ) {
        Avatar(userId = userId, displayName = name, avatarUrl = avatarUrl, size = 66.dp)
    }
}

// MARK: - MomentComposer

/**
 * Compose a moment. Spec: Moments/MomentComposer.
 *
 * [page] is the full-width layout a drawer or a page hosts (`layout=page`): no card chrome, the cancel / post header
 * stays on top while the rest scrolls, the text opens focused and grows from 3 to 8 lines, and images sit three to a
 * row. Without it the composer is the 360dp card.
 *
 * Images: [images] are what each tile shows (a local or remote address) and [imageStates] what became of each upload
 * (none given: all uploaded; [FlareImageUploadState.Empty] is a picked image waiting its turn). An uploading tile keeps
 * its remove control away, a failed one offers [onRetryImage], and [onOpenImage] previews one. While an image uploads
 * the add tile hides and posting waits; with [maxImages] 0 and no image the area is not drawn. [imageHint] heads the
 * area with 添加图片, the count n / [maxImages] and the hint.
 *
 * [error] is a post that failed: a danger banner under the header whose retry posts the current text again through
 * [onRetry]. With [onLocationChange] the location row edits in place (✓ or Done confirms, ✕ or Escape cancels, an empty
 * value clears it, [locationPlaceholder] when there is none); otherwise a tap runs [onPickLocation].
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MomentComposer(
    images: List<String> = emptyList(),
    maxImages: Int = 9,
    location: String? = null,
    visibility: String? = null,
    busy: Boolean = false,
    onSubmit: ((String) -> Unit)? = null,
    onCancel: (() -> Unit)? = null,
    onAddImage: (() -> Unit)? = null,
    onRemoveImage: ((Int) -> Unit)? = null,
    onPickLocation: (() -> Unit)? = null,
    onPickVisibility: (() -> Unit)? = null,
    page: Boolean = false,
    imageStates: List<FlareImageUploadState> = emptyList(),
    onRetryImage: ((Int) -> Unit)? = null,
    onOpenImage: ((Int) -> Unit)? = null,
    imageHint: String? = null,
    error: String? = null,
    onRetry: ((String) -> Unit)? = null,
    onLocationChange: ((String?) -> Unit)? = null,
    locationPlaceholder: String? = null,
    /** Optional window-owned draft for a composer that can leave composition during root navigation. */
    draft: androidx.compose.runtime.MutableState<String> = remember { mutableStateOf("") },
) {
    val colors = flareColors()
    val strings = flareStrings()
    var text by draft
    var locationEdit by remember(draft) { mutableStateOf<String?>(null) }
    var focused by remember { mutableStateOf(false) }
    fun commitLocation() {
        if (busy) return
        locationEdit?.let { onLocationChange?.invoke(it.trim().ifEmpty { null }) }
        locationEdit = null
    }
    val uploading = imageStates.any { it == FlareImageUploadState.Uploading || it == FlareImageUploadState.Empty }
    val canPost = momentCanPost(text, images, imageStates, busy)
    val focus = remember { FocusRequester() }
    if (page) LaunchedEffect(Unit) { if (!busy) focus.requestFocus() }
    fun submit(send: ((String) -> Unit)?) {
        if (!canPost || send == null) return
        commitLocation()
        send(text.trim())
    }

    Column(
        if (page) Modifier.fillMaxSize().background(colors.bgPrimary)
        else Modifier.width(360.dp)
            .shadow(16.dp, RoundedCornerShape(FlareSizes.radiusXl), clip = false)
            .clip(RoundedCornerShape(FlareSizes.radiusXl)).background(colors.bgPrimary)
            .border(1.dp, colors.borderPrimary, RoundedCornerShape(FlareSizes.radiusXl)),
    ) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacingSm),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            // Vue: a small ghost 取消 and a small primary 发表, the kit's own buttons.
            Button(label = strings.cancel, variant = FlareButtonVariant.Ghost, size = FlareControlSize.Sm, disabled = busy, maintainTouchTarget = true,
                onClick = { onCancel?.invoke() })
            Spacer(Modifier.weight(1f))
            Button(label = strings.post, size = FlareControlSize.Sm, disabled = !canPost, maintainTouchTarget = true, onClick = { submit(onSubmit) })
        }
        Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
        Column(if (page) Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState()) else Modifier.fillMaxWidth()) {
            if (!error.isNullOrEmpty() && !busy) {
                Box(Modifier.padding(horizontal = FlareSizes.spacingLg).padding(top = FlareSizes.spacingMd)) {
                    StatusBanner(
                        error, tone = FlareStatusTone.Danger, dot = false,
                        actionText = strings.retry.takeIf { canPost && onRetry != null },
                        onAction = { submit(onRetry) },
                    )
                }
            }
            BasicTextField(
                value = text, onValueChange = { text = it },
                enabled = !busy,
                textStyle = TextStyle(color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl, lineHeight = FlareSizes.fontSizeXl * 1.55f),
                cursorBrush = SolidColor(colors.primary),
                minLines = 3, maxLines = if (page) 8 else Int.MAX_VALUE,
                modifier = Modifier.fillMaxWidth().focusRequester(focus).onFocusChanged { focused = it.isFocused }
                    .drawBehind {
                        if (focused) {
                            val y = size.height - 1.dp.toPx()
                            drawLine(colors.borderSelected, Offset(0f, y), Offset(size.width, y), 2.dp.toPx())
                        }
                    }
                    .then(if (page) Modifier else Modifier.heightIn(min = 96.dp)).padding(FlareSizes.spacing2md),
                decorationBox = { inner ->
                    if (text.isEmpty()) Text(strings.momentTextHint, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXl)
                    inner()
                },
            )
            if (maxImages > 0 || images.isNotEmpty()) {
                val columns = if (page) 3 else 4
                val showAdd = images.size < maxImages && !uploading && !busy && onAddImage != null
                Column(
                    Modifier.padding(horizontal = FlareSizes.spacing2md).padding(bottom = FlareSizes.spacingMd)
                        .widthIn(max = FlareSizes.componentMediaImageMaxWidth),
                    verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                ) {
                    // Vue `layout="images"`: only the count shows; the title names the add tile and the hint is its click label.
                    if (imageHint != null) {
                        Text("${images.size} / $maxImages", color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm, modifier = Modifier.align(Alignment.End))
                    }
                    val rows = (images.indices.toList() + if (showAdd) listOf(-1) else emptyList()).chunked(columns)
                    rows.forEach { row ->
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm)) {
                            row.forEach { idx ->
                                if (idx >= 0) {
                                    val state = imageStates.getOrNull(idx) ?: FlareImageUploadState.Uploaded
                                    val locked = (busy || uploading) && state != FlareImageUploadState.Empty
                                    ComposerImageTile(images[idx], state, locked,
                                        onRemove = onRemoveImage?.let { remove -> { remove(idx) } },
                                        onRetry = onRetryImage?.let { retry -> { retry(idx) } },
                                        onOpen = onOpenImage?.let { open -> { open(idx) } },
                                        modifier = Modifier.weight(1f))
                                } else Box(
                                    Modifier.weight(1f).aspectRatio(1f).clip(RoundedCornerShape(FlareSizes.radiusMd))
                                        .background(colors.bgSecondary)
                                        .border(1.dp, colors.borderHover, RoundedCornerShape(FlareSizes.radiusMd))
                                        .clickable(role = Role.Button, onClickLabel = imageHint) { onAddImage?.invoke() },
                                    contentAlignment = Alignment.Center,
                                ) { Icon(flareIconVector("add"), contentDescription = strings.addImage, tint = colors.textSecondary, modifier = Modifier.size(26.dp)) }
                            }
                            repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                }
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
            val editing = locationEdit
            if (editing != null) {
                ComposerLocationRow(
                    draft = editing, placeholder = locationPlaceholder ?: strings.pickLocation, busy = busy,
                    onChange = { locationEdit = it }, confirm = ::commitLocation, cancel = { locationEdit = null },
                )
            } else {
                ComposerChoiceRow(
                    Icons.Outlined.LocationOn, location?.takeIf { it.isNotEmpty() } ?: strings.pickLocation,
                    when {
                        busy -> null
                        onLocationChange != null -> ({ locationEdit = location.orEmpty() })
                        else -> onPickLocation
                    },
                )
            }
            Box(Modifier.fillMaxWidth().height(1.dp).background(colors.borderPrimary))
            ComposerChoiceRow(Icons.Outlined.Public, visibility ?: strings.pickVisibility, onPickVisibility.takeUnless { busy })
        }
    }
}

// MARK: - MomentCard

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
    var menuOpen by remember(moment.id) { mutableStateOf(false) }
    val hasOptions = canDelete && onDelete != null || canReport && onReport != null
    val authorSize = if (flareCompactOverlays()) FlareSizes.fontSize2xl else FlareSizes.fontSizeXl
    val feed = if (detail) Modifier else Modifier.background(colors.bgPrimary)
        .drawBehind { drawLine(colors.borderPrimary, Offset(0f, size.height - 0.5.dp.toPx()), Offset(size.width, size.height - 0.5.dp.toPx()), 1.dp.toPx()) }
    Column(
        Modifier.fillMaxWidth().then(feed)
            .onPreviewKeyEvent { event ->
                if (menuOpen && event.key == Key.Escape && event.type == KeyEventType.KeyDown) {
                    menuOpen = false
                    true
                } else false
            }
            .padding(horizontal = FlareSizes.spacingLg + FlareSizes.spacing3xs, vertical = FlareSizes.spacingXl),
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm)) {
            Box(if (onSelectAuthor != null) Modifier.clearAndSetSemantics {}.clickable { onSelectAuthor(moment.author.id) } else Modifier) {
                Avatar(moment.author.id, moment.author.name, size = FlareSizes.componentListAvatarSize, avatarUrl = moment.author.avatarUrl)
            }
            Column(Modifier.weight(1f)) {
                Text(
                    moment.author.name, color = colors.primaryText, fontWeight = FontWeight.SemiBold, fontSize = authorSize,
                    modifier = if (onSelectAuthor != null) Modifier.clickable(role = Role.Button) { onSelectAuthor(moment.author.id) } else Modifier,
                )
                moment.time?.let { Text(it, color = colors.textSecondary, fontSize = FlareSizes.fontSizeMd) }
            }
            if (hasOptions) IconButton(
                "more", strings.momentActions, tint = if (menuOpen) colors.primaryText else colors.textPrimary,
                customSize = FlareSizes.touchTargetMin, onClick = { menuOpen = !menuOpen },
            )
        }
        if (hasOptions && menuOpen) Box(Modifier.align(Alignment.End)) {
            MomentActionPopover(
                onDelete = onDelete?.takeIf { canDelete }?.let { action -> { menuOpen = false; action() } },
                onReport = onReport?.takeIf { canReport }?.let { action -> { menuOpen = false; action() } },
            )
        }
        moment.text?.takeIf { it.isNotEmpty() }?.let { text ->
            var expanded by remember(moment.id) { mutableStateOf(false) }
            val fold = !detail && momentTextFolds(text)
            Text(
                text, color = colors.textPrimary, fontSize = FlareSizes.fontSize2xl, lineHeight = FlareSizes.fontSize2xl * 1.7f,
                maxLines = if (fold && !expanded) MOMENT_FOLD_LINES else Int.MAX_VALUE, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(top = FlareSizes.spacing2md, bottom = 13.dp),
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
                    if (moment.likedBySelf) strings.unlike else strings.like,
                    if (moment.likedBySelf) Icons.Filled.Favorite else Icons.Outlined.FavoriteBorder,
                    onLike, active = moment.likedBySelf,
                )
                if (onComment != null) MomentAction(strings.comment, Icons.Outlined.ChatBubbleOutline, onComment)
            }
        }
        if (detail || moment.likes.isNotEmpty() || moment.comments.isNotEmpty()) {
            // Vue `.flare-moment__engagement`: likes and comments under a hairline, on the card's own surface.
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
    }
}
