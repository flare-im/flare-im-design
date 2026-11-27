package com.flare.im.ui

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/**
 * A message's save key without a UI: a download until the file is saved, then its folder; a folder whose file is
 * gone is a download again. Messages that carry the same file share the state, and the host is asked once per file.
 * The holder runs on an unconfined scope, so a settled call has landed when the test looks.
 */
class MessageMediaSavesTest {
    private fun file(id: String, url: String = "https://cdn.example/f.pdf") =
        FlareMessageData(id, "peer", "peer", FlareFileContent("合同.pdf", url, 8704))

    private class Host(var saved: Set<String> = emptySet()) : FlareMessageMediaSaveHost {
        var answer: CompletableDeferred<Boolean>? = null
        var fail = false
        var there = true
        val asked = mutableListOf<String>()
        var saves = 0
        var progress: ((Int) -> Unit)? = null

        override suspend fun save(message: FlareMessageData, content: FlareMessageContent, progress: (Int) -> Unit): Boolean {
            saves += 1
            this.progress = progress
            if (fail) error("offline")
            return answer?.await() ?: true
        }
        override suspend fun isSaved(key: String): Boolean { asked += key; return key in saved }
        override suspend fun reveal(key: String, message: FlareMessageData, content: FlareMessageContent) = there
    }

    private fun saves(host: Host) = FlareMessageMediaSaves(CoroutineScope(SupervisorJob() + Dispatchers.Unconfined), host)

    @Test fun theKeyIsADownloadThenProgressThenTheFolder() {
        val host = Host().apply { answer = CompletableDeferred() }
        val saves = saves(host)
        val m1 = file("m1")
        assertNull(saves.states(listOf(m1))["m1"])
        saves.download(m1, m1.content)
        assertEquals(FlareMediaDownloadStatus.Downloading, saves.states(listOf(m1))["m1"]?.status)
        host.progress!!(42)
        assertEquals(42, saves.states(listOf(m1))["m1"]?.progressPct)
        saves.download(m1, m1.content)
        assertEquals(1, host.saves)
        host.answer!!.complete(true)
        assertEquals(FlareMediaDownloadStatus.Done, saves.states(listOf(m1))["m1"]?.status)
    }

    @Test fun aFailedSaveOffersTheDownloadAgain() {
        val host = Host().apply { fail = true }
        val saves = saves(host)
        val m1 = file("m1")
        saves.download(m1, m1.content)
        assertEquals(FlareMediaDownloadStatus.Failed, saves.states(listOf(m1))["m1"]?.status)
        host.fail = false
        saves.download(m1, m1.content)
        assertEquals(FlareMediaDownloadStatus.Done, saves.states(listOf(m1))["m1"]?.status)
    }

    @Test fun aSaveWithoutAReceiptStaysADownload() {
        val host = Host().apply { answer = CompletableDeferred(false) }
        val saves = saves(host)
        val m1 = file("m1")
        saves.download(m1, m1.content)
        assertNull(saves.states(listOf(m1))["m1"])
    }

    @Test fun anAlreadySavedFileIsAFolderAndTheHostIsAskedOncePerFile() {
        val host = Host(saved = setOf("https://cdn.example/f.pdf"))
        val saves = saves(host)
        val list = listOf(file("m1"), file("m2"), file("m3", "https://cdn.example/other.pdf"))
        saves.track(list)
        saves.track(list + file("m4"))
        assertEquals(listOf("https://cdn.example/f.pdf", "https://cdn.example/other.pdf"), host.asked)
        assertEquals(setOf("m1", "m2", "m4"), saves.states(list + file("m4")).keys)
    }

    @Test fun aRevealedFileThatIsGoneIsADownloadAgainAndTheNextSaveAFolder() {
        val host = Host(saved = setOf("https://cdn.example/f.pdf"))
        val saves = saves(host)
        val m1 = file("m1")
        saves.track(listOf(m1))
        saves.reveal(m1, m1.content)
        assertEquals(FlareMediaDownloadStatus.Done, saves.states(listOf(m1))["m1"]?.status)
        host.there = false
        saves.reveal(m1, m1.content)
        assertNull(saves.states(listOf(m1))["m1"])
        assertEquals(0, host.saves)
        // A folder key pressed for a file that is not saved saves it.
        saves.reveal(m1, m1.content)
        assertEquals(1, host.saves)
        assertEquals(FlareMediaDownloadStatus.Done, saves.states(listOf(m1))["m1"]?.status)
    }

    @Test fun anAlbumPictureHasNoSaveKey() {
        val picture = FlareImageContent("https://cdn.example/p.jpg")
        val album = FlareMessageData("a", "peer", "peer", FlareImageGroupContent(listOf(picture)))
        assertNull(flareMediaSaveKey(album, picture))
        assertEquals("https://cdn.example/p.jpg", flareMediaSaveKey(FlareMessageData("p", "peer", "peer", picture), picture))
    }
}
