package com.flare.im.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.SecureFlagPolicy
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal val protectedImageDialogProperties = DialogProperties(
    securePolicy = SecureFlagPolicy.SecureOn,
    usePlatformDefaultWidth = false,
    decorFitsSystemWindows = false,
)

/** The loader hands ownership of a private memory buffer to this full-screen viewer. */
@Composable
fun FlareProtectedImageViewer(
    load: suspend () -> ByteArray?,
    onOpened: () -> Unit,
    onUnavailable: () -> Unit,
    onClose: () -> Unit,
) {
    var image by remember { mutableStateOf<Bitmap?>(null) }
    var opened by remember { mutableStateOf(false) }
    fun close() {
        image = null
        onClose()
    }
    Dialog(onDismissRequest = ::close, properties = protectedImageDialogProperties) {
        val bitmap = image
        ImagePreview(
            show = true, imageSrc = "", loading = bitmap == null, onClose = ::close,
            image = if (bitmap == null) null else {
                { Image(bitmap.asImageBitmap(), contentDescription = null, modifier = Modifier.fillMaxSize()) }
            },
        )
        LaunchedEffect(Unit) {
            val bytes = load()
            val decoded = if (bytes == null) null else try {
                withContext(Dispatchers.Default) { decodeProtectedImage(bytes) }
            } finally {
                bytes.fill(0)
            }
            if (decoded == null) onUnavailable() else image = decoded
        }
        LaunchedEffect(bitmap) {
            if (bitmap != null && !opened) {
                withFrameNanos { }
                if (image === bitmap) {
                    opened = true
                    onOpened()
                }
            }
        }
    }
}

private fun decodeProtectedImage(bytes: ByteArray): Bitmap? {
    val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    if (options.outWidth <= 0 || options.outHeight <= 0) return null
    options.inSampleSize = 1
    while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize > 4096) options.inSampleSize *= 2
    options.inJustDecodeBounds = false
    return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
}
