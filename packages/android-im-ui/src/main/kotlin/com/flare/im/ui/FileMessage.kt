package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

/** The type a file's [name] ends in, as a file card shows it (`PDF`): one to five letters or digits after the last dot, else null. */
fun flareFileExtension(name: String): String? =
    Regex("\\.([A-Za-z0-9]{1,5})$").find(name.trim())?.groupValues?.get(1)?.uppercase()

/** The size and type beneath the filename. The download control shows its state. */
internal fun fileMessageSubtitle(size: String, ext: String?): String =
    listOfNotNull(size, ext).filter { it.isNotBlank() }.joinToString(" · ")

/**
 * file — icon / name / size · type, and a trailing download key; emits [onOpen] (the card). The key is there only
 * with [onDownload] and follows [downloadState] ([mediaDownloadKey]): a download, a ring while the file downloads,
 * and once it is saved on this device a folder that calls [onReveal] (the host shows the file in its folder). The
 * key is a named button with a 44 dp target. Override the leading [icon] slot to show a per-file-type glyph.
 */
@Composable
fun FileMessage(
    name: String,
    size: String = "",
    ext: String? = null,
    icon: (@Composable () -> Unit)? = null,
    onOpen: (() -> Unit)? = null,
    onDownload: (() -> Unit)? = null,
    downloadState: FlareMediaDownloadState? = null,
    onReveal: (() -> Unit)? = null,
) {
    val colors = flareColors()
    val strings = flareStrings()
    val downloading = onDownload != null && downloadState?.isDownloading == true
    val key = mediaDownloadKey(strings, canDownload = onDownload != null, downloading = downloading,
        saved = downloadState?.isSaved == true, canReveal = onReveal != null, locateLabel = mediaLocateLabel())
    FlareMessageCardShell(card = true, quote = LocalFlareCardQuote.current, padded = false, flat = true, maxWidth = 316.dp) { fill ->
        Column(fill.padding(1.dp).padding(
            start = 5.dp, end = FlareSizes.spacingSm, top = FlareSizes.spacing2xs, bottom = FlareSizes.spacing2xs,
        )) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2xs / 2),
            ) {
                // Opening the file and saving it are separate actions with disjoint hit areas.
                FileDetails(name, size, ext, icon, onOpen, Modifier.weight(1f))
                if (downloading) {
                    downloadState?.onCancel?.let { cancel ->
                        IconButton("close", strings.mediaCancelSave, onClick = cancel)
                    }
                    Box(Modifier.size(FlareSizes.touchTargetMin)) {
                        DownloadProgressRing(downloadState?.progressPct ?: 0, tint = colors.primaryText, ringSize = FlareSizes.iconSizeMd, showPercent = false)
                    }
                } else if (key != null) {
                    FlareIconControl(
                        label = key.label, onClick = if (key.id == "reveal") onReveal else onDownload,
                        minSize = FlareSizes.touchTargetMin,
                        modifier = Modifier.background(colors.bgTertiary, CircleShape),
                    ) {
                        Icon(flareIconVector(key.icon), null, Modifier.size(FlareSizes.iconSizeMd), tint = colors.primaryText)
                    }
                }
            }
            MediaDownloadFeedback(downloadState, onDownload)
        }
    }
}

@Composable
private fun FileDetails(
    name: String,
    size: String,
    ext: String?,
    icon: (@Composable () -> Unit)?,
    onOpen: (() -> Unit)?,
    modifier: Modifier,
) {
    val colors = flareColors()
    Row(
        modifier.heightIn(min = 60.dp).clip(RoundedCornerShape(FlareSizes.radiusMd))
            .then(if (onOpen == null) Modifier else Modifier.clickable(onClick = onOpen))
            .padding(FlareSizes.spacingSm),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(11.dp),
    ) {
        if (icon != null) icon() else FileTypeBadge(ext ?: flareFileExtension(name))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FlareSizes.spacingXs)) {
            Text(
                name, color = colors.textPrimary, fontSize = FlareSizes.fontSizeXl, lineHeight = FlareSizes.fontSizeXl * 1.38f,
                fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            val subtitle = fileMessageSubtitle(size, ext)
            if (subtitle.isNotEmpty()) Text(
                subtitle, color = colors.messageMetaForeground, fontSize = FlareSizes.fontSizeSm,
                lineHeight = FlareSizes.fontSizeSm * 1.45f, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

internal fun FlareColors.fileBadgeColors(ext: String?): Pair<Color, Color> =
    tileColors(if (ext.equals("PDF", ignoreCase = true)) FlareTileTone.Red else FlareTileTone.Amber)

/** The 35 dp page fits four letters. The subtitle keeps the full extension. */
internal fun fileBadgeLabel(ext: String): String = ext.uppercase().take(4)

@Composable
private fun FileTypeBadge(ext: String?) {
    val (background, foreground) = flareColors().fileBadgeColors(ext)
    val badge = Modifier.size(FlareSizes.componentListAvatarSize, FlareSizes.touchTargetMin)
        .clip(RoundedCornerShape(5.dp))
    if (ext.isNullOrBlank()) {
        Box(badge.background(background), contentAlignment = Alignment.Center) {
            FlareIcon("file", size = FlareSizes.iconSizeMd, tint = foreground)
        }
        return
    }
    Box(
        badge.documentPaper(background, foreground).padding(bottom = FlareSizes.spacingSm),
        contentAlignment = Alignment.BottomCenter,
    ) {
        Text(fileBadgeLabel(ext), fontSize = FlareSizes.fontSizeXs, lineHeight = FlareSizes.fontSizeXs,
            fontWeight = FontWeight.Bold, color = foreground, maxLines = 1)
    }
}

private fun Modifier.documentPaper(background: Color, ink: Color) = drawWithCache {
    val fold = FlareSizes.spacing2sm.toPx()
    val edge = size.width - fold
    val radius = FlareSizes.radiusXs.toPx()
    val rule = FlareSizes.spacing3xs.toPx()
    val paper = Path().apply {
        moveTo(0f, 0f)
        lineTo(edge, 0f)
        lineTo(size.width, fold)
        lineTo(size.width, size.height)
        lineTo(0f, size.height)
        close()
    }
    onDrawBehind {
        clipPath(paper) {
            drawRect(background)
            drawRoundRect(ink.copy(alpha = 0.22f), Offset(edge, -radius),
                Size(fold + radius, fold + radius), CornerRadius(radius))
            repeat(2) { index ->
                drawRoundRect(ink.copy(alpha = 0.38f), Offset(9.dp.toPx(), (15 + index * 4).dp.toPx()),
                    Size(17.dp.toPx(), rule), CornerRadius(rule))
            }
        }
    }
}
