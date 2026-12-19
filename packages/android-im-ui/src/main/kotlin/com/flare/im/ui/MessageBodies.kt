package com.flare.im.ui

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.os.Build
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.appendInlineContent
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.BarChart
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.ResolvedTextDirection
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withLink
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/*
 * Standalone, presentational per-type message bodies (clean params, no SDK /
 * media coupling) — drop any single one into your own layout. Interaction is
 * surfaced as callbacks: the host owns the URLs and handlers. The registry-driven
 * dispatcher MessageContentView stays the batteries-included path.
 * Spec: Message/MessageContentView content types, decomposed into components.
 */

/** Attach an optional click handler without changing layout. */
private fun Modifier.onClickIf(action: (() -> Unit)?): Modifier =
    if (action != null) this.clickable { action() } else this

/** Attach an optional click handler that TalkBack announces as [label] ("double tap to [label]"). */
private fun Modifier.onClickIf(action: (() -> Unit)?, label: String): Modifier =
    if (action != null) this.clickable(onClickLabel = label) { action() } else this

/**
 * A network image (host-provided URL, or the file of a picture's local copy: [flarePictureModel]) that falls back to
 * a placeholder.
 */
@Composable
internal fun NetImage(
    model: Any?,
    modifier: Modifier,
    contentDescription: String? = null,
    placeholderDataUrl: String? = null,
    placeholder: @Composable () -> Unit,
) {
    if (model != null && model != "") {
        FlarePicture(model, placeholderDataUrl, modifier, contentDescription)
    } else {
        val image = flarePlaceholderImage(placeholderDataUrl)
        Box(modifier.placeholderBehind(image), contentAlignment = Alignment.Center) { if (image == null) placeholder() }
    }
}

/** Linkify bare URLs outside the [mentions]; taps report the href via [onLinkTap]. */
private fun linkify(
    text: String,
    linkColor: Color,
    onLinkTap: ((String) -> Unit)?,
    mentions: List<FlareTextMentionSpan> = emptyList(),
): AnnotatedString {
    val regex = Regex("((?:https?://)?[a-z0-9.-]+\\.[a-z]{2,}(?:/\\S*)?)", RegexOption.IGNORE_CASE)
    return buildAnnotatedString {
        var last = 0
        for (m in regex.findAll(text)) {
            // A mention keeps its run: an address-like name after "@" is not a link.
            if (mentions.any { m.range.first < it.start + it.length && it.start <= m.range.last }) continue
            if (m.range.first > last) append(text.substring(last, m.range.first))
            val href = m.value
            val url = if (href.startsWith("http")) href else "https://$href"
            val style = SpanStyle(color = linkColor, textDecoration = TextDecoration.Underline)
            if (onLinkTap != null) {
                withLink(LinkAnnotation.Url(url, TextLinkStyles(style)) { onLinkTap(url) }) { append(href) }
            } else {
                withStyle(style) { append(href) }
            }
            last = m.range.last + 1
        }
        if (last < text.length) append(text.substring(last))
    }
}

/**
 * [annotated] with each mention run in the mention look: the accent text colour at medium weight in an
 * incoming bubble, the bubble's own colour at semibold in an outgoing one (which already sits on the accent).
 */
private fun withMentionStyles(annotated: AnnotatedString, mentions: List<FlareTextMentionSpan>, self: Boolean, accent: Color): AnnotatedString {
    if (mentions.isEmpty()) return annotated
    return AnnotatedString.Builder(annotated).apply {
        for (mention in mentions) {
            val style = if (self) SpanStyle(fontWeight = FontWeight.SemiBold)
            else SpanStyle(color = accent, fontWeight = if (mention.self || mention.all) FontWeight.SemiBold else FontWeight.Medium)
            addStyle(style, mention.start, mention.start + mention.length)
        }
    }.toAnnotatedString()
}

/**
 * [annotated] with each `[key]` emoji-pack token ([runs]) drawn as its inline image. The token keeps its own
 * text as the placeholder's alternate text, so the string's length never changes and the mention runs, the
 * link ranges and the mention grounds all stay on the characters they were measured for.
 */
internal fun withInlineEmoji(annotated: AnnotatedString, runs: List<FlareInlineEmojiRun>): AnnotatedString {
    if (runs.isEmpty()) return annotated
    return buildAnnotatedString {
        var last = 0
        for (run in runs) {
            if (run.start > last) append(annotated.subSequence(last, run.start))
            appendInlineContent(flareInlineEmojiId(run.key), annotated.substring(run.start, run.end))
            last = run.end
        }
        if (last < annotated.length) append(annotated.subSequence(last, annotated.length))
    }
}

/**
 * The grounds behind [mentions] in a laid-out text: one rounded box per line a mention covers, reaching
 * [padX] past the glyphs on each side and at most [maxHeight] tall, centred on the line.
 */
private fun mentionGroundRects(layout: TextLayoutResult, mentions: List<FlareTextMentionSpan>, padX: Float, maxHeight: Float): List<Rect> {
    val length = layout.layoutInput.text.length
    return buildList {
        for (mention in mentions) {
            val end = minOf(mention.start + mention.length, length)
            if (mention.start >= end) continue
            for (line in layout.getLineForOffset(mention.start)..layout.getLineForOffset(end - 1)) {
                val from = maxOf(mention.start, layout.getLineStart(line))
                val to = minOf(end, layout.getLineEnd(line))
                if (from >= to) continue
                val box = layout.getPathForRange(from, to).getBounds()
                if (box.width <= 0f || box.height <= 0f) continue
                val height = minOf(box.height, maxHeight)
                val top = box.center.y - height / 2
                add(Rect(box.left - padX, top, box.right + padX, top + height))
            }
        }
    }
}

/**
 * text — linkifies bare URLs and reports [onLinkTap]; [selectable] allows copy. [mentions] (UTF-16
 * runs, see [textMentionSpans]) read as names: in an incoming bubble the accent colour at medium weight,
 * and a mention of the reader or of everyone also sits on the selected ground; in an outgoing bubble
 * semibold in the bubble's colour, with no ground. A span outside the text or overlapping the one
 * before it is ignored, and text without mentions renders exactly as it did.
 *
 * An emoji-pack token (`[smile]`) inside the text draws that emoji inline at the text's size (Vue
 * `PlainTextEmojiRich`); a key the bundled pack does not have stays the bracket text it is. Text with no
 * token never loads the catalog.
 */
@Composable
fun TextMessage(
    text: String,
    self: Boolean = false,
    selectable: Boolean = false,
    onLinkTap: ((String) -> Unit)? = null,
    mentions: List<FlareTextMentionSpan> = emptyList(),
) {
    val colors = flareColors()
    val linkColor = if (self) colors.messageOutgoingForeground else colors.primary
    val spans = remember(text, mentions) { drawableMentionSpans(text, mentions) }
    // Inline emoji: only text that holds a token at all waits for the catalog.
    val mayHoldEmoji = !selectable && remember(text) { flareMayHoldEmojiTokens(text) }
    val catalogLoaded = if (mayHoldEmoji) rememberCatalogLoaded() else false
    val catalogRevision = if (mayHoldEmoji) FlareEmojiStickerCatalog.revision.collectAsState().value else 0
    if (catalogLoaded) {
        val loneEmoji = flareLoneEmojiPackKey(text)
        if (loneEmoji != null) {
            FlareEmojiPackMessage(loneEmoji, isSelf = self)
            return
        }
    }
    val emojiRuns = remember(text, mayHoldEmoji, catalogLoaded, catalogRevision) {
        if (mayHoldEmoji && catalogLoaded) flareInlineEmojiRuns(text, FlareEmojiStickerCatalog::hasEmojiKey) else emptyList()
    }
    // Plain text builds no image loader at all: only a body that really holds a bundled key asks for one.
    val inlineEmoji = if (emojiRuns.isEmpty()) emptyMap() else {
        rememberFlareInlineEmojiContent(remember(emojiRuns) { emojiRuns.mapTo(LinkedHashSet()) { it.key } })
    }
    val annotated = remember(text, linkColor, onLinkTap, spans, self, colors.primaryText, emojiRuns) {
        withInlineEmoji(withMentionStyles(linkify(text, linkColor, onLinkTap, spans), spans, self, colors.primaryText), emojiRuns)
    }
    val grounded = remember(spans, self) { mentionGrounds(spans, self) }
    // A bubble that sets its time after the last line reads where that line ends.
    val probe = LocalFlareTextLastLine.current
    var layout by remember { mutableStateOf<TextLayoutResult?>(null) }
    val ground = colors.bgSelected
    val role = messageTextRole()
    val fontSize = role.fontSize
    val content: @Composable () -> Unit = {
        Row( verticalAlignment = Alignment.Bottom) {
            Text(
                annotated,
                color = if (self) colors.messageOutgoingForeground else colors.messageIncomingForeground,
                fontSize = fontSize, fontWeight = role.fontWeight,
                lineHeight = fontSize * role.lineHeight,
                inlineContent = inlineEmoji,
                modifier = Modifier.weight(1f, fill = false).then(
                    if (grounded.isEmpty()) Modifier
                    else Modifier.drawWithCache {
                        // 2 dp either side, the small radius, one tight line tall.
                        val rects = layout?.let { mentionGroundRects(it, grounded, 2.dp.toPx(), fontSize.toPx() * FlareSizes.lineHeightTight) }.orEmpty()
                        val radius = CornerRadius(FlareSizes.radiusSm.toPx())
                        onDrawBehind { rects.forEach { drawRoundRect(ground, it.topLeft, it.size, radius) } }
                    },
                ),
                onTextLayout = {
                    if (grounded.isNotEmpty()) layout = it
                    probe?.report(it)
                },
            )
        }
    }
    if (selectable) SelectionContainer { content() } else content()
}

/** The mentions that get the selected ground: the reader's and everyone's, and only in an incoming bubble. */
internal fun mentionGrounds(mentions: List<FlareTextMentionSpan>, self: Boolean): List<FlareTextMentionSpan> =
    if (self) emptyList() else mentions.filter { it.self || it.all }

/**
 * Where a text's last line ends, as its [TextMessage] last laid it out: the bubble's inline meta reads it to sit after
 * that line, or to drop to its own row when it does not fit there. Written during the text's measure, read by the
 * bubble's measure right after; never state, so it causes no recomposition.
 */
internal class FlareTextLastLineProbe {
    /** The end of the last line from the text's start edge, in pixels; -1 before a layout or for right-to-left text. */
    var lastLineEnd: Int = -1
        private set
    /** The text's own width, in pixels. */
    var textWidth: Int = 0
        private set

    fun report(layout: TextLayoutResult) {
        textWidth = layout.size.width
        val last = layout.lineCount - 1
        lastLineEnd = if (last < 0 || layout.getParagraphDirection(layout.getLineStart(last)) == ResolvedTextDirection.Rtl) -1
        else kotlin.math.ceil(layout.getLineRight(last)).toInt()
    }
}

internal val LocalFlareTextLastLine = staticCompositionLocalOf<FlareTextLastLineProbe?> { null }

/** image — a rounded thumbnail; emits [onTap]. */
@Composable
fun ImageMessage(
    src: String? = null,
    width: Int = 132,
    height: Int = 92,
    maxWidth: Int? = null,
    maxHeight: Int? = null,
    alt: String? = null,
    onTap: (() -> Unit)? = null,
) = ImageMessageBody(src?.takeIf { it.isNotEmpty() }, width, height, maxWidth, maxHeight, alt, onTap)

/**
 * [ImageMessage] drawing [model], what the image loader takes: an address, or the file of a picture's local copy
 * ([flarePictureModel]), over the core's [placeholderDataUrl] ([FlarePicture]). Null draws the placeholder.
 */
@Composable
internal fun ImageMessageBody(
    model: Any?,
    width: Int = 132,
    height: Int = 92,
    maxWidth: Int? = null,
    maxHeight: Int? = null,
    alt: String? = null,
    onTap: (() -> Unit)? = null,
    animated: Boolean = false,
    placeholderDataUrl: String? = null,
    alignment: Alignment = Alignment.Center,
) {
    val colors = flareColors()
    // Flexible mode: given maxWidth/maxHeight, size within bounds preserving aspect
    // (Fit); otherwise the fixed width×height thumbnail (Crop).
    val flexible = maxWidth != null || maxHeight != null
    val sizeMod = if (flexible)
        Modifier.sizeIn(maxWidth = (maxWidth ?: 10_000).dp, maxHeight = (maxHeight ?: 10_000).dp)
    else Modifier.size(width.dp, height.dp)
    val strings = flareStrings()
    // A picture that failed to load is a placeholder that loads it again on a tap (Vue FlareImageMessage).
    var attempt by remember(model) { mutableIntStateOf(0) }
    var failed by remember(model) { mutableStateOf(false) }
    val ground = sizeMod.clip(RoundedCornerShape(FlareSizes.radiusCard)).background(colors.bgTertiary)
    if (model != null && !failed) {
        key(attempt) {
            Box {
                FlarePicture(
                    model, placeholderDataUrl, ground.onClickIf(onTap, strings.imagePreviewOpen),
                    contentDescription = imageMotionLabel(alt, animated, strings),
                    contentScale = if (flexible) ContentScale.Fit else ContentScale.Crop,
                    alignment = alignment,
                    onError = { failed = true },
                )
                if (animated) AnimatedImageBadge()
            }
        }
    } else if (model != null) {
        Column(
            // The failed picture keeps a thumbnail's size, so the row does not jump when it loads.
            (if (flexible) Modifier.size(132.dp, 92.dp) else sizeMod).clip(RoundedCornerShape(FlareSizes.radiusCard))
                .background(colors.bgTertiary)
                .clickable(onClickLabel = strings.retry) { failed = false; attempt++ }
                // Named as the picture it stands for, and why it is not there; a tap loads it again.
                .clearAndSetSemantics {
                    contentDescription = alt?.takeIf { it.isNotEmpty() } ?: strings.imageLoadFailed
                    stateDescription = strings.imageLoadFailed
                    role = Role.Button
                    onClick(label = strings.retry) { failed = false; attempt++; true }
                },
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs, Alignment.CenterVertically),
        ) {
            Icon(Icons.Outlined.Image, null, Modifier.size(FlareSizes.iconSizeMd), tint = colors.textTertiary)
            Text(strings.imageLoadFailed, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs, maxLines = 1)
            Text(strings.retry, color = colors.primaryText, fontSize = FlareSizes.fontSizeXs, fontWeight = FontWeight.Medium, maxLines = 1)
        }
    } else {
        val placeholder = flarePlaceholderImage(placeholderDataUrl)
        Box(ground.placeholderBehind(placeholder).onClickIf(onTap, strings.imagePreviewOpen), contentAlignment = Alignment.Center) {
            if (placeholder == null) Icon(Icons.Outlined.Image, null, Modifier.size(26.dp), tint = colors.textTertiary)
        }
    }
}

/**
 * The word for a picture, a video or a voice message the host has no address for, and the icon it is drawn with:
 * still that kind of message, never "unsupported". Null for any other wire type.
 */
internal fun mediaUnavailableLine(wireType: String, strings: FlareStrings): Pair<String, String>? = when (wireType) {
    "image" -> "image" to strings.mediaUnavailableImage
    "video" -> "video" to strings.mediaUnavailableVideo
    "audio", "voice" -> "mic" to strings.mediaUnavailableAudio
    else -> null
}

/**
 * A picture, a video or a voice message with no address to load (the host passes it as [FlareGenericContent] under
 * its wire type): its icon and the kit's words for why it is not there, on the media's tertiary ground. Nothing to
 * tap — there is nothing to retry from here — and a screen reader hears the same line.
 */
@Composable
internal fun MediaUnavailableMessage(icon: String, text: String) {
    val colors = flareColors()
    Row(
        Modifier.clip(RoundedCornerShape(FlareSizes.radiusCard)).background(colors.bgTertiary)
            .padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm)
            .clearAndSetSemantics { contentDescription = text },
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        FlareIcon(icon, size = FlareSizes.iconSizeSm, tint = colors.textTertiary)
        Text(text, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm)
    }
}

/** How wide a video thumbnail is when no poster slot sizes it: an image body's width, so the two read as one family. */
private val VideoThumbnailWidth = 240.dp

/** The play disc on a video thumbnail: large enough to read as the thing to tap, small enough to leave the frame visible. */
private val VideoPlayDisc = 44.dp

/**
 * video — a thumbnail with a centred play disc and a duration badge; emits [onPlay]. [duration] empty (a video whose
 * length is not known) draws no badge rather than a "00:00" that reads as an empty video. Without [posterContent]
 * the thumbnail is 16:9 at an image body's width, narrower where the bubble is; without a [poster] it is the
 * tertiary surface with the play disc, not a stray glyph.
 */
@Composable
fun VideoMessage(
    poster: String? = null,
    posterContent: (@Composable () -> Unit)? = null,
    duration: String = "",
    alt: String? = null,
    localVideoPath: String? = null,
    onPlay: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val localVideo = flareLocalVideoFile(localVideoPath)
    // With posterContent (e.g. a host-generated frame bitmap of any size) the slot defines the size.
    val outer = if (posterContent != null) Modifier else Modifier.width(VideoThumbnailWidth).aspectRatio(16f / 9f)
    Box(
        outer.clip(RoundedCornerShape(FlareSizes.radiusCard)).background(colors.bgTertiary).onClickIf(onPlay, flareStrings().play),
        contentAlignment = Alignment.Center,
    ) {
        if (posterContent != null) {
            posterContent()
        } else if (localVideo != null) {
            key(localVideo) {
                val frame by produceState<Bitmap?>(null) {
                    value = withContext(Dispatchers.IO) {
                        runCatching {
                            val retriever = MediaMetadataRetriever()
                            try {
                                retriever.setDataSource(localVideo.path)
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                                    retriever.getScaledFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, 480, 270)
                                } else {
                                    retriever.getFrameAtTime(0, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                                }
                            } finally {
                                retriever.release()
                            }
                        }.getOrNull()
                    }
                }
                AsyncImage(model = frame, contentDescription = alt, modifier = Modifier.matchParentSize(), contentScale = ContentScale.Crop)
            }
        } else if (!poster.isNullOrEmpty()) {
            AsyncImage(model = poster, contentDescription = alt, modifier = Modifier.matchParentSize(), contentScale = ContentScale.Crop)
        }
        // A translucent dark disc with a solid white glyph: legible on a bright frame, a dark one and the bare surface.
        Box(
            Modifier.size(VideoPlayDisc).clip(CircleShape).background(Color.Black.copy(alpha = 0.45f)),
            contentAlignment = Alignment.Center,
        ) { VideoPlayGlyph() }
        if (duration.isNotEmpty()) {
            Box(Modifier.matchParentSize().padding(FlareSizes.spacing2xs), contentAlignment = Alignment.BottomEnd) {
                Text(
                    duration, color = Color.White, fontSize = FlareSizes.fontSize2xs,
                    modifier = Modifier.clip(RoundedCornerShape(5.dp)).background(Color.Black.copy(alpha = 0.45f))
                        .padding(horizontal = 5.dp, vertical = 1.dp),
                )
            }
        }
    }
}

/**
 * The play glyph on a video thumbnail: a solid triangle with softened corners, its centroid on the box's centre so it
 * sits optically centred in the disc. The library's `play` is an outline, which reads as a thin hollow mark on a frame.
 */
@Composable
private fun VideoPlayGlyph() {
    Canvas(Modifier.size(FlareSizes.iconSizeLg)) {
        val triangle = Path().apply {
            moveTo(size.width * 0.34f, size.height * 0.21f)
            lineTo(size.width * 0.82f, size.height * 0.5f)
            lineTo(size.width * 0.34f, size.height * 0.79f)
            close()
        }
        drawPath(triangle, Color.White)
        drawPath(triangle, Color.White, style = Stroke(width = 1.5.dp.toPx(), join = StrokeJoin.Round))
    }
}

/**
 * location — the static map over title / address. Spec: Message/LocationMessage (`LocationMessage`).
 *
 * Without [snapshotUrl], and while it loads or when it fails, the card draws a map ground with a centre pin, never a
 * blank. Under it the place's lines ([FlareLocationFormat.cardLines], `cardLines`): never a blank line — without a title
 * the address moves up, the coordinate ([FlareLocationFormat.label]) stands in for what is missing, and without any of
 * them the card reads `locationCardPlace`.
 *
 * A tap goes to [onOpen]. Without it the card opens the device's map app with the `geo:` URI
 * ([FlareLocationFormat.geoLink], the `geo` column of `spec/location-vectors.json`) through [LocalUriHandler], and the
 * [provider]'s web map when no app takes it; a card with no valid coordinate and no [onOpen] has no tap. With osm the
 * static map carries OpenStreetMap's credit (`locationOsmAttribution`) in its bottom-right corner once it shows.
 */
@Composable
fun LocationMessage(
    title: String,
    address: String = "",
    latitude: Double? = null,
    longitude: Double? = null,
    snapshotUrl: String? = null,
    provider: FlareLocationProvider = FlareLocationProvider.Osm,
    onOpen: (() -> Unit)? = null,
    /** Sizes the card; without it the card is `LOCATION_CARD_WIDTH` wide. A card surface passes its shell's fill. */
    modifier: Modifier = Modifier,
) = LocationMessageBody(title, address, latitude, longitude, snapshotUrl, provider, onOpen, openMaps = true, modifier = modifier)

/** [LocationMessage]; without [openMaps] a card with no [onOpen] has no tap at all (a row in multi-select). */
@Composable
internal fun LocationMessageBody(
    title: String,
    address: String,
    latitude: Double?,
    longitude: Double?,
    snapshotUrl: String?,
    provider: FlareLocationProvider,
    onOpen: (() -> Unit)?,
    openMaps: Boolean,
    modifier: Modifier = Modifier,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val uriHandler = LocalUriHandler.current
    val lines = FlareLocationFormat.cardLines(title, address, latitude, longitude, strings.locationCardPlace)
    val tap: (() -> Unit)? = onOpen ?: FlareLocationFormat.links(latitude, longitude, title, provider)?.takeIf { openMaps }?.let { links ->
        { openLocationLinks(links) { uriHandler.openUri(it) } }
    }
    Column(
        (if (modifier == Modifier) Modifier.width(LOCATION_CARD_WIDTH) else modifier)
            .then(if (tap != null) Modifier.clickable(onClickLabel = strings.locationOpenInMaps) { tap() } else Modifier)
            .semantics(mergeDescendants = true) {},
    ) {
        // The ground sits under the image: a snapshot still loading, or failing, leaves the map, never a hole. With osm
        // the shown picture carries OpenStreetMap's credit.
        FlareMapSnapshot(snapshotUrl, provider, Modifier.fillMaxWidth().height(LOCATION_MAP_HEIGHT))
        Column(
            Modifier.padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacing3xs),
        ) {
            Text(lines.primary, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg, fontWeight = FontWeight.Medium,
                maxLines = 2, overflow = TextOverflow.Ellipsis)
            lines.secondary?.let {
                Text(it, color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

/** The location card's width and its map's height (`cardMap`). */
internal val LOCATION_CARD_WIDTH = FlareLocationFormat.CARD_MAP_WIDTH.dp
internal val LOCATION_MAP_HEIGHT = FlareLocationFormat.CARD_MAP_HEIGHT.dp

/**
 * Opens a location without a host handler: the `geo:` URI, and the web map when no app takes it (an emulator, a
 * device without maps). [open] is the platform opener, which throws when nothing can open the URI.
 */
internal fun openLocationLinks(links: FlareLocationLinks, open: (String) -> Unit) {
    runCatching { open(links.geo) }.recoverCatching { open(links.web) }
}

/**
 * The map ground a location draws without a map image: a wash of the brand over the tertiary ground, a few streets
 * and, unless [pin] is off, the kit's location pin at the centre.
 */
@Composable
internal fun FlareMapPlaceholder(modifier: Modifier = Modifier, pin: Boolean = true) {
    val colors = flareColors()
    val street = colors.borderPrimary
    Box(
        modifier
            .background(colors.primary.copy(alpha = 0.08f).compositeOverColor(colors.bgTertiary))
            .drawWithCache {
                val lines = MAP_STREETS.map { (from, to) ->
                    androidx.compose.ui.geometry.Offset(size.width * from.first, size.height * from.second) to
                        androidx.compose.ui.geometry.Offset(size.width * to.first, size.height * to.second)
                }
                onDrawBehind { for ((a, b) in lines) drawLine(street, a, b, strokeWidth = 1.5.dp.toPx()) }
            },
        contentAlignment = Alignment.Center,
    ) {
        // The pin's tip, not its middle, marks the point.
        if (pin) Box(Modifier.offset(y = -FlareSizes.iconSizeLg / 2)) { FlareIcon("location", size = FlareSizes.iconSizeLg, tint = colors.primaryText) }
    }
}

/** A few streets across the map ground, as fractions of the frame, so every size draws the same plan (as on iOS). */
private val MAP_STREETS = listOf(
    (0f to 0.32f) to (1f to 0.22f),
    (0f to 0.74f) to (1f to 0.82f),
    (0.22f to 0f) to (0.3f to 1f),
    (0.7f to 0f) to (0.62f to 1f),
    (0f to 1f) to (0.46f to 0f),
)

/** A personal card only opens with a resolved [userId] and [onOpen]. Group cards are always read-only. */
@Composable
fun ContactMessage(
    name: String,
    subtitle: String? = null,
    avatarUrl: String? = null,
    userId: String? = null,
    onOpen: ((String) -> Unit)? = null,
    modifier: Modifier = Modifier,
    kind: FlareCardKind = FlareCardKind.Personal,
) {
    val open = onOpen?.takeIf { kind.acceptsTap(userId) }?.let { action -> { action(userId.orEmpty()) } }
    ContactMessageBody(name, subtitle, avatarUrl, kind, open, modifier)
}

/** link card — thumbnail + title + optional description + domain; emits [onOpen]. */
@Composable
fun LinkCardMessage(title: String, domain: String = "", thumb: String? = null, description: String? = null, onOpen: (() -> Unit)? = null,
    icon: (@Composable () -> Unit)? = null, descriptionMaxLines: Int = 2, modifier: Modifier = Modifier) {
    val colors = flareColors()
    Row(
        (if (modifier == Modifier) Modifier.widthIn(max = 300.dp) else modifier).onClickIf(onOpen).padding(horizontal = FlareSizes.spacing2sm, vertical = FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm),
    ) {
        if (icon != null) icon() else NetImage(thumb, Modifier.size(48.dp).clip(RoundedCornerShape(FlareSizes.radiusMd)).background(colors.bgTertiary)) {
            Icon(Icons.Outlined.Image, null, Modifier.size(22.dp), tint = colors.textTertiary)
        }
        Column(Modifier.weight(1f, fill = false), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg.value.sp,
                fontWeight = FontWeight.Medium, maxLines = 2, overflow = TextOverflow.Ellipsis)
            if (!description.isNullOrEmpty()) {
                Text(description, color = colors.textSecondary, fontSize = 12.sp, maxLines = descriptionMaxLines, overflow = TextOverflow.Ellipsis)
            }
            if (domain.isNotEmpty()) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                Icon(Icons.Outlined.Link, null, Modifier.size(12.dp), tint = colors.textTertiary)
                Text(domain, color = colors.textTertiary, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

/** A vote option for [VoteMessage]. */
data class FlareVoteOption(val text: String, val pct: Int? = null)

/** vote — a title over option rows with proportional bars; emits [onSelect]. */
@Composable
fun VoteMessage(
    title: String,
    options: List<FlareVoteOption> = emptyList(),
    total: String? = null,
    onSelect: ((FlareVoteOption, Int) -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val colors = flareColors()
    Column(
        modifier.widthIn(min = 220.dp).padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacing2sm),
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs)) {
            Icon(Icons.Outlined.BarChart, null, Modifier.size(16.dp), tint = colors.textPrimary)
            Text(title, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg.value.sp, fontWeight = FontWeight.SemiBold)
        }
        options.forEachIndexed { i, o ->
            Box(
                Modifier.fillMaxWidth().heightIn(min = FlareSizes.touchTarget).clip(RoundedCornerShape(7.dp)).background(colors.textPrimary.copy(alpha = 0.08f))
                    .onClickIf(if (onSelect != null) ({ onSelect(o, i) }) else null),
            ) {
                if (o.pct != null) Box(Modifier.fillMaxWidth((o.pct.coerceIn(0, 100)) / 100f).height(FlareSizes.touchTarget)
                    .background(colors.primary.copy(alpha = 0.16f)))
                Row(Modifier.fillMaxWidth().heightIn(min = FlareSizes.touchTarget).padding(horizontal = FlareSizes.spacing2sm), verticalAlignment = Alignment.CenterVertically) {
                    Text(o.text, color = colors.textPrimary, fontSize = 13.sp, modifier = Modifier.weight(1f))
                    if (o.pct != null) Text("${o.pct}%", color = colors.textSecondary, fontSize = 12.sp)
                }
            }
        }
        if (!total.isNullOrEmpty()) Text(total, color = colors.textTertiary, fontSize = 11.sp)
    }
}

/** task — checkbox + title (struck through when done) + meta; emits [onToggle]. */
@Composable
fun TaskMessage(title: String, meta: String? = null, done: Boolean = false, onToggle: (() -> Unit)? = null, modifier: Modifier = Modifier) {
    val colors = flareColors()
    // With [onToggle] the box is a checkbox named by the task title, holding the done state, in a
    // 48 dp target. The target adds 14 dp around the 20 dp box; a negative gap takes that margin back
    // on the title side so the title keeps its 10 dp distance from the box.
    val toggles = onToggle != null
    Row(
        modifier.widthIn(min = 220.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(if (toggles) (10 - 14).dp else FlareSizes.spacing2sm),
    ) {
        FlareIconControl(
            label = title,
            onClick = onToggle,
            checked = done,
            role = Role.Checkbox,
            shape = RoundedCornerShape(FlareSizes.radiusSm),
            minSize = if (toggles) FlareSizes.touchTarget else 0.dp,
        ) {
            Box(
                Modifier.size(20.dp).clip(RoundedCornerShape(FlareSizes.radiusSm))
                    .then(if (done) Modifier.background(colors.primary) else Modifier.border(1.5.dp, colors.borderPrimary, RoundedCornerShape(FlareSizes.radiusSm))),
                contentAlignment = Alignment.Center,
            ) { if (done) Icon(Icons.Rounded.Check, null, Modifier.size(13.dp), tint = Color.White) }
        }
        Column(Modifier.weight(1f, fill = false)) {
            Text(
                title,
                color = if (done) colors.textTertiary else colors.textPrimary,
                fontSize = FlareSizes.fontSizeLg.value.sp, fontWeight = FontWeight.Medium,
                textDecoration = if (done) TextDecoration.LineThrough else null,
                // The checkbox already carries the title as its name.
                modifier = if (toggles) Modifier.clearAndSetSemantics {} else Modifier,
            )
            if (!meta.isNullOrEmpty()) Text(meta, color = colors.textTertiary, fontSize = 11.sp)
        }
    }
}

/** sticker — a bare, larger glyph (no bubble); emits [onTap]. */
@Composable
fun StickerMessage(
    emoji: String = "", onTap: (() -> Unit)? = null,
    url: String? = null, packageId: String? = null, stickerId: String? = null,
    width: Int? = null, height: Int? = null,
) {
    Box(Modifier.onClickIf(onTap)) {
        if (url != null || stickerId != null) {
            FlareStickerPackMessage(stickerId = stickerId.orEmpty(), packageId = packageId,
                url = url, width = width, height = height)
        } else EmojiMessage(emoji)
    }
}

/** emoji — a bare, large emoji (no bubble); emits [onTap]. */
@Composable
fun EmojiMessage(emoji: String = "🎉", onTap: (() -> Unit)? = null) {
    Box(Modifier.onClickIf(onTap)) { FlareEmojiPackMessage(emoji) }
}

@Composable
internal fun messageTextRole(): FlareTextRole = if (flareCompactOverlays()) FlareTextRoles.MessageMobile else FlareTextRoles.Message

/** Plain notice shared by system events, recalls and deletions. */
@Composable
fun SystemMessage(text: String) {
    val colors = flareColors()
    Text(
        text, color = colors.messageMetaForeground, fontSize = FlareTextRoles.Caption.fontSize,
        lineHeight = FlareTextRoles.Caption.fontSize * FlareTextRoles.Caption.lineHeight,
        textAlign = androidx.compose.ui.text.style.TextAlign.Center,
        modifier = Modifier.fillMaxWidth().padding(horizontal = FlareSizes.spacingMd, vertical = 7.dp),
    )
}

// blend a translucent color over an opaque base (for the location map tint)
private fun Color.compositeOverColor(base: Color): Color {
    val a = alpha
    return Color(
        red = red * a + base.red * (1 - a),
        green = green * a + base.green * (1 - a),
        blue = blue * a + base.blue * (1 - a),
        alpha = 1f,
    )
}
