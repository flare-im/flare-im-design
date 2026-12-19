import ImageIO
import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Image loading (P3): the frame a picture reserves (`spec/image-frame-vectors.json`), the core's placeholder picture,
/// decoding at the drawn size, keeping the last picture while the source changes, the gallery telling the host what it
/// shows, and 原图 in the send sheet.
final class PictureLoadingTests: XCTestCase {
    private let s = FlareStrings()

    private static var spec: URL {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        return root.appendingPathComponent("spec")
    }

    /// A solid picture of `width` × `height` pixels, PNG unless `type` says otherwise.
    static func encoded(_ width: Int, _ height: Int, type: String = "public.png") -> Data {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, type as CFString, 1, nil)!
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
            let maxWidth: Double
            let width: Double?
            let height: Double?
            let frameWidth: Double
            let frameHeight: Double
            let tallCropped: Bool
        }
    }

    func testThePictureFrameFollowsTheSharedTable() throws {
        let table = try JSONDecoder().decode(FrameTable.self, from: Data(contentsOf: Self.spec.appendingPathComponent("image-frame-vectors.json")))
        XCTAssertGreaterThanOrEqual(table.cases.count, 10)
        for c in table.cases {
            let image = FlareImageContent(url: "https://cdn.example/p.jpg", width: c.width, height: c.height)
            let spec = MessageContentView.imageFrameSize(image, columnWidth: CGFloat(c.maxWidth / 0.75))
            XCTAssertEqual(spec.width, CGFloat(c.frameWidth), accuracy: 0.01, c.id)
            XCTAssertEqual(spec.height, CGFloat(c.frameHeight), accuracy: 0.01, c.id)
            XCTAssertEqual(spec.tallCropped, c.tallCropped, c.id)
        }
    }

    // MARK: The core's placeholder

    /// A `data:image/bmp;base64,…` URL of a `width` × `height` picture, as the core fills `placeholderDataUrl`.
    static func placeholderDataUrl(_ width: Int, _ height: Int) -> String {
        "data:image/bmp;base64," + encoded(width, height, type: "com.microsoft.bmp").base64EncodedString()
    }

    private func drawn(_ view: some View) throws -> [CGImage] {
        try view.inspect().findAll(ViewType.Image.self).compactMap { try? $0.actualImage().cgImage() }
    }

    private func photoIcon(_ view: some View) throws -> InspectableView<ViewType.Image> {
        try view.inspect().find(ViewType.Image.self, where: { try $0.actualImage().name() == "photo" })
    }

    @MainActor
    func testThePlaceholderIsDecodedOnceAndRemembered() throws {
        let dataUrl = Self.placeholderDataUrl(16, 12)
        let first = try XCTUnwrap(FlarePictureLoader.placeholder(dataUrl))
        XCTAssertEqual([first.width, first.height], [16, 12])
        XCTAssertTrue(FlarePictureLoader.placeholder(dataUrl) === first, "decoded once, then drawn from memory")
        XCTAssertNil(FlarePictureLoader.placeholder(nil))
        XCTAssertNil(FlarePictureLoader.placeholder("https://cdn.example/p.bmp"))
        XCTAssertNil(FlarePictureLoader.placeholder("data:image/bmp,abc"), "not base64")
        XCTAssertNil(FlarePictureLoader.placeholder("data:image/bmp;base64,bm90IGEgcGljdHVyZQ=="), "not a picture")
    }

    @MainActor
    func testThePlaceholderIsDrawnUntilThePictureHasLoaded() async throws {
        let dataUrl = Self.placeholderDataUrl(16, 12)
        let placeholder = try XCTUnwrap(FlarePictureLoader.placeholder(dataUrl))
        XCTAssertNoThrow(try photoIcon(ImageMessageView(src: nil, width: 120, height: 90)), "the plain placeholder")
        XCTAssertNoThrow(try photoIcon(ImageMessageView(src: nil, width: 120, height: 90, placeholderDataUrl: "data:,")))

        let file = FileManager.default.temporaryDirectory.appendingPathComponent("flare-p3-\(UUID().uuidString).png")
        try Self.encoded(64, 48).write(to: file)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let bubble = ImageMessageView(src: file.path, width: 120, height: 90, allowLocalFile: true, placeholderDataUrl: dataUrl)
        XCTAssertTrue(try drawn(bubble).contains { $0 === placeholder }, "the core's placeholder while loading")
        XCTAssertThrowsError(try photoIcon(bubble))
        let load = await FlarePictureLoader.shared.load(file, .cover(CGSize(width: 120, height: 90), scale: 1))
        let picture = try XCTUnwrap(load)
        let loaded = try drawn(bubble)
        XCTAssertTrue(loaded.contains { $0 === picture })
        XCTAssertFalse(loaded.contains { $0 === placeholder }, "gone once the picture has loaded")

        let album = ImageGroupMessageView(images: (0..<2).map {
            FlareImageContent(url: "https://cdn.example/album-\($0).jpg", placeholderDataUrl: dataUrl)
        })
        XCTAssertEqual(try drawn(album).filter { $0 === placeholder }.count, 2, "each album tile")
    }

    // MARK: Decoding at the drawn size

    func testAPictureIsDecodedToCoverItsFrameOrFitItsLimit() throws {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(Self.encoded(400, 100) as CFData, nil))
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
        let data = Self.encoded(64, 48)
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
        let a = try XCTUnwrap(FlarePictureLoader.decode(CGImageSourceCreateWithData(Self.encoded(16, 16) as CFData, nil)!, .fit(16)))
        let b = try XCTUnwrap(FlarePictureLoader.decode(CGImageSourceCreateWithData(Self.encoded(24, 24) as CFData, nil)!, .fit(24)))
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
    func testTheGalleryDrawsALocalThumbnailAndThePlaceholderFirst() throws {
        let picture = FlareImageContent(url: "https://cdn.example/full.jpg", thumbnailURL: "https://cdn.example/t.jpg",
                                        width: 400, height: 300, placeholderDataUrl: Self.placeholderDataUrl(16, 12),
                                        thumbnailLocalPath: "/cache/t.jpg")
        let row = FlareMessageData(id: "m", senderId: "u", senderName: "U", content: picture)
        let media = FlareMediaSession(voice: FlareVoicePlayback(engine: FakeVoiceEngine()))
        media.open(picture, messageId: "m", index: 0, gallery: FlareImageGallerySource(messages: [row], download: nil),
                   onDownload: nil)
        guard case let .gallery(images, _)? = media.viewer.presentation?.kind else { return XCTFail("a gallery") }
        XCTAssertEqual(images[0].previewThumbnail, FlarePictureSource(src: "/cache/t.jpg", local: true))
        XCTAssertEqual(images[0].thumbnail, FlarePictureSource(src: "/cache/t.jpg", local: true))
        XCTAssertEqual(images[0].placeholderDataUrl, picture.placeholderDataUrl)
        XCTAssertEqual(try XCTUnwrap(images[0].aspect), 4 / 3, accuracy: 0.001)
        // The bubble prefers the local thumbnail; the preview the full size.
        XCTAssertEqual(flarePictureSource(picture), FlarePictureSource(src: "/cache/t.jpg", local: true))
        XCTAssertEqual(flarePictureSource(picture, preferThumbnail: false),
                       FlarePictureSource(src: "https://cdn.example/full.jpg", local: false))
        let onlyThumb = FlareImageContent(url: "", thumbnailURL: "https://cdn.example/t.jpg", thumbnailLocalPath: "/cache/t.jpg")
        XCTAssertEqual(flarePictureSource(onlyThumb, preferThumbnail: false), FlarePictureSource(src: "/cache/t.jpg", local: true))
    }

    // Synchronous: the hosted gallery's tasks run on the main actor while the run loop spins.
    @MainActor
    func testTheGalleryTellsTheHostThePictureItOpensOnOnce() throws {
        var shown: [String] = []
        let single = FlareImageContent(url: "https://cdn.example/a.jpg")
        let album = FlareImageGroupContent(images: [FlareImageContent(url: "https://cdn.example/b0.jpg"),
                                                    FlareImageContent(url: "https://cdn.example/b1.jpg")])
        let rows = [FlareMessageData(id: "a", senderId: "u", senderName: "U", content: single),
                    FlareMessageData(id: "b", senderId: "u", senderName: "U", content: album)]
        var source = FlareImageGallerySource(messages: rows, download: nil)
        source.onShow = { shown.append("\($0)#\($1)") }
        let media = FlareMediaSession(voice: FlareVoicePlayback(engine: FakeVoiceEngine()))
        media.open(album.images[1], messageId: "b", index: 1, gallery: source, onDownload: nil)
        guard case let .gallery(images, start)? = media.viewer.presentation?.kind else { return XCTFail("a gallery") }
        XCTAssertTrue(shown.isEmpty, "nothing before the gallery shows")

        let viewer = FlareImageGalleryViewer(images: images, startIndex: start, onClose: {})
        ViewHosting.host(view: viewer)
        defer { ViewHosting.expel() }
        func settle(until done: () -> Bool = { false }) {
            let deadline = Date().addingTimeInterval(done() ? 0.3 : 3)
            while !done() && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        }
        settle { !shown.isEmpty }
        settle()
        XCTAssertEqual(shown, ["b#1"], "the opened picture, once, however often the gallery redraws")
    }

    /// Each page reports its own message and picture position (a page change reruns the report: `task(id: index)`).
    @MainActor
    func testEachGalleryPageReportsItsOwnMessageAndPosition() throws {
        var shown: [String] = []
        let album = FlareImageGroupContent(images: [FlareImageContent(url: "https://cdn.example/b0.jpg"),
                                                    FlareImageContent(url: "https://cdn.example/b1.jpg")])
        let rows = [FlareMessageData(id: "a", senderId: "u", senderName: "U", content: FlareImageContent(url: "https://cdn.example/a.jpg")),
                    FlareMessageData(id: "b", senderId: "u", senderName: "U", content: album)]
        var source = FlareImageGallerySource(messages: rows, download: nil)
        source.onShow = { shown.append("\($0)#\($1)") }
        let media = FlareMediaSession(voice: FlareVoicePlayback(engine: FakeVoiceEngine()))
        media.open(album.images[0], messageId: "b", index: 0, gallery: source, onDownload: nil)
        guard case let .gallery(images, _)? = media.viewer.presentation?.kind else { return XCTFail("a gallery") }
        for page in images.indices {
            ViewHosting.host(view: FlareImageGalleryViewer(images: images, startIndex: page, onClose: {}))
            let deadline = Date().addingTimeInterval(3)
            while shown.count <= page && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            ViewHosting.expel()
        }
        XCTAssertEqual(shown, ["a#0", "b#0", "b#1"])
        XCTAssertNil(FlareGalleryImage(url: "x", alt: nil, onDownload: nil).onShow, "nothing to report without the host's callback")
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
        let small = PictureLoadingTests.encoded(16, 16), large = PictureLoadingTests.encoded(24, 24)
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
