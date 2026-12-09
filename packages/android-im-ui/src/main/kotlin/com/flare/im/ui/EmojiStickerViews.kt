package com.flare.im.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import java.io.ByteArrayOutputStream
import java.net.URL
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.SentimentSatisfiedAlt
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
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
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.Placeholder
import androidx.compose.ui.text.PlaceholderVerticalAlign
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.foundation.text.appendInlineContent
import androidx.compose.foundation.text.InlineTextContent
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.fillMaxSize
import coil.ImageLoader
import coil.compose.AsyncImage
import coil.compose.SubcomposeAsyncImage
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
    val bitmap by produceState<Bitmap?>(null, assetPath, previewBytes?.contentHashCode(), remoteUrl, revision) {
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
    val loader = rememberFlareEmojiStickerLoader()
    val packKey = resolvePackKey(emoji)

    if (packKey != null) {
        val label = if (loaded) FlareEmojiStickerCatalog.emojiBracketLabel(packKey, locale) else "[$packKey]"
        SubcomposeAsyncImage(
            model = FlareEmojiStickerCatalog.emojiAssetUri(packKey),
            imageLoader = loader,
            contentDescription = label,
            modifier = Modifier.size(120.dp),
            error = {
                Box(Modifier.size(120.dp), contentAlignment = Alignment.Center) {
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
    val maxSide = 120
    var w = if ((width ?: 0) > 0) width!! else 68
    var h = if ((height ?: 0) > 0) height!! else 68
    if (w > maxSide || h > maxSide) {
        val scale = maxSide.toDouble() / (if (w > h) w else h)
        w = (w * scale).toInt()
        h = (h * scale).toInt()
    }

    val context = LocalContext.current
    val revision by FlareEmojiStickerCatalog.revision.collectAsState()
    val sources = remember(stickerId, packageId, url, revision) { flareStickerSources(stickerId, packageId, url) }
    // The next source once one fails to load; past the last, the placeholder.
    var failed by remember(sources) { mutableIntStateOf(0) }
    val source = sources.getOrNull(failed)
    val placeholder = @Composable {
        Box(
            Modifier
                .size(w.dp, h.dp)
                .clip(RoundedCornerShape(FlareSizes.radiusLg))
                .background(colors.bgHover)
                .border(1.dp, colors.borderPrimary, RoundedCornerShape(FlareSizes.radiusLg)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.Outlined.SentimentSatisfiedAlt, contentDescription = null, tint = colors.textSecondary)
        }
    }
    if (source == null) {
        placeholder()
        return
    }
    SubcomposeAsyncImage(
        // A URL the message carries is someone else's file: decoded no larger than [REMOTE_STICKER_MAX_PX] a side (smaller
        // ones at their own size), so one huge image cannot exhaust memory. The pack's own stickers decode at their size.
        model = remember(source) {
            val size = if (source.startsWith("http")) Size(REMOTE_STICKER_MAX_PX, REMOTE_STICKER_MAX_PX) else Size.ORIGINAL
            ImageRequest.Builder(context).data(source).size(size).precision(Precision.INEXACT).build()
        },
        imageLoader = rememberFlareEmojiStickerLoader(),
        contentDescription = flareStrings().sticker,
        modifier = Modifier.size(w.dp, h.dp),
        loading = { placeholder() },
        error = { placeholder() },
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

/**
 * Composer emoji-pack + sticker picker. One tab for the emoji pack plus one per
 * sticker pack; taps emit [onInsertEmoji] (`key` to insert as `[key]`) or
 * [onSendSticker] (`packageId`, `stickerId`).
 */
@Suppress("NAME_SHADOWING")
@Composable
fun FlareEmojiStickerPicker(
    onInsertEmoji: ((String) -> Unit)? = null,
    onSendSticker: ((packageId: String, stickerId: String) -> Unit)? = null,
    emojiLabel: String? = null,
    modifier: Modifier = Modifier,
) {
    val strings = flareStrings()
    val emojiLabel = emojiLabel ?: strings.emojiStickerPickerEmoji
    val colors = flareColors()
    val loaded = rememberCatalogLoaded()
    val revision by FlareEmojiStickerCatalog.revision.collectAsState()
    var tab by remember { mutableStateOf(0) }

    if (!loaded) {
        Box(modifier.fillMaxWidth().height(300.dp), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(
                Modifier.size(FlareSizes.iconSizeLg).semantics { contentDescription = strings.emojiStickerPickerLoading },
                color = colors.textTertiary,
                strokeWidth = 2.dp,
            )
        }
        return
    }

    val packs = remember(revision) { FlareEmojiStickerCatalog.stickerPacks }
    val current = tab.coerceIn(0, packs.size)

    Column(modifier.fillMaxWidth().height(300.dp)) {
        Box(Modifier.weight(1f)) {
            if (current == 0) {
                // Vue's grid: 52 cells from the start edge, 10 apart across and 8 down, a 36 glyph in each.
                LazyVerticalGrid(
                    columns = GridCells.FixedSize(52.dp),
                    contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = FlareSizes.spacingMd, vertical = FlareSizes.spacing2sm),
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm, Alignment.Start),
                    verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                ) {
                    // Vue's section heading over the grid: 12, semibold, tertiary.
                    item(span = { GridItemSpan(maxLineSpan) }) {
                        Text(strings.emojiStickerPickerAll, color = colors.textTertiary, fontSize = FlareSizes.fontSizeSm.value.sp,
                            fontWeight = FontWeight.SemiBold, modifier = Modifier.padding(horizontal = FlareSizes.spacing3xs))
                    }
                    items(FlareEmojiStickerCatalog.emojiKeys) { key ->
                        val preview = FlareEmojiStickerCatalog.emojiStaticPreviewBytes(key)
                        FlareStaticCatalogImage(
                            assetPath = if (preview == null) "${FlareEmojiStickerCatalog.ASSET_ROOT}/emoji/$key.webp" else null,
                            previewBytes = preview,
                            remoteUrl = FlareEmojiStickerCatalog.emojiRuntimeUri(key),
                            contentDescription = key,
                            modifier = Modifier
                                .size(52.dp)
                                .clip(RoundedCornerShape(FlareSizes.radiusLg))
                                .clickable { onInsertEmoji?.invoke(key) }
                                .padding(FlareSizes.spacingSm),
                        )
                    }
                }
            } else {
                val pack = packs[current - 1]
                LazyVerticalGrid(
                    columns = GridCells.Adaptive(84.dp),
                    contentPadding = androidx.compose.foundation.layout.PaddingValues(FlareSizes.spacing2sm),
                    horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                    verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingSm),
                ) {
                    items(pack.stickerIds) { id ->
                        val preview = FlareEmojiStickerCatalog.stickerStaticPreviewBytes(id, pack.id)
                        FlareStaticCatalogImage(
                            assetPath = if (preview == null) "${FlareEmojiStickerCatalog.ASSET_ROOT}/stickers/${FlareEmojiStickerCatalog.stickerSubdirForPackageId(pack.id)}/$id.webp" else null,
                            previewBytes = preview,
                            remoteUrl = FlareEmojiStickerCatalog.stickerRuntimeUri(id, pack.id),
                            contentDescription = id,
                            modifier = Modifier
                                .size(76.dp)
                                .clip(RoundedCornerShape(FlareSizes.radiusMd))
                                .clickable { onSendSticker?.invoke(pack.id, id) }
                                .padding(FlareSizes.spacingXs),
                        )
                    }
                }
            }
        }
        // Vue's tab bar: round tabs, the emoji glyph first and each pack's first sticker after it, the chosen one tinted.
        FlareHairline()
        Row(
            Modifier
                .fillMaxWidth()
                .background(colors.bgPrimary)
                .padding(horizontal = FlareSizes.spacing2sm, vertical = FlareSizes.spacingXs),
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val labels = listOf(emojiLabel) + packs.map { it.title }
            labels.forEachIndexed { i, label ->
                val selected = i == current
                Box(
                    Modifier.size(40.dp).clip(CircleShape)
                        .selectable(selected = selected, role = Role.Tab) { tab = i }
                        .semantics { contentDescription = label },
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        Modifier.size(36.dp).clip(CircleShape)
                            .background(if (selected) colors.bgSelected else colors.bgSecondary)
                            .border(2.dp, if (selected) colors.borderSelected else androidx.compose.ui.graphics.Color.Transparent, CircleShape),
                        contentAlignment = Alignment.Center,
                    ) {
                        val pack = packs.getOrNull(i - 1)
                        val first = pack?.stickerIds?.firstOrNull()
                        if (pack == null || first == null) FlareIcon("emoji", size = FlareSizes.iconSizeMd, tint = if (selected) colors.primaryText else colors.textSecondary)
                        else FlareStaticCatalogImage(
                            assetPath = "${FlareEmojiStickerCatalog.ASSET_ROOT}/stickers/${FlareEmojiStickerCatalog.stickerSubdirForPackageId(pack.id)}/$first.webp"
                                .takeIf { FlareEmojiStickerCatalog.stickerStaticPreviewBytes(first, pack.id) == null },
                            previewBytes = FlareEmojiStickerCatalog.stickerStaticPreviewBytes(first, pack.id),
                            remoteUrl = FlareEmojiStickerCatalog.stickerRuntimeUri(first, pack.id),
                            contentDescription = null,
                            modifier = Modifier.size(30.dp).clip(CircleShape),
                        )
                    }
                }
            }
        }
    }
}
