import ImageIO
import SwiftUI

/// Shows a private in-memory image through the regular preview with only close and zoom controls.
public struct FlareProtectedImageViewer: View {
    private let load: () async -> Data?
    private let onOpened: () -> Void
    private let onUnavailable: () -> Void
    private let onClose: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var image: CGImage?
    @State private var opened = false

    public init(load: @escaping () async -> Data?, onOpened: @escaping () -> Void,
                onUnavailable: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.load = load; self.onOpened = onOpened; self.onUnavailable = onUnavailable; self.onClose = onClose
    }

    public var body: some View {
        Group {
            if scenePhase != .active {
                Color.black.ignoresSafeArea().accessibilityHidden(true)
            } else {
                ImagePreviewView(show: true, imageSrc: "", loading: image == nil, onClose: close,
                                 imageContent: image.map { bitmap in
                    AnyView(Image(decorative: bitmap, scale: 1).resizable().scaledToFit()
                        .privacySensitive()
                        .onAppear {
                            guard !opened else { return }
                            opened = true
                            onOpened()
                        })
                })
            }
        }
        .task {
            let decoded = await load().flatMap(Self.decode)
            guard !Task.isCancelled else { return }
            if let decoded { image = decoded } else { onUnavailable() }
        }
        .onDisappear { image = nil }
    }

    private func close() {
        image = nil
        onClose()
    }

    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096,
            kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    }
}
