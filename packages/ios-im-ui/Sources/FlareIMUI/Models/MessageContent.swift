import Foundation

/// Message body content — the data behind ``MessageContentView`` and the
/// content-type registry (spec `contentTypes.registered`). Products may add a
/// conforming type and register a builder via ``FlareContentRegistry``.
public protocol FlareMessageContent {
    /// Registry key (e.g. `text`, `image`, `card`).
    var type: String { get }
}

public struct FlareTextContent: FlareMessageContent {
    public let text: String
    /// Mentions the text body emphasizes, as UTF-16 offsets into `text`. Build them from the core's
    /// mention entities with ``FlareTextMentionSpan/spans(from:in:currentUserId:)``.
    public let mentions: [FlareTextMentionSpan]
    public init(_ text: String, mentions: [FlareTextMentionSpan] = []) {
        self.text = text; self.mentions = mentions
    }
    public var type: String { "text" }
}

/// A rich-text message: the RichDoc v2 document the core stores (`docJson`), the core's flat `plainText` of
/// it, and the message's own `title`. Drawn by ``RichTextMessageView``; the sender's Markdown source is not
/// part of it.
public struct FlareRichTextContent: FlareMessageContent {
    /// The document's JSON text, as the core sends it.
    public let docJson: String
    public let plainText: String
    public let title: String
    /// The host can restore the original source. Editing still needs the message's current permission.
    public let hasEditableSource: Bool
    public init(docJson: String, plainText: String = "", title: String = "", hasEditableSource: Bool = false) {
        self.docJson = docJson; self.plainText = plainText; self.title = title
        self.hasEditableSource = hasEditableSource
    }
    public var type: String { "richText" }
}

public struct FlareImageContent: FlareMessageContent {
    public let url: String
    public let thumbnailURL: String?
    /// The image description shown under the picture.
    public let alt: String?
    /// The image moves (GIF / APNG). Its one-line summary says so — a moving image reads as
    /// `[动图]`, not `[图片]` — so fill it from the source's format or MIME type.
    public let animated: Bool
    /// A copy of the full-size picture on this device that the host resolved through the SDK media cache — never an
    /// address taken from message content. Drawn in place of `url` and `thumbnailURL` when present
    /// (``flarePictureSource(_:preferThumbnail:)``).
    public let localPath: String?
    /// The picture's pixel size when the host knows it; the timeline reserves its frame at that aspect before it
    /// loads (``MessageContentView/imageSize(_:columnWidth:)``, `spec/image-frame-vectors.json`) instead of 4:3.
    public let width: Double?
    public let height: Double?
    /// The core's ready-to-draw placeholder (`content.image.source.placeholderDataUrl`, a `data:image/bmp;base64,…`
    /// URL, long side 16 px): drawn stretched over the frame until a picture has loaded.
    public let placeholderDataUrl: String?
    /// A copy of the thumbnail on this device, resolved like `localPath`; the bubble and album tiles draw it first.
    public let thumbnailLocalPath: String?
    public init(url: String, thumbnailURL: String? = nil, alt: String? = nil, animated: Bool = false,
                localPath: String? = nil, width: Double? = nil, height: Double? = nil, placeholderDataUrl: String? = nil,
                thumbnailLocalPath: String? = nil) {
        self.url = url; self.thumbnailURL = thumbnailURL; self.alt = alt; self.animated = animated
        self.localPath = localPath
        self.width = width; self.height = height
        self.placeholderDataUrl = placeholderDataUrl; self.thumbnailLocalPath = thumbnailLocalPath
    }
    public var type: String { "image" }
}

/// Where a message picture is drawn from (``flarePictureSource(_:preferThumbnail:)``).
public struct FlarePictureSource: Equatable, Sendable {
    /// The address to draw; empty when the picture has none.
    public let src: String
    /// `src` is one of the picture's local copies (``FlareImageContent/localPath``,
    /// ``FlareImageContent/thumbnailLocalPath``), which the host resolved through the SDK media cache — the only files
    /// on this device a message picture may draw.
    public let local: Bool
    public init(src: String, local: Bool) {
        self.src = src; self.local = local
    }
}

/// Where to draw `image` from. The bubble and an album's tiles prefer the thumbnail: the thumbnail's local copy, the
/// full size's local copy, the thumbnail's address, the full size's address. The preview and the gallery prefer the
/// full size: its local copy, its address, then the thumbnail's local copy and address. Local copies are the ones the
/// host resolved through the SDK media cache.
public func flarePictureSource(_ image: FlareImageContent, preferThumbnail: Bool = true) -> FlarePictureSource {
    func trimmed(_ value: String?) -> String { value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
    let thumbLocal = FlarePictureSource(src: trimmed(image.thumbnailLocalPath), local: true)
    let local = FlarePictureSource(src: trimmed(image.localPath), local: true)
    let thumb = FlarePictureSource(src: trimmed(image.thumbnailURL), local: false)
    let full = FlarePictureSource(src: trimmed(image.url), local: false)
    let order = preferThumbnail ? [thumbLocal, local, thumb, full] : [local, full, thumbLocal, thumb]
    return order.first { !$0.src.isEmpty } ?? FlarePictureSource(src: "", local: false)
}

/// An image-group (album) message: its `images` in order, each drawn and opened like an image message, and
/// the album's `description`.
public struct FlareImageGroupContent: FlareMessageContent {
    public let images: [FlareImageContent]
    public let description: String
    public init(images: [FlareImageContent], description: String = "") {
        self.images = images; self.description = description
    }
    public var type: String { "imageGroup" }
}

public struct FlareVideoContent: FlareMessageContent {
    public let url: String
    public let poster: String?
    public let durationSec: Int
    /// The sender's caption shown under the video.
    public let description: String?
    /// A host-resolved local copy, kept separate from the message's network address.
    public let localPath: String?
    public init(url: String, poster: String? = nil, durationSec: Int = 0, localPath: String? = nil,
                description: String? = nil) {
        self.url = url; self.poster = poster; self.durationSec = durationSec
        self.localPath = localPath
        self.description = description
    }
    public var type: String { "video" }
}

extension FlareMessageContent {
    var mediaCaption: String? {
        let raw = (self as? FlareImageContent)?.alt ?? (self as? FlareVideoContent)?.description
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}

public struct FlareAudioContent: FlareMessageContent {
    public let url: String
    public let durationSec: Int
    public init(url: String, durationSec: Int = 0) {
        self.url = url; self.durationSec = durationSec
    }
    public var type: String { "audio" }
}

public struct FlareFileContent: FlareMessageContent {
    public let name: String
    public let url: String
    public let sizeBytes: Int
    public init(name: String, url: String, sizeBytes: Int = 0) {
        self.name = name; self.url = url; self.sizeBytes = sizeBytes
    }
    public var type: String { "file" }
}

/// A shared location. `latitude` / `longitude` are WGS-84 and nil when the message carries none; `snapshotUrl` is the
/// static map the sender's server signed; `provider` is the app's map service, which the web kit opens.
public struct FlareLocationContent: FlareMessageContent {
    public let name: String
    public let address: String
    public let latitude: Double?
    public let longitude: Double?
    public let snapshotUrl: String?
    public let provider: FlareLocationProvider
    public init(name: String, address: String = "", latitude: Double? = nil, longitude: Double? = nil,
                snapshotUrl: String? = nil, provider: FlareLocationProvider = .osm) {
        self.name = name; self.address = address; self.latitude = latitude; self.longitude = longitude
        self.snapshotUrl = snapshotUrl; self.provider = provider
    }
    public var type: String { "location" }
}

public struct FlareStickerContent: FlareMessageContent {
    public let url: String
    /// Protocol pack identity — when set, resolves a bundled pack asset before `url`.
    public let packageId: String?
    public let stickerId: String?
    public let width: Int?
    public let height: Int?
    public init(url: String, packageId: String? = nil, stickerId: String? = nil,
                width: Int? = nil, height: Int? = nil) {
        self.url = url
        self.packageId = packageId
        self.stickerId = stickerId
        self.width = width
        self.height = height
    }
    public var type: String { "sticker" }
}

public struct FlareEmojiContent: FlareMessageContent {
    public let emoji: String
    public init(_ emoji: String) { self.emoji = emoji }
    public var type: String { "emoji" }
}

/// A personal or group card, or a plain fallback for another card body.
public struct FlareCardContent: FlareMessageContent {
    public enum Kind: Sendable {
        case personal, group, unknown, generic
    }

    public let kind: Kind
    public let title: String
    public let titleIsFallback: Bool
    public let subtitle: String?
    public let imageURL: String?
    /// A display-safe line supplied by the host. A contact's raw subtitle can contain an account handle.
    public let sourceLabel: String?
    public let userId: String?
    public init(title: String, subtitle: String? = nil, imageURL: String? = nil, sourceLabel: String? = nil,
                userId: String? = nil, kind: Kind? = nil, titleIsFallback: Bool = false) {
        self.titleIsFallback = titleIsFallback
        self.title = title; self.subtitle = subtitle; self.imageURL = imageURL; self.sourceLabel = sourceLabel
        self.kind = kind ?? (userId == nil ? .generic : .personal)
        let id = userId?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.userId = self.kind == .personal && id?.isEmpty == false ? id : nil
    }
    public var type: String { "card" }
}

/// System/notification line — rendered centred without a bubble.
public struct FlareNotificationContent: FlareMessageContent {
    public let text: String
    public init(_ text: String) { self.text = text }
    public var type: String { "notification" }
}

public struct FlarePlaceholderContent: FlareMessageContent {
    public let label: String
    public init(_ label: String) { self.label = label }
    public var type: String { "placeholder" }
}

/// Carries a product/registered type (`vote`, `task`…) with a plain fallback
/// label; register a builder for `contentType` to render it natively.
public struct FlarePollContent: FlareMessageContent {
    public let id: String
    public let title: String
    public let options: [String]
    public init(id: String, title: String, options: [String] = []) {
        self.id = id
        self.title = title
        self.options = options
    }
    public var type: String { "vote" }
}

public struct FlareTaskContent: FlareMessageContent {
    public let id: String
    public let title: String
    public let detail: String
    public let done: Bool
    public init(id: String, title: String, detail: String = "", done: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.done = done
    }
    public var type: String { "task" }
}

public struct FlareCalendarContent: FlareMessageContent {
    public let id: String
    public let title: String
    public let timeRange: String
    public init(id: String, title: String, timeRange: String = "") {
        self.id = id
        self.title = title
        self.timeRange = timeRange
    }
    public var type: String { "schedule" }
}

public struct FlareMiniAppContent: FlareMessageContent {
    public let appId: String
    public let title: String
    public let pagePath: String
    public let thumbnailUrl: String?
    public let description: String?
    public init(appId: String, title: String, pagePath: String = "", thumbnailUrl: String? = nil, description: String? = nil) {
        self.appId = appId
        self.title = title
        self.pagePath = pagePath
        self.thumbnailUrl = thumbnailUrl
        self.description = description
    }
    public var type: String { "miniProgram" }
}

public struct FlareAnnouncementContent: FlareMessageContent {
    public let id: String
    public let title: String
    public let body: String
    public init(id: String, title: String, body: String = "") {
        self.id = id
        self.title = title
        self.body = body
    }
    public var type: String { "announcement" }
}

public struct FlareLinkCardContent: FlareMessageContent {
    public let url: String
    public let title: String
    public let siteName: String?
    public let description: String?
    public let imageURL: String?
    public init(url: String, title: String, siteName: String? = nil, description: String? = nil, imageURL: String? = nil) {
        self.url = url; self.title = title; self.siteName = siteName
        self.description = description; self.imageURL = imageURL
    }
    public var type: String { "linkCard" }
}

public struct FlareGenericContent: FlareMessageContent {
    public let contentType: String
    /// The custom body's own type (a plugin card's `flare.plugin.message.v1`): a host registration under
    /// `contentType:subtype` wins over one under `contentType` (renderers and surfaces alike).
    public let subtype: String?
    public let label: String
    /// How many items the type carries — a merged forward's messages, an album's images; 0 when it
    /// carries none. Its one-line summary counts them (`[多图] 4 张`). Same name and meaning as
    /// Compose's `FlareGenericContent.itemCount`.
    public let itemCount: Int
    /// Opaque data for a registered renderer. The kit never evaluates it.
    public let payloadJson: String?
    /// The custom message's localized preview. Its renderer still receives the original body label.
    public let summary: String?
    public init(contentType: String, label: String, itemCount: Int = 0, payloadJson: String? = nil,
                subtype: String? = nil, summary: String? = nil) {
        self.contentType = contentType; self.label = label; self.itemCount = itemCount
        self.payloadJson = payloadJson; self.subtype = subtype
        self.summary = summary
    }
    public var type: String { contentType }
}

/// Where a message's picture, video or file stands on this device, as the host knows it: not saved (`idle`, or
/// `failed` — a save that can be tried again), being saved (`downloading`), or saved (`done`). A saved one's key is a
/// folder that shows it where it was saved. A missing copy stays visibly moved until the user saves it again.
public enum FlareMediaDownloadStatus: Sendable, Equatable { case idle, downloading, done, failed, moved }

public struct FlareMediaDownloadState: Sendable, Equatable {
    public let status: FlareMediaDownloadStatus
    /// How far a save under way is, 0–100.
    public let progressPct: Int
    /// An optional localized explanation for assistive technology on a failed save.
    public let failureHint: String?
    /// Last path component of a verified local copy, never a remote URL.
    public let fileName: String?
    public let onCancel: (@MainActor @Sendable () -> Void)?

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.status == rhs.status && lhs.progressPct == rhs.progressPct && lhs.failureHint == rhs.failureHint &&
            lhs.fileName == rhs.fileName && (lhs.onCancel == nil) == (rhs.onCancel == nil)
    }

    public init(status: FlareMediaDownloadStatus = .idle, progressPct: Int = 0, failureHint: String? = nil,
                fileName: String? = nil, onCancel: (@MainActor @Sendable () -> Void)? = nil) {
        self.fileName = fileName
        self.onCancel = onCancel
        self.failureHint = failureHint
        self.status = status; self.progressPct = progressPct
    }
    public var isDownloading: Bool { status == .downloading }
    /// The file is saved on this device: its key shows it in its folder instead of saving it again.
    public var isSaved: Bool { status == .done }
}
