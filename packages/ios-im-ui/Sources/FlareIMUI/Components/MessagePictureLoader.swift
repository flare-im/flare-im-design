import ImageIO
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// How large a message picture is decoded: enough pixels to cover a frame (`fill`, in pixels), or at most `fit` pixels
/// on its long side. Never more than the picture has.
enum FlarePictureSize: Hashable {
    case fill(width: Int, height: Int)
    case fit(Int)

    /// The gallery's full size: the long side of the default send compression (2560 px).
    static let gallery = FlarePictureSize.fit(2560)
    /// A gallery thumbnail drawn behind the full size while it loads.
    static let galleryThumbnail = FlarePictureSize.fit(1024)

    /// Covering a frame of `size` points at `scale`.
    static func cover(_ size: CGSize, scale: CGFloat) -> FlarePictureSize {
        .fill(width: max(1, Int((size.width * scale).rounded(.up))), height: max(1, Int((size.height * scale).rounded(.up))))
    }

    /// The long-side pixel limit ImageIO takes for a picture of `width` × `height` pixels (as displayed).
    func maxPixel(width: Int, height: Int) -> Int {
        let longest = max(width, height)
        switch self {
        case let .fill(w, h):
            let factor = max(Double(w) / Double(width), Double(h) / Double(height))
            return max(1, min(longest, Int((Double(longest) * factor).rounded(.up))))
        case let .fit(limit):
            return max(1, min(longest, limit))
        }
    }
}

/// Message pictures decoded at the size they are drawn (ImageIO thumbnails, EXIF orientation applied) and kept in
/// memory by address and size, so a picture drawn again — a row scrolled back, a gallery page revisited — shows at
/// once. A file is read only from a `file:` URL, which ``flarePictureURL(_:local:)`` gives only for a host's
/// local copy.
@MainActor
final class FlarePictureLoader {
    static let shared = FlarePictureLoader()

    private let images = FlareMemoryCache<CGImage>(costLimit: 96 * 1024 * 1024)
    private var pending: [String: Task<CGImage?, Never>] = [:]
    private let fetch: @Sendable (URL) async throws -> Data

    init(fetch: @escaping @Sendable (URL) async throws -> Data = { try await URLSession.shared.data(from: $0).0 }) {
        self.fetch = fetch
    }

    private func key(_ url: URL, _ size: FlarePictureSize) -> String { "\(size)|\(url.absoluteString)" }

    func cached(_ url: URL, _ size: FlarePictureSize) -> CGImage? {
        images[key(url, size)]
    }

    /// The picture at `url` decoded to `size`; nil when it cannot be read or decoded.
    func load(_ url: URL, _ size: FlarePictureSize) async -> CGImage? {
        if let image = cached(url, size) { return image }
        return await request(url, size).value
    }

    // The request belongs to the address and size: a row recycled mid-load does not cancel what others await.
    private func request(_ url: URL, _ size: FlarePictureSize) -> Task<CGImage?, Never> {
        let key = key(url, size)
        if let task = pending[key] { return task }
        let fetch = fetch
        let task = Task<CGImage?, Never> {
            defer { pending[key] = nil }
            let image: CGImage?
            if url.isFileURL {
                image = await Task.detached(priority: .userInitiated) {
                    CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { Self.decode($0, size) }
                }.value
            } else {
                guard let data = try? await fetch(url) else { return nil }
                image = await Task.detached(priority: .userInitiated) {
                    CGImageSourceCreateWithData(data as CFData, nil).flatMap { Self.decode($0, size) }
                }.value
            }
            if let image { images.set(image, for: key, cost: image.bytesPerRow * image.height) }
            return image
        }
        pending[key] = task
        return task
    }

    private static let placeholders = FlareMemoryCache<CGImage>(countLimit: 256)

    /// The core's placeholder (a `data:…;base64,` URL) decoded once and remembered by its data URL; nil when it is
    /// not one or does not decode.
    static func placeholder(_ dataUrl: String?) -> CGImage? {
        guard let dataUrl, dataUrl.hasPrefix("data:"), let comma = dataUrl.firstIndex(of: ","),
              dataUrl[..<comma].hasSuffix(";base64") else { return nil }
        if let known = placeholders[dataUrl] { return known }
        guard let data = Data(base64Encoded: String(dataUrl[dataUrl.index(after: comma)...])),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        placeholders.set(image, for: dataUrl)
        return image
    }

    /// The first frame of `source` decoded to `size`, oriented.
    nonisolated static func decode(_ source: CGImageSource, _ size: FlarePictureSize) -> CGImage? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0 else { return nil }
        // Orientations 5–8 turn the picture a quarter: its displayed sides swap.
        let turned = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: size.maxPixel(width: turned ? height : width, height: turned ? width : height),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// A least-recently-used memory cache bounded by count and cost, emptied on a memory warning. Unlike NSCache it keeps
/// what fits until then, so a picture drawn again really is in memory.
@MainActor
final class FlareMemoryCache<Value> {
    private var values: [String: (value: Value, cost: Int)] = [:]
    private var order: [String] = []
    private var cost = 0
    private let countLimit: Int
    private let costLimit: Int

    init(countLimit: Int = .max, costLimit: Int = .max) {
        self.countLimit = countLimit; self.costLimit = costLimit
        #if canImport(UIKit)
        NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil,
                                               queue: .main) { [weak self] _ in Task { @MainActor in self?.removeAll() } }
        #endif
    }

    subscript(key: String) -> Value? {
        guard let entry = values[key] else { return nil }
        order.removeAll { $0 == key }
        order.append(key)
        return entry.value
    }

    func set(_ value: Value, for key: String, cost: Int = 0) {
        if let old = values[key] { self.cost -= old.cost; order.removeAll { $0 == key } }
        values[key] = (value, cost)
        order.append(key)
        self.cost += cost
        while order.count > countLimit || (self.cost > costLimit && order.count > 1) {
            let oldest = order.removeFirst()
            self.cost -= values.removeValue(forKey: oldest)?.cost ?? 0
        }
    }

    func removeAll() {
        values = [:]; order = []; cost = 0
    }
}

/// What a ``FlarePicture`` draws now.
enum FlarePicturePhase {
    /// Nothing has shown yet: the placeholder (the core's placeholder picture when there is one).
    case empty
    case success(CGImage)
    case failure
}

/// A message picture from ``FlarePictureLoader``, decoded at `size`. When its address changes it keeps drawing the last
/// picture it showed until the new one has loaded; only before any picture has shown is it `empty`. A picture already
/// in memory draws on the first frame. `attempt` reloads after a failure.
struct FlarePicture: View {
    let url: URL?
    let size: FlarePictureSize
    var attempt = 0
    /// Nil for ``FlarePictureLoader/shared``.
    var loader: FlarePictureLoader? = nil
    let content: (FlarePicturePhase) -> AnyView

    private struct Load: Equatable {
        let url: URL?
        let size: FlarePictureSize
        let attempt: Int
    }

    @State private var shown: CGImage?
    @State private var failed: Load?

    /// The phase for the current address: its picture once in memory; a failure of this very load; else the last
    /// picture shown; else empty.
    static func phase(cached: CGImage?, failed: Bool, shown: CGImage?) -> FlarePicturePhase {
        if let cached { return .success(cached) }
        if failed { return .failure }
        if let shown { return .success(shown) }
        return .empty
    }

    var body: some View {
        let loader = loader ?? .shared
        let load = Load(url: url, size: size, attempt: attempt)
        content(Self.phase(cached: url.flatMap { loader.cached($0, size) }, failed: failed == load, shown: shown))
            .task(id: load) {
                guard let url = load.url else { return }
                if let image = await loader.load(url, load.size) {
                    shown = image
                } else if !Task.isCancelled {
                    failed = load
                }
            }
    }
}

/// The core's placeholder picture (``FlareImageContent/placeholderDataUrl``) stretched over its frame, else `fallback`.
struct FlarePicturePlaceholder<Fallback: View>: View {
    let dataUrl: String?
    @ViewBuilder let fallback: () -> Fallback

    var body: some View {
        if let image = FlarePictureLoader.placeholder(dataUrl) {
            Image(decorative: image, scale: 1).resizable().interpolation(.medium).accessibilityHidden(true)
        } else {
            fallback()
        }
    }
}
