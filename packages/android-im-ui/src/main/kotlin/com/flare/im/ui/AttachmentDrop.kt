package com.flare.im.ui

import android.view.DragEvent
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.draganddrop.dragAndDropTarget
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draganddrop.DragAndDropEvent
import androidx.compose.ui.draganddrop.DragAndDropTarget
import androidx.compose.ui.draganddrop.toAndroidDragEvent

/** Hosts take a temporary URI grant synchronously on drop, then snapshot the files off-thread. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun Modifier.attachmentDrop(enabled: Boolean, receive: (DragEvent) -> Boolean): Modifier {
    val drop by rememberUpdatedState(receive)
    val target = remember {
        object : DragAndDropTarget {
            override fun onDrop(event: DragAndDropEvent) = drop(event.toAndroidDragEvent())
        }
    }
    return if (!enabled) this else dragAndDropTarget(
        shouldStartDragAndDrop = { event ->
            val types = event.toAndroidDragEvent().clipDescription
            types != null && (types.hasMimeType("image/*") || types.hasMimeType("video/*") ||
                types.hasMimeType("application/*") || types.hasMimeType("audio/*") || types.hasMimeType("text/*"))
        },
        target = target,
    )
}
