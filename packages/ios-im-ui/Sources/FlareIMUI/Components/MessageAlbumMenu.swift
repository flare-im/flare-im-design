import SwiftUI

/// The two media actions on a message or one album tile.
public enum FlareMediaSaveAction: String, Sendable { case save, locate }

/// Keep the original position even when two pictures have identical URLs or a cached path changes.
struct MessageAlbumTiles: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }

    static func index(at point: CGPoint, frames: [Int: CGRect]) -> Int? {
        frames.first { $0.value.contains(point) }?.key
    }
}

struct MessageAlbumMenuKey: EnvironmentKey {
    static let defaultValue: ((Int) -> Void)? = nil
}

extension EnvironmentValues {
    var messageAlbumMenu: ((Int) -> Void)? {
        get { self[MessageAlbumMenuKey.self] }
        set { self[MessageAlbumMenuKey.self] = newValue }
    }
}

extension FlareMessageMenuSource {
    /// Keep the P5 menu and its permission checks. Only the media actions are scoped to a tile.
    func targeting(_ message: FlareMessageData, index: Int?, state: FlareMediaDownloadState?,
                   strings: FlareStrings = FlareStrings()) -> Self {
        if state?.isDownloading == true {
            return Self(availability: availability, prefetch: prefetch,
                        hiddenActions: hiddenActions.union(["save", "locate"]),
                        extraActions: { row in
                            var extras = extraActions(row)
                            if state?.onCancel != nil && !hiddenActions.contains("save") {
                                extras.append(.init(id: "cancelSave", label: strings.mediaCancelSave, icon: "close"))
                            }
                            return extras
                        }, perform: { row, id in
                            if id == "cancelSave", row.id == message.id {
                                Task { @MainActor in state?.onCancel?() }
                            } else { perform(row, id) }
                        })
        }
        guard let album = message.content as? FlareImageGroupContent else { return self }
        let valid = index.flatMap { album.images.indices.contains($0) ? $0 : nil }
        let allowed = valid != nil && albumAction != nil
        return Self(availability: availability, prefetch: prefetch,
                    hiddenActions: allowed ? hiddenActions : hiddenActions.union(["save", "locate"]),
                    extraActions: extraActions, mediaSaved: { _ in state?.isSaved == true },
                    perform: { row, id in
                        guard let action = FlareMediaSaveAction(rawValue: id) else { return perform(row, id) }
                        guard let valid, row.id == message.id, availability(row)?.canSave == true else { return }
                        albumAction?(row, valid, action)
                    })
    }
}

/// Both the touch and pointer surfaces use these labels. Screen width, not input device, selects the wording.
struct MessageMediaMenu {
    let index: Int?
    let state: FlareMediaDownloadState?

    func labels(for message: FlareMessageData, wide: Bool, strings: FlareStrings) -> FlareStrings {
        var labels = strings
        labels.messageActionLocate = flareMediaLocateLabel(wide: wide, strings: strings)
        if state?.status == .moved { labels.messageActionSave = strings.mediaResave }
        if let album = message.content as? FlareImageGroupContent, let index, album.images.indices.contains(index) {
            let position = strings.imagePreviewPosition(index + 1, album.images.count)
            labels.messageActionSave += " · \(position)"
            labels.messageActionLocate += " · \(position)"
        }
        return labels
    }
}
