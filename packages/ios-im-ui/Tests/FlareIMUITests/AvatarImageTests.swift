import SwiftUI
import XCTest
@testable import FlareIMUI

final class AvatarImageTests: XCTestCase {
    @MainActor
    func testRealFailureDoesNotRetryOrPoisonTheCacheAndCancellationsAreBounded() async throws {
        let url = try XCTUnwrap(URL(string: "https://avatar-test.invalid/a"))
        var calls = 0
        let loader = AvatarImageLoader { _ in
            calls += 1
            if calls == 1 { throw URLError(.badServerResponse) }
            throw CancellationError()
        }
        let failure = await loader.photo(for: url)
        XCTAssertNil(failure)
        XCTAssertNil(loader.cached(url))
        XCTAssertEqual(calls, 1)
        let cancelled = await loader.photo(for: url)
        XCTAssertNil(cancelled)
        XCTAssertNil(loader.cached(url))
        XCTAssertEqual(calls, 4, "a fresh load and at most two retries")
    }

    @MainActor
    func testCancelledRowDoesNotRestartItsDownload() async throws {
        let url = try XCTUnwrap(URL(string: "https://avatar-test.invalid/a"))
        var calls = 0
        var row: Task<AvatarImageLoader.Photo?, Never>?
        let loader = AvatarImageLoader { _ in
            calls += 1
            row?.cancel()
            throw URLError(.cancelled)
        }
        let task = Task { await loader.photo(for: url) }
        row = task
        let result = await task.value
        XCTAssertNil(result)
        XCTAssertEqual(calls, 1)
    }
}

#if os(macOS)
import AppKit

extension AvatarImageTests {
    private func redPNG() throws -> Data {
        let pixel = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1, pixelsHigh: 1,
                                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                                   isPlanar: false, colorSpaceName: .deviceRGB,
                                                   bytesPerRow: 0, bitsPerPixel: 0))
        pixel.setColor(NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1), atX: 0, y: 0)
        return try XCTUnwrap(pixel.representation(using: .png, properties: [:]))
    }

    @MainActor
    private func hasPhoto(_ host: NSView) throws -> Bool {
        host.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let pixel = try XCTUnwrap(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2))
        return pixel.redComponent > 0.9 && pixel.greenComponent < 0.1 && pixel.blueComponent < 0.1
    }

    @MainActor
    func testCancelledLoadRecoversOnScreenAndAnotherRowImmediatelyHasTheSamePhoto() throws {
        _ = NSApplication.shared
        let address = "https://avatar-test.invalid/a.png"
        let data = try redPNG()
        var requests = 0
        let loader = AvatarImageLoader { url in
            guard url.absoluteString == address else { throw URLError(.badServerResponse) }
            requests += 1
            if requests == 1 { throw URLError(.cancelled) }
            return data
        }
        func avatar(_ name: String, url: String) -> AvatarView {
            var view = AvatarView(userId: "a", displayName: name, avatarURL: url, size: 48)
            view.imageLoader = loader
            return view
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 48, height: 48), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        // A wide-gamut display would map the sRGB test red off the pure-red probe.
        window.colorSpace = .sRGB
        let host = NSHostingView(rootView: avatar("Ann", url: address))
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        let deadline = Date().addingTimeInterval(3)
        while requests == 0 && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertGreaterThan(requests, 0)
        host.rootView = avatar("Anne", url: address)
        while try !hasPhoto(host) && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertTrue(try hasPhoto(host))
        XCTAssertEqual(requests, 2)
        host.rootView = avatar("Bob", url: address + "?rev=2")
        XCTAssertFalse(try hasPhoto(host), "a changed URL never flashes the previous photo")

        let next = NSHostingView(rootView: avatar("Ann", url: address))
        window.contentView = next
        XCTAssertTrue(try hasPhoto(next), "the first frame uses the decoded cache")
        XCTAssertEqual(requests, 2)
    }

    @MainActor
    func testTheRowsOwnCopyIsReadBeforeTheNetworkAndOnlyFromAFile() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("avatar-\(UUID().uuidString).png")
        try redPNG().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        var downloads = 0
        let loader = AvatarImageLoader { _ in
            downloads += 1
            throw URLError(.badServerResponse)
        }

        let own = try XCTUnwrap(URL(string: "https://avatar-test.invalid/own"))
        let fromRow = await loader.photo(for: own, localFile: file)
        XCTAssertNotNil(fromRow)
        XCTAssertEqual(downloads, 0)

        // A copy that is gone, or a "copy" that is not a file, goes to the network.
        let gone = file.deletingLastPathComponent().appendingPathComponent("missing-\(UUID().uuidString).png")
        for (name, copy) in [("gone", gone), ("web", try XCTUnwrap(URL(string: "https://elsewhere.invalid/x")))] {
            let address = try XCTUnwrap(URL(string: "https://avatar-test.invalid/\(name)"))
            let missing = await loader.photo(for: address, localFile: copy)
            XCTAssertNil(missing)
        }
        XCTAssertEqual(downloads, 2)

        // Updating localFile for the same web URL loads the new file without returning the stale cached copy.
        let updated = FileManager.default.temporaryDirectory.appendingPathComponent("avatar-v2-\(UUID().uuidString).png")
        try redPNG().write(to: updated)
        defer { try? FileManager.default.removeItem(at: updated) }
        let refreshed = await loader.photo(for: own, localFile: updated)
        XCTAssertNotNil(refreshed)
        XCTAssertEqual(refreshed?.localFile, updated)
        XCTAssertFalse(refreshed === fromRow)
        XCTAssertEqual(downloads, 2)
    }

    @MainActor
    func testOverlappingRowsShareTheSameDownloadAndDecodedPhoto() async throws {
        let url = try XCTUnwrap(URL(string: "https://avatar-test.invalid/a"))
        let data = try redPNG()
        var calls = 0
        let release = AsyncStream<Void>.makeStream()
        let loader = AvatarImageLoader { _ in
            calls += 1
            for await _ in release.stream {}
            return data
        }
        let joined = expectation(description: "both rows waiting")
        joined.expectedFulfillmentCount = 2
        let rows = (0..<2).map { _ in
            Task { @MainActor in
                joined.fulfill()
                return await loader.photo(for: url)
            }
        }
        await fulfillment(of: [joined], timeout: 3)
        release.continuation.finish()
        let first = await rows[0].value
        let second = await rows[1].value
        let later = await loader.photo(for: url)
        XCTAssertNotNil(first)
        XCTAssertTrue(first === second)
        XCTAssertTrue(first === later)
        XCTAssertTrue(loader.cached(url) === first)
        XCTAssertEqual(calls, 1)
    }
}
#endif
