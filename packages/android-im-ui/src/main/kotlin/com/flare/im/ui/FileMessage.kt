package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow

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
 * key is a named button with a 48 dp target. Override the leading [icon] slot to show a per-file-type glyph.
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
    Column {
        Row(
            // A card of its own width: the key sits at its trailing edge whatever the name's length.
            Modifier.widthIn(min = FlareSizes.componentMediaCardMinWidth).width(IntrinsicSize.Max),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm),
        ) {
            // The open target and the trailing save/locate control are siblings with disjoint bounds.
            Row(
                Modifier.weight(1f).then(if (onOpen == null) Modifier else Modifier.clickable(onClick = onOpen)),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(FlareSizes.spacing2sm),
            ) {
                if (icon != null) icon() else Icon(flareIconVector("file"), null, Modifier.size(FlareSizes.iconSizeMd), tint = colors.primaryText)
                Column(Modifier.weight(1f)) {
                    Text(name, color = colors.textPrimary, fontSize = FlareSizes.fontSizeLg,
                        fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(fileMessageSubtitle(size, ext), color = colors.textTertiary, fontSize = FlareSizes.fontSizeXs,
                        maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
            when {
                downloading -> DownloadProgressRing(downloadState?.progressPct ?: 0, tint = colors.primaryText, ringSize = FlareSizes.iconSizeMd, showPercent = false)
                key?.id == "reveal" -> FlareIconControl(label = key.label, onClick = onReveal) {
                    // The saved file's folder, in the accent on a faint disc: the one thing on the card that goes elsewhere.
                    Box(Modifier.size(FlareSizes.controlHeightSm).clip(CircleShape).background(colors.primary.copy(alpha = FlareOpacity.tintWeak)))
                    Icon(flareIconVector(key.icon), null, Modifier.size(FlareSizes.iconSizeMd), tint = colors.primaryText)
                }
                key != null -> FlareIconControl(label = key.label, onClick = onDownload) {
                    Icon(flareIconVector(key.icon), null, Modifier.size(FlareSizes.iconSizeMd), tint = colors.textTertiary)
                }
            }
        }
        MediaDownloadFeedback(downloadState, onDownload)
    }
}
