package com.flare.im.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.ByteArrayOutputStream
import java.net.URL
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.SentimentSatisfiedAlt
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.Placeholder
import androidx.compose.ui.text.PlaceholderVerticalAlign
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.foundation.text.InlineTextContent
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.fillMaxSize
import coil.ImageLoader
import coil.compose.AsyncImagePainter
import coil.compose.SubcomposeAsyncImage
import coil.compose.SubcomposeAsyncImageContent
import coil.request.ImageRequest
import coil.size.Precision
import coil.size.Size
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val bracketKey = Regex("^\\[([a-z][a-z0-9_]*)]$")
private val bareKey = Regex("^([a-z][a-z0-9_]*)$")
private val emojiToken = Regex("\\[([a-z][a-z0-9_]*)]")

/** One `[key]` emoji-pack token inside plain text: its UTF-16 range [start, end) and its key. */
internal data class FlareInlineEmojiRun(val start: Int, val end: Int, val key: String)

/**
 * The `[key]` tokens in [text] that name a bundled emoji ([isKnown]), in order (Vue `splitPlainTextForEmojiDisplay`).
 * An unknown key is not a run: it stays the bracket text it is.
 */
internal fun flareInlineEmojiRuns(text: String, isKnown: (String) -> Boolean): List<FlareInlineEmojiRun> =
    emojiToken.findAll(text).mapNotNull { match ->
        val key = match.groupValues[1]
        if (isKnown(key)) FlareInlineEmojiRun(match.range.first, match.range.last + 1, key) else null
    }.toList()

/** Whether [text] may hold an emoji-pack token at all; text without one never loads the catalog. */
internal fun flareMayHoldEmojiTokens(text: String): Boolean = emojiToken.containsMatchIn(text)

/** The inline-content id a text body draws [key]'s emoji under. */
internal fun flareInlineEmojiId(key: String): String = "flare-emoji:$key"

private fun resolvePackKey(raw: String): String? {
    val t = raw.trim()
    bracketKey.find(t)?.let { return it.groupValues[1] }
    bareKey.find(t)?.let { return it.groupValues[1] }
    return null
}

/** A text body is an animated standalone emoji only when its entire trimmed
 * wire value is one known bracket token. Inline/mixed tokens stay static. */
internal fun flareLoneEmojiPackKey(text: String): String? {
    val key = bracketKey.matchEntire(text.trim())?.groupValues?.getOrNull(1) ?: return null
    return key.takeIf(FlareEmojiStickerCatalog::hasEmojiKey)
}

/** Remembers a Coil loader that animates webp, keyed on the application context. */
@Composable
internal fun rememberFlareEmojiStickerLoader(): ImageLoader {
    val ctx = LocalContext.current.applicationContext
    return remember(ctx) { flareEmojiStickerImageLoader(ctx) }
}

@Composable
internal fun rememberCatalogLoaded(): Boolean {
    val ctx = LocalContext.current.applicationContext
    var loaded by remember { mutableStateOf(FlareEmojiStickerCatalog.isLoaded) }
    LaunchedEffect(Unit) {
        FlareEmojiStickerCatalog.ensureLoaded(ctx)
        loaded = true
    }
    return loaded
}

private const val staticImageByteBudget = 8 * 1024 * 1024

private fun readBounded(url: String): ByteArray? {
    val connection = URL(url).openConnection().apply {
        connectTimeout = 5_000
        readTimeout = 8_000
        useCaches = true
    }
    val expected = connection.contentLengthLong
    if (expected > staticImageByteBudget) return null
    return connection.getInputStream().use { input ->
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(16 * 1024)
        var total = 0
        while (true) {
            val count = input.read(buffer)
            if (count < 0) break
            total += count
            if (total > staticImageByteBudget) return null
            output.write(buffer, 0, count)
        }
        output.toByteArray()
    }
}

@Composable
private fun FlareStaticCatalogImage(
    assetPath: String?,
    previewBytes: ByteArray?,
    remoteUrl: String? = null,
    contentDescription: String?,
    modifier: Modifier,
    fallback: @Composable () -> Unit = {},
) {
    val context = LocalContext.current.applicationContext
    val revision by FlareEmojiStickerCatalog.revision.collectAsState()
    // Discard the old clickable frame immediately when a recycled cell gets a new source.
    val bitmap by key(assetPath, previewBytes?.contentHashCode(), remoteUrl, revision) {
        produceState<Bitmap?>(null) {
        value = withContext(Dispatchers.IO) {
            previewBytes
                ?.takeIf { it.isNotEmpty() && it.size <= staticImageByteBudget }
                ?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
                ?: assetPath?.takeIf(String::isNotBlank)?.let { path ->
                    runCatching { context.assets.open(path).use(BitmapFactory::decodeStream) }.getOrNull()
                }
                ?: remoteUrl
                    ?.takeIf { it.startsWith("https://") || it.startsWith("http://") }
                    ?.let(::readBounded)
                    ?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        }
        }
    }
    val frame = bitmap
    if (frame != null) {
        androidx.compose.foundation.Image(
            bitmap = frame.asImageBitmap(),
            contentDescription = contentDescription,
            modifier = modifier,
        )
    } else {
        fallback()
    }
}

@Composable
private fun currentLocaleTag(): String =
    LocalConfiguration.current.locales.get(0)?.toLanguageTag() ?: "en"

internal fun stickerMessageSize(width: Int? = null, height: Int? = null): DpSize {
    val side = FlareSizes.componentMessageStickerPlaceholderSize
    if (width == null || width <= 0 || height == null || height <= 0) return DpSize(side, side)
    val scale = minOf(
        FlareSizes.componentMessageStickerPixelScale,
        FlareSizes.componentMessageStickerSize.value / maxOf(width, height),
    )
    return DpSize((width * scale).dp, (height * scale).dp)
}

@Composable
private fun StickerMessageImage(
    source: String,
    description: String,
    loading: @Composable () -> Unit,
    error: @Composable () -> Unit = loading,
    onError: ((AsyncImagePainter.State.Error) -> Unit)? = null,
) {
    val context = LocalContext.current
    SubcomposeAsyncImage(
        model = remember(context, source) {
            // Keep pack pixels intact. Bound remote decodes without enlarging small images.
            val size = if (source.startsWith("http", ignoreCase = true)) {
                Size(REMOTE_STICKER_MAX_PX, REMOTE_STICKER_MAX_PX)
            } else Size.ORIGINAL
            ImageRequest.Builder(context).data(source).size(size).precision(Precision.INEXACT).build()
        },
        imageLoader = rememberFlareEmojiStickerLoader(),
        contentDescription = description,
        loading = { loading() },
        error = { error() },
        onError = onError,
        success = {
            val image = it.result.drawable
            val size = stickerMessageSize(image.intrinsicWidth, image.intrinsicHeight)
            SubcomposeAsyncImageContent(modifier = Modifier.size(size))
        },
    )
}

/**
 * Emoji-pack message body (`[key]` / bare key / a raw unicode emoji). A known
 * pack key renders the animated webp; otherwise the localized `[label]` or a
 * large unicode glyph.
 */
@Composable
fun FlareEmojiPackMessage(emoji: String, isSelf: Boolean = false) {
    val colors = flareColors()
    val loaded = rememberCatalogLoaded()
    val locale = currentLocaleTag()
    val packKey = resolvePackKey(emoji)

    if (packKey != null) {
        val size = stickerMessageSize()
        val label = if (loaded) FlareEmojiStickerCatalog.emojiBracketLabel(packKey, locale) else "[$packKey]"
        StickerMessageImage(
            source = FlareEmojiStickerCatalog.emojiAssetUri(packKey),
            description = label,
            loading = { Box(Modifier.size(size)) },
            error = {
                Box(Modifier.size(size), contentAlignment = Alignment.Center) {
                    Text(label, color = colors.textSecondary, fontSize = 20.sp, fontWeight = FontWeight.Medium)
                }
            },
        )
        return
    }
    Text(emoji, fontSize = 48.sp)
}

/**
 * Where a sticker message's image is read from, best first: the registered or bundled animation for [stickerId], then
 * the message's own [url] (http(s) only). An id or pack that is not a plain file name never becomes an asset path.
 */
private const val REMOTE_STICKER_MAX_PX = 1024

internal fun flareStickerSources(stickerId: String, packageId: String?, url: String?): List<String> {
    val sid = stickerId.trim()
    val net = url?.trim().orEmpty()
    val bundled = sid.takeIf {
        FlareEmojiStickerCatalog.safeComponent(it) &&
            FlareEmojiStickerCatalog.safeComponent(FlareEmojiStickerCatalog.stickerSubdirForPackageId(packageId))
    }
    return listOfNotNull(
        bundled?.let { FlareEmojiStickerCatalog.stickerAssetUri(it, packageId) },
        net.takeIf { it.startsWith("https://") || it.startsWith("http://") },
    ).distinct()
}

/**
 * Sticker message body — the pack sticker by `packageId` + `stickerId` (registered or bundled), falling back to the
 * network [url], then a placeholder. It animates: the kit's animated loader, decoded at the image's own size (a
 * multi-frame GIF scaled down while decoding can fail on its later frames).
 */
@Composable
fun FlareStickerPackMessage(
    stickerId: String,
    packageId: String? = null,
    url: String? = null,
    width: Int? = null,
    height: Int? = null,
    isSelf: Boolean = false,
) {
    val colors = flareColors()
    val boxSize = stickerMessageSize(width, height)

    val revision by FlareEmojiStickerCatalog.revision.collectAsState()
    val sources = remember(stickerId, packageId, url, revision) { flareStickerSources(stickerId, packageId, url) }
    // The next source once one fails to load; past the last, the placeholder.
    var failed by remember(sources) { mutableIntStateOf(0) }
    val source = sources.getOrNull(failed)
    val placeholder = @Composable {
        Box(
            Modifier
                .size(boxSize)
                .clip(RoundedCornerShape(FlareSizes.radiusLg))
                .background(colors.bgHover)
                .border(1.dp, colors.borderPrimary, RoundedCornerShape(FlareSizes.radiusLg)),
            contentAlignment = Alignment.Center,
        ) {
            if (source == null) {
                val failure = flareStrings().stickerLoadFailed
                Text(failure, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm,
                    modifier = Modifier.clearAndSetSemantics { role = Role.Image; contentDescription = failure })
            } else Icon(Icons.Outlined.SentimentSatisfiedAlt, contentDescription = null, tint = colors.textSecondary)
        }
    }
    if (source == null) {
        placeholder()
        return
    }
    StickerMessageImage(
        source = source,
        description = flareStrings().sticker,
        loading = placeholder,
        onError = { failed += 1 },
    )
}

// --- inline `[key]` emoji inside plain text: see [flareInlineEmojiRuns] and TextMessage ---------------

/**
 * The inline emoji a text body draws for [keys]: each bundled webp in a square of the text's 1.72 em (Vue
 * `PlainTextEmojiRich`), centred on the line. The token stays the text underneath, so selection, copy and the
 * mention and link ranges keep their offsets.
 */
@Composable
internal fun rememberFlareInlineEmojiContent(keys: Set<String>): Map<String, InlineTextContent> {
    val revision by FlareEmojiStickerCatalog.revision.collectAsState()
    return remember(keys, revision) {
        keys.associate { key ->
            flareInlineEmojiId(key) to InlineTextContent(Placeholder(1.72.em, 1.72.em, PlaceholderVerticalAlign.TextCenter)) {
                val preview = FlareEmojiStickerCatalog.emojiStaticPreviewBytes(key)
                FlareStaticCatalogImage(
                    assetPath = if (preview == null) "${FlareEmojiStickerCatalog.ASSET_ROOT}/emoji/$key.webp" else null,
                    previewBytes = preview,
                    remoteUrl = FlareEmojiStickerCatalog.emojiRuntimeUri(key),
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize(),
                )
            }
        }
    }
}

/** The lab picker opens with three rows of familiar faces. Keep the remaining catalog and runtime order. */
private val leadingEmoji = listOf(
    "smiling_face", "face_with_tears_of_joy", "grinning_face_with_big_eyes", "winking_face",
    "smiling_face_with_open_hands", "smiling_face_with_hearts", "thinking_face", "red_heart",
    "partying_face", "smiling_face_with_sunglasses", "beaming_face_with_smiling_eyes", "rolling_on_the_floor_laughing",
    "smiling_face_with_smiling_eyes", "grinning_face_with_smiling_eyes", "face_blowing_a_kiss", "smirking_face",
    "face_with_open_mouth", "loudly_crying_face", "face_holding_back_tears", "saluting_face",
    "squinting_face_with_tongue", "grinning_squinting_face", "expressionless_face", "grinning_cat",
).withIndex().associate { (index, key) -> key to index }

/** The two sections shown by the composer. Searches use the Chinese resource name in every locale. */
internal data class EmojiPickerSections(val recent: List<String>, val keys: List<String>)

internal fun emojiPickerSections(
    recent: List<String>,
    available: List<String>,
    query: String,
): EmojiPickerSections {
    val ordered = available.sortedBy { leadingEmoji[it] ?: leadingEmoji.size }
    val term = query.trim()
    if (term.isEmpty()) {
        val visible = flareVisibleRecentEmoji(recent, available).take(FLARE_EMOJI_RECENT_MAX)
        return EmojiPickerSections(visible, ordered)
    }
    val matches = ordered.filter { key ->
        key.contains(term, ignoreCase = true) || FlareEmojiStickerCatalog.emojiLabel(key, "zh-Hans").contains(term)
    }
    return EmojiPickerSections(emptyList(), matches)
}

/**
 * Composer emoji-pack + sticker picker. The host supplies [recentEmojiKeys] as a snapshot on open.
 * Taps emit [onInsertEmoji] (a key to insert as `[key]`) or [onSendSticker] (package id and sticker id).
 * When sending is unavailable the sticker packs remain visible with their actions disabled.
 */
@Composable
fun FlareEmojiStickerPicker(
    onDismiss: () -> Unit,
    onInsertEmoji: ((String) -> Unit)? = null,
    onSendSticker: ((packageId: String, stickerId: String) -> Unit)? = null,
    emojiLabel: String? = null,
    modifier: Modifier = Modifier,
    recentEmojiKeys: List<String> = emptyList(),
    /** Apply the send restriction to stickers only. Emoji and pack tabs remain interactive. */
    stickerDisabledReason: String? = null,
) {
    val strings = flareStrings()
    val revision by FlareEmojiStickerCatalog.revision.collectAsState()
    val loaded = rememberCatalogLoaded()
    val packs = remember(loaded, revision) { FlareEmojiStickerCatalog.stickerPacks }
    var stickers by remember { mutableStateOf(false) }
    var packId by remember { mutableStateOf<String?>(null) }
    val current = packs.firstOrNull { it.id == packId } ?: packs.firstOrNull()
    Column(
        modifier.fillMaxWidth().height(FlareSizes.componentEmojiPanelHeight)
            .padding(start = FlareSizes.spacing2md, end = FlareSizes.spacing2md, top = FlareSizes.spacing2sm, bottom = FlareSizes.spacing2md),
        verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs),
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Row(Modifier.weight(1f)) {
                PickerTab(emojiLabel ?: strings.emojiStickerPickerEmoji, !stickers) { stickers = false }
                PickerTab(strings.sticker, stickers) { stickers = true }
            }
            FlareIconControl(label = strings.emojiPanelCollapse, onClick = onDismiss, minSize = FlareSizes.touchTargetMin) {
                FlareIcon("close", size = FlareSizes.iconSizeMd, tint = flareColors().textSecondary)
            }
        }
        when {
            !loaded -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                BusySpinner(FlareSizes.iconSizeLg, flareColors().textTertiary, strings.emojiStickerPickerLoading)
            }
            !stickers -> EmojiPackGrid(recentEmojiKeys, revision, onInsertEmoji)
            current == null -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(strings.emptyStickerPack, color = flareColors().textSecondary, fontSize = FlareSizes.fontSizeLg)
            }
            else -> {
                if (packs.size > 1) {
                    Row(Modifier.horizontalScroll(rememberScrollState())) {
                        for (pack in packs) PickerTab(pack.title, current.id == pack.id) { packId = pack.id }
                    }
                }
                key(current.id) { StickerPackGrid(current, onSendSticker, stickerDisabledReason) }
            }
        }
    }
}

@Composable
private fun PickerTab(label: String, selected: Boolean, onSelect: () -> Unit) {
    val colors = flareColors()
    Box(
        Modifier.height(FlareSizes.touchTargetMin).clip(RoundedCornerShape(FlareSizes.radiusMd))
            .selectable(selected = selected, role = Role.Tab, onClick = onSelect)
            .semantics { contentDescription = label },
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label, fontSize = FlareSizes.fontSizeMd, fontWeight = FontWeight.Medium,
            color = if (selected) colors.primaryText else colors.textSecondary,
            modifier = Modifier.background(if (selected) colors.bgSelected else colors.bgPrimary, RoundedCornerShape(FlareSizes.radiusMd))
                .padding(horizontal = FlareSizes.spacing2md, vertical = FlareSizes.spacing2xs),
        )
    }
}

@Composable
private fun EmojiPackGrid(recent: List<String>, revision: Int, onInsertEmoji: ((String) -> Unit)?) {
    val strings = flareStrings()
    var draft by remember { mutableStateOf(TextFieldValue()) }
    var query by remember { mutableStateOf("") }
    val sections = remember(recent, revision, query) {
        emojiPickerSections(recent, FlareEmojiStickerCatalog.emojiKeys, query)
    }
    Column {
        SearchBar(
            value = draft,
            onValueChange = { next ->
                draft = next
                next.flareCommittedSearchQuery()?.let { query = it }
            },
            placeholder = strings.searchEmoji,
            compact = true,
        )
        if (sections.keys.isEmpty()) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(strings.noMatchingEmoji, color = flareColors().textSecondary, fontSize = FlareSizes.fontSizeLg)
            }
        } else {
            // A new query starts at its first match even if the full catalog had been scrolled.
            val heading = if (query.isEmpty()) strings.emojiAll else strings.emojiSearchResults
            key(query) { EmojiResultsGrid(sections, heading, onInsertEmoji) }
        }
    }
}

@Composable
private fun EmojiResultsGrid(sections: EmojiPickerSections, heading: String, onInsertEmoji: ((String) -> Unit)?) {
    val strings = flareStrings()
    val locale = currentLocaleTag()
    val colors = flareColors()
    fun LazyGridScope.section(title: String, keys: List<String>) {
        if (keys.isEmpty()) return
        item(span = { GridItemSpan(maxLineSpan) }) {
            Text(
                title, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm,
                fontWeight = FontWeight.Medium, modifier = Modifier.padding(vertical = FlareSizes.spacingSm),
            )
        }
        items(keys) { key ->
            val preview = FlareEmojiStickerCatalog.emojiStaticPreviewBytes(key)
            Box(
                Modifier.fillMaxWidth().height(FlareSizes.touchTargetMin).clip(RoundedCornerShape(FlareSizes.radiusLg))
                    .clickable(enabled = onInsertEmoji != null, role = Role.Button) { onInsertEmoji?.invoke(key) },
                contentAlignment = Alignment.Center,
            ) {
                FlareStaticCatalogImage(
                    assetPath = if (preview == null) "${FlareEmojiStickerCatalog.ASSET_ROOT}/emoji/$key.webp" else null,
                    previewBytes = preview,
                    remoteUrl = FlareEmojiStickerCatalog.emojiRuntimeUri(key),
                    contentDescription = FlareEmojiStickerCatalog.emojiLabel(key, locale),
                    modifier = Modifier.size(31.dp),
                )
            }
        }
    }
    LazyVerticalGrid(
        // Eight columns at 390–400 dp. Narrow panes keep the minimum tap target.
        columns = GridCells.Adaptive(FlareSizes.touchTargetMin),
    ) {
        section(strings.emojiRecent, sections.recent)
        section(heading, sections.keys)
    }
}

@Composable
private fun StickerPackGrid(pack: FlareStickerPack, onSendSticker: ((String, String) -> Unit)?, disabledReason: String?) {
    val strings = flareStrings()
    val colors = flareColors()
    val send by rememberUpdatedState(onSendSticker.takeIf { disabledReason == null })
    Column {
        if (disabledReason == null) Text(
            strings.stickerTapToSend, color = colors.textSecondary, fontSize = FlareSizes.fontSizeSm,
            modifier = Modifier.padding(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacingSm),
        )
        LazyVerticalGrid(
            columns = GridCells.Adaptive(FlareComposerPanelRowHeight + FlareSizes.spacingSm),
            contentPadding = PaddingValues(FlareSizes.spacing2sm),
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
            verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
        ) {
            items(pack.stickerIds) { id ->
                Box(Modifier.size(FlareComposerPanelRowHeight)) {
                    StickerPreview(
                        pack, id, description = "${pack.title} $id",
                        modifier = Modifier.fillMaxSize().clip(RoundedCornerShape(FlareSizes.radiusMd))
                            .flareDimmed(if (send == null) FlareOpacity.disabled else 1f)
                            .composerDisabledReason(disabledReason)
                            .clickable(enabled = send != null, role = Role.Button, onClickLabel = strings.stickerTapToSend.takeIf { send != null }) {
                                send?.invoke(pack.id, id)
                            }
                            .padding(FlareSizes.spacingXs),
                    )
                }
            }
        }
    }
}

@Composable
private fun StickerPreview(pack: FlareStickerPack, id: String, description: String?, modifier: Modifier) {
    val preview = FlareEmojiStickerCatalog.stickerStaticPreviewBytes(id, pack.id)
    val subdir = FlareEmojiStickerCatalog.stickerSubdirForPackageId(pack.id)
    FlareStaticCatalogImage(
        assetPath = if (preview == null) "${FlareEmojiStickerCatalog.ASSET_ROOT}/stickers/$subdir/$id.webp" else null,
        previewBytes = preview,
        remoteUrl = FlareEmojiStickerCatalog.stickerRuntimeUri(id, pack.id),
        contentDescription = description,
        modifier = modifier,
    )
}
