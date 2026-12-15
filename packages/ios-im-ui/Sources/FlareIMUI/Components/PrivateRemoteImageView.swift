import SwiftUI

/// Private signed images share an ephemeral session. No URL cache, cookies or stored credentials.
struct PrivateRemoteImageView: View {
    let url: URL
    let label: String
    let failure: String
    var contentMode: ContentMode = .fit
    @State private var data: Data?
    @State private var failed = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    /// An ephemeral session: no URL cache, no cookies, no credential store — nothing of the grant reaches a disk.
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        return URLSession(configuration: configuration)
    }()

    static func load(_ url: URL) async -> Data? {
        if url.scheme == "data" { return try? Data(contentsOf: url) }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData)
        request.httpShouldHandleCookies = false
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true else { return nil }
        return data
    }

    var body: some View {
        Group {
            if let data {
                PrivateMemoryImageView(data: data, alt: label, maxPixelSize: 2048, contentMode: contentMode)
                    .privacySensitive()
                    .allowsHitTesting(false)
            } else if failed {
                Text(failure)
                    .font(.system(size: FlareSizes.fontSizeSm))
                    .foregroundColor(FlareColors.of(scheme, brand: flareBrandTheme).errorText)
            } else {
                ProgressView()
            }
        }
        .task(id: url) {
            data = nil; failed = false
            let loaded = await Self.load(url)
            guard !Task.isCancelled else { return }
            data = loaded; failed = loaded == nil
        }
    }
}
