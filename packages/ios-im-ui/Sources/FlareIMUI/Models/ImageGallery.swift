import Foundation

/// A single message or one *original* album position. Never infer an index from a URL.
public func flareMediaDownloadStateKey(_ message: FlareMessageData, imageIndex: Int? = nil) -> String? {
    guard !message.isDeleted, !message.isRecalled, !message.isEphemeral else { return nil }
    switch message.content {
    case let album as FlareImageGroupContent:
        guard let imageIndex, album.images.indices.contains(imageIndex) else { return nil }
        return "\(message.id)#image:\(imageIndex)"
    case is FlareImageContent, is FlareVideoContent, is FlareFileContent, is FlareAudioContent:
        return message.id
    default: return nil
    }
}

// A conversation's image gallery: the pictures a full-screen preview opened from a timeline pages through. The rule
// is shared with the other three kits (`spec/image-gallery-vectors.json`).

/// One picture of the gallery: the message it belongs to, its place in that message, and the picture.
public struct FlareImageGalleryItem: Equatable {
    public let messageId: String
    public let index: Int
    public let image: FlareImageContent

    public init(messageId: String, index: Int, image: FlareImageContent) {
        self.messageId = messageId; self.index = index; self.image = image
    }

    /// The address the preview loads: the host-resolved local copy (``FlareImageContent/localPath``), else the
    /// full-size image, else its thumbnail — ``flarePictureSource(_:preferThumbnail:)``. A picture the SDK has cached
    /// may carry only its local copy and still belongs to the gallery; one with nothing to load does not.
    public var source: String {
        flarePictureSource(image, preferThumbnail: false).src
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.messageId == rhs.messageId && lhs.index == rhs.index && lhs.source == rhs.source && lhs.image.alt == rhs.image.alt
    }
}

/// Every picture of every image and album message in `messages` (timeline order, oldest first), skipping recalled
/// messages and pictures with nothing to load.
public func flareImageGalleryItems(_ messages: [FlareMessageData]) -> [FlareImageGalleryItem] {
    var items: [FlareImageGalleryItem] = []
    for message in messages where !message.isRecalled && !message.isDeleted && !message.isEphemeral {
        let images: [FlareImageContent]
        switch message.content {
        case let image as FlareImageContent: images = [image]
        case let album as FlareImageGroupContent: images = album.images
        default: images = []
        }
        for (index, image) in images.enumerated() {
            let item = FlareImageGalleryItem(messageId: message.id, index: index, image: image)
            if !item.source.isEmpty { items.append(item) }
        }
    }
    return items
}

/// Where a gallery of `items` starts for a tap on the picture at `index` of message `messageId`; nil when it is not
/// in the gallery.
public func flareImageGalleryStart(_ items: [FlareImageGalleryItem], messageId: String, index: Int) -> Int? {
    items.firstIndex { $0.messageId == messageId && $0.index == index }
}

/// The gallery of the timeline a message body is drawn in: the timeline's messages, read only when a picture opens,
/// the host's download and reveal handlers for a picture of one of them, and `onShow` (message id, picture index),
/// called as the gallery shows each picture.
struct FlareImageGallerySource {
    let messages: [FlareMessageData]
    let download: ((FlareMessageData, FlareMessageContent) -> Void)?
    var reveal: ((FlareMessageData, FlareMessageContent) -> Void)? = nil
    var albumAction: ((FlareMessageData, Int, FlareMediaSaveAction) -> Void)? = nil
    var states: [String: FlareMediaDownloadState] = [:]
    var row: FlareMessageData? = nil
    var retry: (@MainActor (FlareImageGalleryItem) async -> FlareImageContent?)? = nil
    var onShow: ((_ messageId: String, _ index: Int) -> Void)? = nil

    func downloadAction(_ owner: FlareMessageData, index: Int) -> (() -> Void)? {
        action(.save, owner: owner, index: index, handler: download)
    }

    func revealAction(_ owner: FlareMessageData, index: Int) -> (() -> Void)? {
        action(.locate, owner: owner, index: index, handler: reveal)
    }

    private func action(_ action: FlareMediaSaveAction, owner: FlareMessageData, index: Int,
                        handler: ((FlareMessageData, FlareMessageContent) -> Void)?) -> (() -> Void)? {
        guard !owner.isDeleted, !owner.isRecalled, !owner.isEphemeral else { return nil }
        if let album = owner.content as? FlareImageGroupContent {
            guard album.images.indices.contains(index) else { return nil }
            if let albumAction { return { albumAction(owner, index, action) } }
            return handler.map { handle in { handle(owner, album.images[index]) } }
        }
        return handler.map { handle in { handle(owner, owner.content) } }
    }
}
