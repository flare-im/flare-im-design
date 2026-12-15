import SwiftUI

private struct ImageRetryKey: EnvironmentKey {
    static let defaultValue: (@MainActor (FlareImageGalleryItem) async -> FlareImageContent?)? = nil
}

extension EnvironmentValues {
    var imageRetry: (@MainActor (FlareImageGalleryItem) async -> FlareImageContent?)? {
        get { self[ImageRetryKey.self] }
        set { self[ImageRetryKey.self] = newValue }
    }
}

public extension View {
    /// The host must reauthorize the original row and picture position, or return nil.
    func flareImageRetry(_ retry: @escaping @MainActor (FlareImageGalleryItem) async -> FlareImageContent?) -> some View {
        environment(\.imageRetry, retry)
    }
}

struct PreviewOriginalImage<Content: View>: View {
    let source: FlarePictureSource
    let thumbnail: FlarePictureSource?
    let animated: Bool
    let retry: (@MainActor () async -> FlareImageContent?)?
    let content: (Image) -> Content

    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @State private var renewed: FlarePictureSource?
    @State private var refreshing = false
    @State private var attempt = 0

    private var current: FlarePictureSource { renewed ?? source }

    var body: some View {
        Group {
            if refreshing {
                fallback(loading: true)
            } else if let url = flarePictureURL(current.src, local: current.local) {
                if animated {
                    FlareAnimatedBundleImage(url: url, previewFrame: { AnyView(content($0)) }) {
                        still(url)
                    }.id(attempt)
                } else {
                    still(url).id(attempt)
                }
            } else {
                fallback(loading: false)
            }
        }
        .task(id: attempt) {
            guard refreshing else { return }
            if !current.local, let url = flarePictureURL(current.src) {
                URLCache.shared.removeCachedResponse(for: URLRequest(url: url))
            }
            if let retry {
                let image = await retry()
                guard !Task.isCancelled else { return }
                renewed = image.map { flarePictureSource($0, preferThumbnail: false) } ?? .init(src: "", local: false)
            }
            refreshing = false
        }
    }

    private func still(_ url: URL) -> some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image): content(image)
            case .failure: fallback(loading: false)
            default: fallback(loading: true)
            }
        }
    }

    private func fallback(loading: Bool) -> some View {
        let colors = FlareColors.of(scheme, brand: brand)
        return ZStack {
            if let thumbnail, thumbnail != source, let url = flarePictureURL(thumbnail.src, local: thumbnail.local) {
                AsyncImage(url: url) { image in image.resizable().scaledToFit() } placeholder: { Color.clear }
                    .accessibilityHidden(true)
            }
            if loading {
                ProgressView().tint(colors.mediaOnStage)
            } else {
                VStack(spacing: FlareSizes.spacingSm) {
                    IconView("image", size: FlareSizes.iconSizeXl, color: colors.mediaOnStage)
                        .accessibilityHidden(true)
                    Text(strings.imageLoadFailed).foregroundColor(colors.mediaOnStage)
                    if retry != nil || !source.src.isEmpty {
                        ButtonView(label: strings.retry, size: .sm) {
                            guard !refreshing else { return }
                            refreshing = true
                            attempt += 1
                        }
                    }
                }
                .padding(FlareSizes.spacingMd)
                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd).fill(colors.mediaStageShade))
            }
        }
    }
}

struct ImagePreviewTransform {
    var turns = 0
    var scale: CGFloat = 1
    var pan = CGSize.zero
    private var baseScale: CGFloat?
    private var basePan: CGSize?

    init(turns: Int = 0, scale: CGFloat = 1) {
        self.turns = turns
        self.scale = scale
    }

    mutating func rotate(minimum: CGFloat) {
        self = Self(turns: (turns + 1) % 4, scale: minimum)
    }

    mutating func toggle(minimum: CGFloat, maximum: CGFloat) {
        self = Self(turns: turns, scale: scale > minimum ? minimum : min(2 * minimum, maximum))
    }

    func frame(_ size: CGSize) -> CGSize {
        turns.isMultiple(of: 2) ? size : CGSize(width: size.height, height: size.width)
    }

    mutating func zoom(_ amount: CGFloat, minimum: CGFloat, maximum: CGFloat, size: CGSize) {
        let base = baseScale ?? scale
        baseScale = base
        scale = min(maximum, max(minimum, amount * base))
        pan = clamped(pan, size: size)
    }

    mutating func drag(_ value: CGSize, size: CGSize) {
        let base = basePan ?? pan
        basePan = base
        pan = clamped(CGSize(width: base.width + value.width, height: base.height + value.height), size: size)
    }

    mutating func endDrag() { basePan = nil }
    mutating func endZoom() { baseScale = nil }

    private func clamped(_ proposed: CGSize, size: CGSize) -> CGSize {
        let x = max(0, size.width * (scale - 1) / 2)
        let y = max(0, size.height * (scale - 1) / 2)
        return CGSize(width: min(x, max(-x, proposed.width)), height: min(y, max(-y, proposed.height)))
    }
}
