package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics

internal val LocalMediaDownloadStates = compositionLocalOf<Map<String, FlareMediaDownloadState>> { emptyMap() }

internal fun mediaLocateLabel(strings: FlareStrings, compact: Boolean): String =
    if (compact) strings.messageActionLocate else strings.showInFolder

@Composable
fun mediaLocateLabel(): String = mediaLocateLabel(flareStrings(), flareCompactOverlays())

internal data class MediaDownloadNotice(val reason: String, val action: String)

internal fun mediaDownloadNotice(state: FlareMediaDownloadState?, strings: FlareStrings): MediaDownloadNotice? =
    when (state?.status) {
        FlareMediaDownloadStatus.Moved -> MediaDownloadNotice(strings.mediaFileMoved, strings.mediaResave)
        FlareMediaDownloadStatus.Failed -> MediaDownloadNotice(strings.mediaDownloadFailed, strings.retry)
        else -> null
    }

/** A failed download stays with its source. Only a deliberate press can start another save. */
@Composable
internal fun MediaDownloadFeedback(
    state: FlareMediaDownloadState?,
    onRetry: (() -> Unit)?,
    modifier: Modifier = Modifier,
    picture: String? = null,
) {
    val notice = mediaDownloadNotice(state, flareStrings()) ?: return
    val colors = flareColors()
    val action = if (onRetry == null) Modifier else Modifier
        .clickable(role = Role.Button, onClickLabel = notice.action, onClick = onRetry)
        .heightIn(min = FlareSizes.touchTargetMin)
    Text(
        listOfNotNull(picture, notice.reason, notice.action.takeIf { onRetry != null }).joinToString(" · "),
        modifier.clip(RoundedCornerShape(FlareSizes.radiusSm)).background(colors.bgElevated)
            .then(action).semantics { liveRegion = LiveRegionMode.Polite }
            .padding(FlareSizes.spacingSm),
        color = colors.errorText,
        fontSize = FlareSizes.fontSizeSm,
    )
}

/** Preserve the source index even if a gallery skipped unavailable images. */
@Composable
internal fun AlbumDownloadFeedback(
    messageId: String, album: FlareImageGroupContent, download: ((FlareMessageContent) -> Unit)?,
) {
    val states = LocalMediaDownloadStates.current
    val strings = flareStrings()
    album.images.forEachIndexed { index, image ->
        val state = states[albumDownloadStateKey(messageId, index)] ?: return@forEachIndexed
        if (state.isDownloading) DownloadProgressRing(state.progressPct, tint = flareColors().primaryText)
        else if (!state.isSaved) MediaDownloadFeedback(
            state, download?.let { save -> { save(image) } },
            picture = strings.messageImageGroupItem(index + 1, album.images.size),
        )
    }
}
