package com.flare.im.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage
import coil.compose.AsyncImagePainter

/** Page labels come from the message, even when it is the only picture in the conversation. */
@Composable
internal fun ImageGalleryStrip(items: List<FlareImageGalleryItem>, page: Int, select: (Int) -> Unit) {
    val current = items[page]
    val tint = flareColors().mediaOnStage
    val centered = Arrangement.spacedBy(FlareSizes.spacingSm, Alignment.CenterHorizontally)
    if (current.senderName.isNotBlank() || current.timeLabel.isNotBlank()) {
        Row(
            Modifier.fillMaxWidth().padding(FlareSizes.spacingSm),
            horizontalArrangement = centered,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (current.senderName.isNotBlank()) {
                Text(
                    current.senderName, Modifier.weight(1f, fill = false), color = tint,
                    fontSize = FlareSizes.fontSizeLg, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            if (current.timeLabel.isNotBlank()) {
                Text(current.timeLabel, color = tint, fontSize = FlareSizes.fontSizeSm, maxLines = 1)
            }
        }
    }
    if (items.size < 2) return
    val strip = rememberLazyListState(initialFirstVisibleItemIndex = page)
    LaunchedEffect(page) {
        val layout = strip.layoutInfo
        val tile = layout.visibleItemsInfo.firstOrNull { it.index == page }
        if (tile == null || tile.offset < layout.viewportStartOffset || tile.offset + tile.size > layout.viewportEndOffset) {
            strip.scrollToItem(page)
        }
    }
    val strings = flareStrings()
    LazyRow(
        Modifier.fillMaxWidth().padding(FlareSizes.spacingSm).selectableGroup(),
        state = strip,
        horizontalArrangement = centered,
    ) {
        items(items.size) { index ->
            val position = strings.imagePreviewPosition(index + 1, items.size)
            GalleryThumbnail(items[index], "${strings.imagePreviewOpen} $position", page == index) { select(index) }
        }
    }
}

@Composable
private fun GalleryThumbnail(item: FlareImageGalleryItem, label: String, selected: Boolean, select: () -> Unit) {
    val colors = flareColors()
    val shape = RoundedCornerShape(FlareSizes.radiusMd)
    val outline = if (selected) Modifier.border(1.dp, colors.mediaOnStage, shape) else Modifier
    val source = remember(item) { item.thumbnailSource }
    var failed by remember(source) { mutableStateOf(false) }
    Box(
        Modifier.size(FlareSizes.touchTarget).navigationFocusRing().then(outline)
            .clip(shape).background(colors.mediaStageShade)
            .placeholderBehind(flarePlaceholderImage(item.image.placeholderDataUrl))
            .selectable(selected, role = Role.Tab, onClick = select)
            .semantics { contentDescription = label },
        contentAlignment = Alignment.Center,
    ) {
        if (source == null || failed) {
            FlareIcon("image", size = FlareSizes.iconSizeMd, tint = colors.mediaOnStage)
        } else {
            AsyncImage(
                model = source,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize().flareDimmed(if (selected) 1f else FlareOpacity.muted),
                onState = { failed = it is AsyncImagePainter.State.Error },
            )
        }
    }
}
