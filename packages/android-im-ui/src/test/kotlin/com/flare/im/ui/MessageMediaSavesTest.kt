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

        override suspend fun save(message: FlareMessageData, content: FlareMessageContent, progress: (Int) -> Unit): String? {
            saves += 1
            this.progress = progress
            if (fail) error("offline")
            return if (answer?.await() != false) "saved" else null
        }
        override suspend fun savedName(key: String, message: FlareMessageData, content: FlareMessageContent): String? {
            asked += key
            return "saved".takeIf { key in saved }
        }
        override suspend fun cancel(message: FlareMessageData, content: FlareMessageContent, active: () -> Boolean) = false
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
        assertEquals(FlareMediaDownloadStatus.Moved, saves.states(listOf(m1))["m1"]?.status)
        // A repeated locate from an old snapshot cannot start a transfer.
        saves.reveal(m1, m1.content)
        assertEquals(0, host.saves)
        saves.download(m1, m1.content)
        assertEquals(1, host.saves)
        assertEquals(FlareMediaDownloadStatus.Done, saves.states(listOf(m1))["m1"]?.status)
    }

    @Test fun anAlbumPictureHasNoSaveKey() {
        val picture = FlareImageContent("https://cdn.example/p.jpg")
        val album = FlareMessageData("a", "peer", "peer", FlareImageGroupContent(listOf(picture)))
        assertNull(flareMediaSaveKey(album, album.content))
        assertEquals(picture.url, flareMediaSaveKey(album, picture))
        assertEquals("https://cdn.example/p.jpg", flareMediaSaveKey(FlareMessageData("p", "peer", "peer", picture), picture))
    }

    @Test fun albumReceiptsFailuresAndMovedFilesStayOnTheSelectedPicture() {
        val first = FlareImageContent("https://example.test/first")
        val next = FlareImageContent("https://example.test/second")
        val album = FlareMessageData("album", "user", "User", FlareImageGroupContent(listOf(first, next)))
        val list = listOf(album)
        val host = Host(setOf(next.url))
        val saves = saves(host)
        saves.track(list)
        assertEquals(listOf(first.url, next.url), host.asked)
        assertEquals(setOf("album#image:1"), saves.states(list).keys)
        saves.download(album, album.content)
        saves.download(album, next)
        assertEquals(0, host.saves)
        host.fail = true
        saves.download(album, first)
        assertEquals(FlareMediaDownloadStatus.Failed, saves.states(list)["album#image:0"]?.status)
        assertEquals(true, saves.isSaved(album, next))
        host.there = false
        saves.reveal(album, next)
        assertEquals(FlareMediaDownloadStatus.Moved, saves.states(list)["album#image:1"]?.status)
        assertEquals(FlareMediaDownloadStatus.Failed, saves.states(list)["album#image:0"]?.status)
        host.fail = false
        saves.download(album, next)
        assertEquals(true, saves.isSaved(album, next))
        assertEquals(false, saves.isSaved(album))
    }

    @Test fun aTileIsIdentifiedByInstanceBeforeConsideringValueEquality() {
        val first = FlareImageContent("https://example.test/same")
        val second = first.copy()
        val album = FlareMessageData("album", "user", "User", FlareImageGroupContent(listOf(first, second)))
        assertEquals("album#image:1", flareMediaDownloadStateKey(album, second))
        assertNull(flareMediaDownloadStateKey(album, first.copy()))
        assertNull(flareMediaDownloadStateKey(album, album.content))
        assertNull(flareMediaDownloadStateKey(album, FlareImageContent("stale")))
    }

    @Test fun distinctNoticesAreClearedByStartingTheRetry() {
        val strings = FlareStrings()
        fun notice(status: FlareMediaDownloadStatus) = mediaDownloadNotice(FlareMediaDownloadState(status), strings)
        assertEquals(MediaDownloadNotice(strings.mediaFileMoved, strings.mediaResave), notice(FlareMediaDownloadStatus.Moved))
        assertEquals(MediaDownloadNotice(strings.mediaDownloadFailed, strings.retry), notice(FlareMediaDownloadStatus.Failed))
        assertNull(notice(FlareMediaDownloadStatus.Downloading))
        assertNull(notice(FlareMediaDownloadStatus.Done))
        assertNull(notice(FlareMediaDownloadStatus.Idle))
    }

    @Test fun aMissingSourceFailsOnlyAfterAnAttemptAndNeverCallsTheHost() {
        val host = Host()
        val saves = saves(host)
        val message = file("m", url = "")
        saves.track(listOf(message))
        assertNull(saves.states(listOf(message))["m"])
        saves.download(message, message.content)
        assertEquals(FlareMediaDownloadStatus.Failed, saves.states(listOf(message))["m"]?.status)
        assertEquals(0, host.saves)
        val resolved = file("m")
        saves.download(resolved, resolved.content)
        assertEquals(FlareMediaDownloadStatus.Done, saves.states(listOf(resolved))["m"]?.status)
        assertEquals(1, host.saves)
    }
}
