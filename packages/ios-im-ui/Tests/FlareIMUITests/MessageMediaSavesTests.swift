import XCTest
@testable import FlareIMUI

/// A message's save key without a UI: a download until the file is saved, then its folder; a folder whose file is
/// gone is a download again. Messages that carry the same file share the state, and the host is asked once per file.
private let savedURL = "https://cdn.example/f.pdf"

@MainActor
final class MessageMediaSavesTests: XCTestCase {
    private func file(_ id: String, _ url: String = savedURL) -> FlareMessageData {
        FlareMessageData(id: id, senderId: "peer", senderName: "peer",
                         content: FlareFileContent(name: "合同.pdf", url: url, sizeBytes: 8704))
    }

    @MainActor
    private final class Host {
        var saved: Set<String> = []
        var asked: [String] = []
        var saves = 0
        var fail = false
        var kept = true
        var there = true
        var progress: (@MainActor (Int) -> Void)?
        var pending: CheckedContinuation<Bool, Never>?
        var holds = false

        var host: FlareMessageMediaSaveHost {
            FlareMessageMediaSaveHost(
                save: { [unowned self] _, _, progress in
                    self.saves += 1
                    self.progress = progress
                    if self.fail { throw URLError(.notConnectedToInternet) }
                    if self.holds { return await withCheckedContinuation { self.pending = $0 } }
                    return self.kept
                },
                isSaved: { [unowned self] key in self.asked.append(key); return self.saved.contains(key) },
                reveal: { [unowned self] _, _, _ in self.there }
            )
        }
    }

    /// Lets the holder's tasks run to their next wait.
    private func settle() async {
        for _ in 0..<10 { await Task.yield() }
    }

    func testTheKeyIsADownloadThenProgressThenTheFolder() async {
        let host = Host()
        host.holds = true
        let saves = FlareMessageMediaSaves(host: host.host)
        let m1 = file("m1")
        XCTAssertNil(saves.states([m1])["m1"])
        saves.download(m1, m1.content)
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .downloading)
        await settle()
        host.progress?(42)
        XCTAssertEqual(saves.states([m1])["m1"]?.progressPct, 42)
        saves.download(m1, m1.content)
        await settle()
        XCTAssertEqual(host.saves, 1)
        host.pending?.resume(returning: true)
        await settle()
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .done)
    }

    func testAFailedSaveOffersTheDownloadAgain() async {
        let host = Host()
        host.fail = true
        let saves = FlareMessageMediaSaves(host: host.host)
        let m1 = file("m1")
        saves.download(m1, m1.content)
        await settle()
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .failed)
        host.fail = false
        saves.download(m1, m1.content)
        await settle()
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .done)
    }

    func testASaveWithoutAReceiptStaysADownload() async {
        let host = Host()
        host.kept = false
        let saves = FlareMessageMediaSaves(host: host.host)
        let m1 = file("m1")
        saves.download(m1, m1.content)
        await settle()
        XCTAssertNil(saves.states([m1])["m1"])
    }

    func testAnAlreadySavedFileIsAFolderAndTheHostIsAskedOncePerFile() async {
        let host = Host()
        host.saved = [savedURL]
        let saves = FlareMessageMediaSaves(host: host.host)
        let list = [file("m1"), file("m2"), file("m3", "https://cdn.example/other.pdf")]
        saves.track(list)
        saves.track(list + [file("m4")])
        await settle()
        XCTAssertEqual(host.asked, [savedURL, "https://cdn.example/other.pdf"])
        XCTAssertEqual(Set(saves.states(list + [file("m4")]).keys), ["m1", "m2", "m4"])
    }

    func testARevealedFileThatIsGoneIsADownloadAgainAndTheNextSaveAFolder() async {
        let host = Host()
        host.saved = [savedURL]
        let saves = FlareMessageMediaSaves(host: host.host)
        let m1 = file("m1")
        saves.track([m1])
        await settle()
        saves.reveal(m1, m1.content)
        await settle()
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .done)
        host.there = false
        saves.reveal(m1, m1.content)
        await settle()
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .moved)
        XCTAssertEqual(host.saves, 0)
        saves.reveal(m1, m1.content)
        await settle()
        XCTAssertEqual(host.saves, 0, "a stale locate cannot start another save")
        saves.download(m1, m1.content)
        await settle()
        XCTAssertEqual(host.saves, 1)
        XCTAssertEqual(saves.states([m1])["m1"]?.status, .done)
    }

    func testAnAlbumPictureHasNoSaveKey() {
        let picture = FlareImageContent(url: "https://cdn.example/p.jpg")
        let album = FlareMessageData(id: "a", senderId: "peer", senderName: "peer",
                                     content: FlareImageGroupContent(images: [picture]))
        XCTAssertNil(flareMediaSaveKey(album, content: picture))
        let single = FlareMessageData(id: "p", senderId: "peer", senderName: "peer", content: picture)
        XCTAssertEqual(flareMediaSaveKey(single, content: picture), "https://cdn.example/p.jpg")
    }
}
