package com.flare.im.ui

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ClassBMediaTest {
    private val image = FlareImageContent("https://example.org/no-name.png")
    private val row = FlareMessageData("row", "sender", "Sender", image)

    @Test fun filenameRequiresASavedOrLocalCopy() {
        val item = FlareImageGalleryItem(row.id, 0, image)
        assertNull(item.fileName(null))
        val local = item.copy(image = image.copy(localPath = "/temp/photo.jpg"))
        assertEquals("photo.jpg", local.fileName(null))
        assertEquals("copy.jpg", local.fileName(FlareMediaDownloadState(FlareMediaDownloadStatus.Done, fileName = "copy.jpg")))
    }

    @Test fun zoomAndQuarterTurnsResetPanAndScale() {
        val view = PreviewTransform()
        view.toggleZoom()
        assertEquals(2f, view.scale)
        view.toggleZoom()
        assertEquals(1f, view.scale)
        view.dragY = 5f
        view.scale = 4f
        view.rotate()
        assertEquals(0f, view.dragY)
        assertEquals(1f, view.scale)
        assertEquals(1, view.turns)
        repeat(3) { view.rotate() }
        assertEquals(0, view.turns)
    }

    private class Host : FlareMessageMediaSaveHost {
        var answer = CompletableDeferred<String?>()
        var cancellation = CompletableDeferred<Boolean>()
        var requests = 0
        override suspend fun save(message: FlareMessageData, content: FlareMessageContent, progress: (Int) -> Unit): String? {
            requests++
            return answer.await()
        }
        override suspend fun cancel(message: FlareMessageData, content: FlareMessageContent, active: () -> Boolean) =
            active() && cancellation.await()
        override suspend fun savedName(key: String, message: FlareMessageData, content: FlareMessageContent) =
            if (key == "saved") "file.jpg" else null
        override suspend fun reveal(key: String, message: FlareMessageData, content: FlareMessageContent) = false
    }

    private val host = Host()
    private val saves = FlareMessageMediaSaves(CoroutineScope(Dispatchers.Unconfined), host)
    private val state get() = saves.states(listOf(row))[row.id]

    @Test fun cancelWaitsForSaveThenAllowsRetry() {
        saves.download(row, image)
        val cancel = assertNotNull(state?.onCancel)
        cancel()
        assertNull(state?.onCancel)
        host.cancellation.complete(true)
        saves.download(row, image)
        assertEquals(1, host.requests)
        host.answer.completeExceptionally(IllegalStateException())
        assertNull(state)
        host.answer = CompletableDeferred("copy.jpg")
        saves.download(row, image)
        assertEquals("copy.jpg", state?.fileName)
        cancel()
        assertTrue(state?.isSaved == true)
    }

    @Test fun noReceiptWaitsForTheOutstandingCancellationBeforeRetry() {
        saves.download(row, image)
        state?.onCancel?.invoke()
        host.answer.complete(null)
        saves.download(row, image)
        assertEquals(1, host.requests)
        host.cancellation.complete(true)
        assertNull(state)
    }

    @Test fun receiptWinsAndFailedCancellationRestoresButton() {
        saves.download(row, image)
        state?.onCancel?.invoke()
        host.cancellation.complete(false)
        val cancel = assertNotNull(state?.onCancel)
        host.cancellation = CompletableDeferred()
        cancel()
        host.answer.complete("copy.jpg")
        host.cancellation.complete(true)
        assertTrue(state?.isSaved == true)
    }

    @Test fun restoredTilesAndAudioAreIndependent() {
        val album = row.copy(content = FlareImageGroupContent(listOf(image, image.copy(url = "saved"))))
        val audio = row.copy(id = "voice", content = FlareAudioContent("stream"))
        saves.track(listOf(album, audio))
        val states = saves.states(listOf(album, audio))
        assertFalse(states.containsKey("voice"))
        assertNull(states[albumDownloadStateKey(row.id, 0)])
        assertEquals("file.jpg", states[albumDownloadStateKey(row.id, 1)]?.fileName)
    }
}
