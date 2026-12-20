import Foundation

/// One bounded, decoded photo per URL across conversation rows, headers and messages.
/// The kit's ImageIO decoder makes an oriented first-frame thumbnail off the UI actor.
@MainActor
final class AvatarImageLoader {
    @MainActor
    final class Photo {
        let url: URL
        let localFile: URL?
        let image: FlarePlatformImage

        init(url: URL, localFile: URL? = nil, image: FlarePlatformImage) {
            self.url = url
            self.localFile = localFile
            self.image = image
        }
    }

    static let shared = AvatarImageLoader()
    private let photos = NSCache<NSURL, Photo>()
    private var pending: [URL: Task<Photo?, Error>] = [:]
    private let download: @MainActor (URL) async throws -> Data

    init(download: @escaping @MainActor (URL) async throws -> Data = flareLoadAnimatedData) {
        self.download = download
        photos.countLimit = 256
        photos.totalCostLimit = 24 * 1024 * 1024
    }

    private func cacheKey(for url: URL, localFile: URL?) -> URL {
        if let localFile, localFile.isFileURL { return localFile }
        return url
    }

    func cached(_ url: URL, localFile: URL? = nil) -> Photo? {
        photos.object(forKey: cacheKey(for: url, localFile: localFile) as NSURL)
    }

    /// `localFile` is the row's own copy of `url` (only ever a path the host passed explicitly).
    func photo(for url: URL, localFile: URL? = nil) async -> Photo? {
        for attempt in 0...2 {
            guard !Task.isCancelled else { return nil }
            if let photo = cached(url, localFile: localFile) { return photo }
            do {
                let photo = try await request(url, localFile: localFile).value
                return Task.isCancelled ? nil : photo
            } catch {
                // A transport cancellation can leave a visible row mounted. A
                // disappeared row, an HTTP error or a bad image never retries.
                guard attempt < 2, !Task.isCancelled,
                      error is CancellationError || (error as? URLError)?.code == .cancelled else { return nil }
                do { try await Task.sleep(for: .milliseconds(50 << attempt)) }
                catch { return nil }
            }
        }
        return nil
    }

    /// The request belongs to the active cache key (`localFile` when present, else `url`).
    /// Recycling one row must not cancel a download that other rows are still awaiting.
    private func request(_ url: URL, localFile: URL?) -> Task<Photo?, Error> {
        let key = cacheKey(for: url, localFile: localFile)
        if let task = pending[key] { return task }
        let task = Task<Photo?, Error> {
            defer { pending[key] = nil }
            let data = try await data(for: url, localFile: localFile)
            guard let image = await flareDecodeAnimatedDataAsync(data, firstFrameOnly: true)?.frames.first else {
                return nil
            }
            let photo = Photo(url: url, localFile: localFile, image: image)
            photos.setObject(photo, forKey: key as NSURL, cost: Int(image.size.width * image.size.height) * 4)
            return photo
        }
        pending[key] = task
        return task
    }

    /// The row's own copy read off the UI actor; the network when there is none or it
    /// cannot be read. Only a file URL is read from disk.
    private func data(for url: URL, localFile: URL?) async throws -> Data {
        if let file = localFile, file.isFileURL,
           let data = try? await Task.detached(priority: .userInitiated, operation: { try Data(contentsOf: file) }).value {
            return data
        }
        return try await download(url)
    }
}
