import ImageIO
import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Image loading (P3): the frame a picture reserves (`spec/image-frame-vectors.json`), its blurhash placeholder
/// (`spec/blurhash-vectors.json`), decoding at the drawn size, keeping the last picture while the source changes, the
/// gallery's neighbour prefetch, and 原图 in the send sheet.
final class PictureLoadingTests: XCTestCase {
    private let s = FlareStrings()

    private static var spec: URL {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        return root.appendingPathComponent("spec")
    }

    /// A solid PNG of `width` × `height` pixels.
    static func png(_ width: Int, _ height: Int) -> Data {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    private actor Fetches {
        private(set) var urls: [URL] = []
        func add(_ url: URL) { urls.append(url) }
    }

    // MARK: The frame

    private struct FrameTable: Decodable {
        let cases: [Case]
        struct Case: Decodable {
            let id: String
            let frameWidth: Double
            let width: Double?
            let height: Double?
            let frameHeight: Double
        }
    }

    func testThePictureFrameFollowsTheSharedTable() throws {
        let table = try JSONDecoder().decode(FrameTable.self, from: Data(contentsOf: Self.spec.appendingPathComponent("image-frame-vectors.json")))
        XCTAssertGreaterThanOrEqual(table.cases.count, 8)
        for c in table.cases {
            let image = FlareImageContent(url: "https://cdn.example/p.jpg", width: c.width, height: c.height)
            let size = MessageContentView.imageSize(image, columnWidth: CGFloat(c.frameWidth / 0.75))
            XCTAssertEqual(size.width, CGFloat(c.frameWidth), accuracy: 0.01, c.id)
            XCTAssertEqual(size.height, CGFloat(c.frameHeight), accuracy: 0.01, c.id)
        }
    }

    // MARK: Blurhash

    private struct BlurhashTable: Decodable {
        let decodeSize: Int
        let cases: [Case]
        let invalid: [Invalid]
        struct Case: Decodable {
            let id: String
            let hash: String
            let width: Int
            let height: Int
            let pixels: [Int]
        }
        struct Invalid: Decodable {
            let id: String
            let hash: String
        }
    }

    func testTheBlurhashDecoderMatchesTheSharedTable() throws {
        let table = try JSONDecoder().decode(BlurhashTable.self, from: Data(contentsOf: Self.spec.appendingPathComponent("blurhash-vectors.json")))
        XCTAssertEqual(FlareBlurhash.decodeSize, table.decodeSize)
        for c in table.cases {
            let pixels = try XCTUnwrap(FlareBlurhash.pixels(c.hash, width: c.width, height: c.height), c.id)
            XCTAssertEqual(pixels.count, c.pixels.count, c.id)
            for (got, want) in zip(pixels, c.pixels) {
                XCTAssertLessThanOrEqual(abs(Int(got) - want), 1, c.id)
            }
        }
        for c in table.invalid {
            XCTAssertNil(FlareBlurhash.pixels(c.hash, width: 4, height: 3), c.id)
        }
    }

    @MainActor
    func testABlurhashIsDecodedOnceAndRemembered() throws {
        let hash = "LGF5]+Yk^6#M@-5c,1J5@[or[Q6."
        let before = FlareBlurhash.decodes
        let first = try XCTUnwrap(FlareBlurhash.image(hash))
        XCTAssertEqual(first.width, FlareBlurhash.decodeSize)
        XCTAssertTrue(FlareBlurhash.image(hash) === first, "the same image from memory")
        XCTAssertLessThanOrEqual(FlareBlurhash.decodes - before, 1, "decoded at most once (a run before may have decoded it)")
        XCTAssertNil(FlareBlurhash.image(nil))
        XCTAssertNil(FlareBlurhash.image("  "))
        XCTAssertNil(FlareBlurhash.image("LEHV6"))
    }

    @MainActor
    func testThePlaceholderIsTheBlurhashWhenThereIsOne() throws {
        let plain = ImageMessageView(src: nil, width: 120, height: 90)
        XCTAssertNoThrow(try plain.inspect().find(ViewType.Image.self, where: { try $0.actualImage().name() == "photo" }))
        let hashed = ImageMessageView(src: nil, width: 120, height: 90, blurhash: "LEHV6nWB2yk8pyo0adR*.7kCMdnj")
        XCTAssertThrowsError(try hashed.inspect().find(ViewType.Image.self, where: { try $0.actualImage().name() == "photo" }))
        let invalid = ImageMessageView(src: nil, width: 120, height: 90, blurhash: "not a hash")
        XCTAssertNoThrow(try invalid.inspect().find(ViewType.Image.self, where: { try $0.actualImage().name() == "photo" }))
    }

    // MARK: Decoding at the drawn size

    func testAPictureIsDecodedToCoverItsFrameOrFitItsLimit() throws {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(Self.png(400, 100) as CFData, nil))
        let cover = try XCTUnwrap(FlarePictureLoader.decode(source, .fill(width: 50, height: 50)))
        XCTAssertEqual([cover.width, cover.height], [200, 50], "enough pixels to cover the frame's short side")
        let fit = try XCTUnwrap(FlarePictureLoader.decode(source, .fit(100)))
        XCTAssertEqual([fit.width, fit.height], [100, 25])
        let small = try XCTUnwrap(FlarePictureLoader.decode(source, .fill(width: 1000, height: 1000)))
        XCTAssertEqual([small.width, small.height], [400, 100], "never more than the picture has")
        XCTAssertEqual(FlarePictureSize.cover(CGSize(width: 290, height: 217.5), scale: 3), .fill(width: 870, height: 653))
    }

    @MainActor
    func testADecodedPictureIsKeptInMemoryAndAPictureInMemoryDrawsAtOnce() async throws {
        let fetches = Fetches()
        let data = Self.png(64, 48)
        let loader = FlarePictureLoader(fetch: { url in await fetches.add(url); return data })
        let url = try XCTUnwrap(URL(string: "https://cdn.example/kept.png"))
        let first = await loader.load(url, .fit(32))
        let again = await loader.load(url, .fit(32))
        XCTAssertNotNil(first)
        XCTAssertTrue(first === again)
        let fetched = await fetches.urls
        XCTAssertEqual(fetched, [url], "fetched once")

        // The shared loader holds the bubble's picture: the bubble draws it on its first frame, no placeholder.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("flare-p3-\(UUID().uuidString).png")
        try data.write(to: file)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let bubble = ImageMessageView(src: file.path, width: 120, height: 90, allowLocalFile: true)
        XCTAssertNoThrow(try bubble.inspect().find(ViewType.Image.self, where: { try $0.actualImage().name() == "photo" }),
                         "nothing in memory yet")
        _ = await FlarePictureLoader.shared.load(file, .cover(CGSize(width: 120, height: 90), scale: 1))
        XCTAssertThrowsError(try bubble.inspect().find(ViewType.Image.self, where: { try $0.actualImage().name() == "photo" }))
    }

    @MainActor
    func testTheMemoryCacheDropsTheLeastRecentlyUsedFirst() {
        let count = FlareMemoryCache<Int>(countLimit: 2)
        count.set(1, for: "a"); count.set(2, for: "b")
        _ = count["a"]
        count.set(3, for: "c")
        XCTAssertEqual(count["a"], 1)
        XCTAssertNil(count["b"])
        XCTAssertEqual(count["c"], 3)
        let bytes = FlareMemoryCache<Int>(costLimit: 10)
        bytes.set(1, for: "a", cost: 6); bytes.set(2, for: "b", cost: 6)
        XCTAssertNil(bytes["a"])
        XCTAssertEqual(bytes["b"], 2)
        bytes.removeAll()
        XCTAssertNil(bytes["b"])
    }

    // MARK: Keeping the last picture

    func testTheLastPictureStaysUntilTheNewSourceHasLoaded() throws {
        let a = try XCTUnwrap(FlarePictureLoader.decode(CGImageSourceCreateWithData(Self.png(16, 16) as CFData, nil)!, .fit(16)))
        let b = try XCTUnwrap(FlarePictureLoader.decode(CGImageSourceCreateWithData(Self.png(24, 24) as CFData, nil)!, .fit(24)))
        func drawn(_ phase: FlarePicturePhase) -> String {
            switch phase {
            case .empty: return "empty"
            case .failure: return "failure"
            case .success(let image): return image === a ? "a" : image === b ? "b" : "other"
            }
        }
        XCTAssertEqual(drawn(FlarePicture.phase(cached: nil, failed: false, shown: nil)), "empty", "nothing has shown yet")
        XCTAssertEqual(drawn(FlarePicture.phase(cached: a, failed: false, shown: nil)), "a", "in memory: at once")
        XCTAssertEqual(drawn(FlarePicture.phase(cached: nil, failed: false, shown: a)), "a", "the new source is loading")
        XCTAssertEqual(drawn(FlarePicture.phase(cached: b, failed: false, shown: a)), "b")
        XCTAssertEqual(drawn(FlarePicture.phase(cached: nil, failed: true, shown: a)), "failure", "this load failed")
    }

    // MARK: Gallery

    @MainActor
    func testTheGalleryPrefetchesTheFullSizeOfItsNeighboursOnly() async throws {
        let fetches = Fetches()
        let data = Self.png(8, 8)
        let loader = FlarePictureLoader(fetch: { url in await fetches.add(url); return data })
        let images = (0..<5).map { i in
            FlareGalleryImage(url: "https://cdn.example/\(i).jpg", alt: nil, onDownload: nil,
                              thumbnail: FlarePictureSource(src: "https://cdn.example/\(i)-t.jpg", local: false))
        }
        FlareImageGalleryViewer.prefetch(images, around: 2, loader: loader)
        for i in [1, 3] { _ = await loader.load(URL(string: "https://cdn.example/\(i).jpg")!, .gallery) }
        try await Task.sleep(nanoseconds: 50_000_000)
        var fetched = await fetches.urls.map(\.lastPathComponent).sorted()
        XCTAssertEqual(fetched, ["1.jpg", "3.jpg"])

        FlareImageGalleryViewer.prefetch(images, around: 0, loader: loader)
        try await Task.sleep(nanoseconds: 50_000_000)
        fetched = await fetches.urls.map(\.lastPathComponent).sorted()
        XCTAssertEqual(fetched, ["1.jpg", "3.jpg"], "the first picture's only neighbour is already in memory")

        let still = FlareGalleryImage(url: "https://cdn.example/5.jpg", alt: nil, onDownload: nil)
        let moving = FlareGalleryImage(url: "https://cdn.example/6.gif", alt: nil, onDownload: nil, animated: true)
        let thumbOnly = FlareGalleryImage(url: "https://cdn.example/7-t.jpg", alt: nil, onDownload: nil, thumbnailOnly: true)
        FlareImageGalleryViewer.prefetch([moving, still, thumbOnly], around: 1, loader: loader)
        try await Task.sleep(nanoseconds: 50_000_000)
        fetched = await fetches.urls.map(\.lastPathComponent).sorted()
        XCTAssertEqual(fetched, ["1.jpg", "3.jpg"], "no still full size to load beside it")
    }

    @MainActor
    func testTheGalleryDrawsALocalThumbnailAndTheBlurhashFirst() throws {
        let picture = FlareImageContent(url: "https://cdn.example/full.jpg", thumbnailURL: "https://cdn.example/t.jpg",
                                        width: 400, height: 300, blurhash: "LEHV6nWB2yk8pyo0adR*.7kCMdnj",
                                        thumbnailLocalPath: "/cache/t.jpg")
        let row = FlareMessageData(id: "m", senderId: "u", senderName: "U", content: picture)
        let media = FlareMediaSession(voice: FlareVoicePlayback(engine: FakeVoiceEngine()))
        media.open(picture, messageId: "m", index: 0, gallery: FlareImageGallerySource(messages: [row], download: nil),
                   onDownload: nil)
        guard case let .gallery(images, _)? = media.viewer.presentation?.kind else { return XCTFail("a gallery") }
        XCTAssertEqual(images[0].previewThumbnail, FlarePictureSource(src: "/cache/t.jpg", local: true))
        XCTAssertEqual(images[0].thumbnail, FlarePictureSource(src: "/cache/t.jpg", local: true))
        XCTAssertEqual(images[0].blurhash, picture.blurhash)
        XCTAssertEqual(try XCTUnwrap(images[0].aspect), 4 / 3, accuracy: 0.001)
        // The bubble prefers the local thumbnail; the preview the full size.
        XCTAssertEqual(flarePictureSource(picture), FlarePictureSource(src: "/cache/t.jpg", local: true))
        XCTAssertEqual(flarePictureSource(picture, preferThumbnail: false),
                       FlarePictureSource(src: "https://cdn.example/full.jpg", local: false))
        let onlyThumb = FlareImageContent(url: "", thumbnailURL: "https://cdn.example/t.jpg", thumbnailLocalPath: "/cache/t.jpg")
        XCTAssertEqual(flarePictureSource(onlyThumb, preferThumbnail: false), FlarePictureSource(src: "/cache/t.jpg", local: true))
    }

    // MARK: 原图

    @MainActor
    func testOriginalIsOfferedForImagesWhenTheHostHoldsIt() throws {
        let item = FlareMediaUploadItem(id: "photo", name: "photo", state: .selected)
        var original = false
        let binding = Binding(get: { original }, set: { original = $0 })
        let preview = ComposerMediaPreviewView(items: [item], kind: .images, caption: .constant(""),
                                              onRemove: { _ in }, onCancel: {}, onSend: {}, original: binding)
        let toggle = try preview.inspect().find(ViewType.Toggle.self, where: {
            try $0.labelView().text().string() == s.composerOriginalImage
        })
        XCTAssertFalse(try toggle.isOn(), "off until the user turns it on")
        try toggle.tap()
        XCTAssertTrue(original)

        let none = ComposerMediaPreviewView(items: [item], kind: .images, caption: .constant(""),
                                           onRemove: { _ in }, onCancel: {}, onSend: {})
        XCTAssertThrowsError(try none.inspect().find(text: s.composerOriginalImage), "not without the host's binding")
        let video = ComposerMediaPreviewView(items: [item], kind: .video, caption: .constant(""),
                                            onRemove: { _ in }, onCancel: {}, onSend: {}, original: binding)
        XCTAssertThrowsError(try video.inspect().find(text: s.composerOriginalImage), "images only")
    }
}

#if os(macOS)
import AppKit

/// In a hosted window a picture whose address changes keeps drawing the previous picture until the new one loads.
final class PictureRetentionHostedTests: XCTestCase {
    private final class Log { var phases: [String] = [] }
    private final class Model: ObservableObject { @Published var url: URL? }

    private actor Gate {
        private var open = false
        private var waiters: [CheckedContinuation<Void, Never>] = []
        func wait() async {
            if open { return }
            await withCheckedContinuation { waiters.append($0) }
        }
        func release() {
            open = true
            waiters.forEach { $0.resume() }
            waiters = []
        }
    }

    private struct Host: View {
        @ObservedObject var model: Model
        let loader: FlarePictureLoader
        let log: Log

        var body: some View {
            FlarePicture(url: model.url, size: .fit(64), loader: loader) { phase in
                switch phase {
                case .empty: log.phases.append("empty")
                case .failure: log.phases.append("failure")
                case .success(let image): log.phases.append("\(image.width)")
                }
                return AnyView(Color.clear)
            }
        }
    }

    @MainActor
    private func run(until done: () -> Bool, seconds: TimeInterval = 3) {
        let deadline = Date().addingTimeInterval(seconds)
        while !done() && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }

    // Synchronous: the window's tasks run on the main actor while the run loop spins.
    @MainActor
    func testANewAddressKeepsThePreviousPictureUntilItLoads() throws {
        _ = NSApplication.shared
        let gate = Gate()
        let a = try XCTUnwrap(URL(string: "https://cdn.example/a.png"))
        let b = try XCTUnwrap(URL(string: "https://cdn.example/b.png"))
        let small = PictureLoadingTests.png(16, 16), large = PictureLoadingTests.png(24, 24)
        let loader = FlarePictureLoader(fetch: { url in
            if url == b { await gate.wait(); return large }
            return small
        })
        let model = Model()
        model.url = a
        let log = Log()
        let size = NSSize(width: 64, height: 64)
        let host = NSHostingView(rootView: Host(model: model, loader: loader, log: log).frame(width: 64, height: 64))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil) }

        run { log.phases.last == "16" }
        XCTAssertEqual(log.phases.first, "empty", "the placeholder before any picture")
        XCTAssertEqual(log.phases.last, "16")

        let mark = log.phases.count
        model.url = b
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let whileLoading = Array(log.phases[mark...])
        XCTAssertFalse(whileLoading.isEmpty, "the view redrew for the new address")
        XCTAssertEqual(Set(whileLoading), ["16"], "the previous picture, never the placeholder")

        Task { await gate.release() }
        run { log.phases.last == "24" }
        XCTAssertEqual(log.phases.last, "24")
        XCTAssertFalse(log.phases[mark...].contains("empty"))
    }
}
#endif
