import SwiftUI

/// Context passed to every content renderer. `messageId` is the message's id in the core (its server id, else the
/// client id it was sent with) and `conversationId` the conversation the list shows; both are nil where the body is
/// drawn outside a message (a preview, a standalone body without them).
///
/// `senderId` is the id of the message's sender (nil outside a message row). `senderName` is the host's display name
/// for that message, trimmed, and nil when blank: it never falls back to the id or a placeholder word, so a renderer
/// decides itself how to write a sender without a name.
///
/// `selectionMode` is true while the row is in multi-select: the content is inert (the kit also stops it taking
/// taps) and a tap anywhere on the row toggles its selection. `surface` is the surface the row draws the body on;
/// on ``FlareMessageSurface/card`` the renderer's own shell is the surface and nothing is drawn around it.
public struct FlareContentContext {
    public let isSelf: Bool
    public let previewMode: Bool
    public let senderName: String?
    public let senderId: String?
    public let mediaState: FlareMediaDownloadState?
    public let onMediaAction: ((FlareMessageContent) -> Void)?
    public let messageId: String?
    public let conversationId: String?
    public let selectionMode: Bool
    public let surface: FlareMessageSurface?

    public init(
        isSelf: Bool,
        previewMode: Bool = false,
        senderName: String? = nil,
        senderId: String? = nil,
        mediaState: FlareMediaDownloadState? = nil,
        onMediaAction: ((FlareMessageContent) -> Void)? = nil,
        messageId: String? = nil,
        conversationId: String? = nil,
        selectionMode: Bool = false,
        surface: FlareMessageSurface? = nil
    ) {
        self.isSelf = isSelf
        self.previewMode = previewMode
        let name = senderName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.senderName = name.isEmpty ? nil : name
        self.senderId = senderId
        self.mediaState = mediaState
        self.onMediaAction = onMediaAction
        self.messageId = messageId
        self.conversationId = conversationId
        self.selectionMode = selectionMode
        self.surface = surface
    }

    /// The same context with some fields replaced.
    func with(messageId: String?? = nil, conversationId: String?? = nil, selectionMode: Bool? = nil,
              surface: FlareMessageSurface?? = nil) -> FlareContentContext {
        FlareContentContext(isSelf: isSelf, previewMode: previewMode, senderName: senderName, senderId: senderId,
                            mediaState: mediaState,
                            onMediaAction: (selectionMode ?? self.selectionMode) ? nil : onMediaAction,
                            messageId: messageId ?? self.messageId, conversationId: conversationId ?? self.conversationId,
                            selectionMode: selectionMode ?? self.selectionMode, surface: surface ?? self.surface)
    }
}

public typealias FlareContentBuilder = (FlareMessageContent, FlareContentContext) -> AnyView

private struct ContentRenderersKey: EnvironmentKey {
    static let defaultValue: [String: FlareContentBuilder] = [:]
}
private struct ContentSurfacesKey: EnvironmentKey {
    static let defaultValue: [String: FlareMessageRegisteredSurface] = [:]
}
private struct MessageCardQuoteKey: EnvironmentKey {
    static let defaultValue: AnyView? = nil
}
private struct MessageCardShellKey: EnvironmentKey {
    static let defaultValue = false
}
extension EnvironmentValues {
    /// The body sits in the kit card shell: it fills the shell's width (a location's map runs edge to edge).
    var flareInMessageCardShell: Bool {
        get { self[MessageCardShellKey.self] }
        set { self[MessageCardShellKey.self] = newValue }
    }
}
public extension EnvironmentValues {
    var flareContentRenderers: [String: FlareContentBuilder] {
        get { self[ContentRenderersKey.self] }
        set { self[ContentRenderersKey.self] = newValue }
    }

    /// The surfaces the host registered by content key (`type:subtype` or `type`), for content the kit does not
    /// know: ``FlareMessageRegisteredSurface/card`` or ``FlareMessageRegisteredSurface/bareMedia``. Every custom body
    /// (plugin cards, red packets) is already a card without registering.
    var flareContentSurfaces: [String: FlareMessageRegisteredSurface] {
        get { self[ContentSurfacesKey.self] }
        set { self[ContentSurfacesKey.self] = newValue }
    }

    /// The quote of a quoting card message, which the card's shell draws inside itself at its top
    /// (``FlareMessageCardQuoteSlot``). Nil everywhere else.
    var flareMessageCardQuote: AnyView? {
        get { self[MessageCardQuoteKey.self] }
        set { self[MessageCardQuoteKey.self] = newValue }
    }
}

/// The quote slot of a card shell: a quoting card message's quote, drawn inside the shell at its top. The kit's card
/// shells (``PluginView``, the shell of the built-in card bodies) place it; a custom card renderer places it at the
/// top of its own shell. Draws nothing outside a quoting card.
public struct FlareMessageCardQuoteSlot: View {
    @Environment(\.flareMessageCardQuote) private var quote
    public init() {}
    public var body: some View {
        if let quote { quote }
    }
}

private struct MessageConversationIdKey: EnvironmentKey {
    static let defaultValue: String? = nil
}
extension EnvironmentValues {
    /// The conversation a ``MessageListView`` shows, for the context of its custom content renderers.
    var flareMessageConversationId: String? {
        get { self[MessageConversationIdKey.self] }
        set { self[MessageConversationIdKey.self] = newValue }
    }
}
public extension View {
    /// Renderer lifetime is scoped to this view tree, so two sessions never
    /// overwrite one another's callbacks in a process-global registry. A key is a content type, or
    /// `type:subtype` for one custom body type (``FlareGenericContent/subtype``), which wins over its type.
    func flareContentRenderers(_ builders: [String: FlareContentBuilder]) -> some View {
        environment(\.flareContentRenderers, builders)
    }

    /// The same, registering the surface of content keys the kit does not know (`spec/message-surface-vectors.json`
    /// rules.registration): `.card` draws the renderer's own shell with nothing around it, `.bareMedia` draws it as
    /// the row draws a picture. Either way the row keeps the avatar, the sender's name, the time, multi-select and the
    /// long-press menu. Custom bodies are cards already; register only a new kind of content.
    func flareContentRenderers(_ builders: [String: FlareContentBuilder],
                               surfaces: [String: FlareMessageRegisteredSurface]) -> some View {
        environment(\.flareContentRenderers, builders).environment(\.flareContentSurfaces, surfaces)
    }
}

/// Registry for product content types (`vote`, `task`…). Built-in types are
/// rendered directly by ``MessageContentView``; register a builder to add or
/// override a type.
public enum FlareContentRegistry {
    private static var builders: [String: FlareContentBuilder] = [:]
    public static func register(_ type: String, _ builder: @escaping FlareContentBuilder) {
        builders[type] = builder
    }
    public static func unregister(_ type: String) { builders.removeValue(forKey: type) }
    public static func lookup(_ type: String) -> FlareContentBuilder? { builders[type] }
}

/// Content-type dispatcher — renders a message body by type. Spec:
/// Message/MessageContentView (`MessageContentView`).
///
/// Media without `onMediaAction` is still consumable: an image opens the kit ``ImagePreviewView``
/// full screen (in a ``MessageListView`` as the conversation's gallery, `spec/image-gallery-vectors.json`), a
/// video opens the kit ``VideoPlayerView`` full screen and plays — each with a download key only when
/// `onMediaDownload` is given, which it calls with the image or the video — and a voice message plays inside
/// its body, one at a time in a ``MessageListView``. With `onMediaAction` every media tap goes to the host, as
/// before. Files always go to the host — a file tap goes to `onMediaAction`, else to `onOpenFile` (which leaves the
/// image, video and voice defaults on).
///
/// A location tap goes to `onLocationOpen` with the location, else to `onMediaAction`; without either the card opens
/// Apple Maps at the point (``LocationMessageView``). A contact card's tap goes to `onCardOpen` with the person it
/// shares, else to `onMediaAction`; without either the card has no tap.
///
/// A file card carries its key at the trailing edge whenever `onMediaDownload` is given. The key, and the one in the
/// preview and the player, follow `mediaState`, the host's view of the media on this device: a download, the save's
/// progress, and once it is saved a folder that calls `onMediaReveal` — the host shows it where it was saved, or finds
/// it gone and passes `idle` again. A viewer that is open follows the state as it changes.
///
/// A picture — in the bubble, an album tile, the preview and the gallery — is drawn from its local copy when the
/// host resolved one through the SDK media cache (``FlareImageContent/localPath``,
/// ``flarePictureSource(_:preferThumbnail:)``). A file address in the message's own `url` is never drawn.
///
/// A poll's option and a task's checkbox are controls only with `onVote` (the option's index) and
/// `onTaskToggle` (the state the user asks for); without them the bodies are read-only.
///
/// Links (in a text body and on a link card) go to `onOpenLink`; without it the body opens a web
/// address with the platform opener after ``safeExternalURL(_:)``, and opens nothing for any other
/// scheme. A link card whose URL is not a web address has no tap at all.
///
/// `selectionMode` (the row is in multi-select) makes every control of the body inert — poll options, the task box,
/// card and location taps, plugin card keys and menus, links, media — so the row's tap toggles its selection.
///
/// On a ``FlareMessageSurface/card`` surface the kit's own card bodies (location, contact card, link card, poll,
/// task, schedule, announcement, mini program, an unrendered custom body) draw in the kit card shell — the
/// surface itself, radius lg on the primary background with a hairline — and in the neutral palette whoever sent
/// them; a quoting card's quote sits inside that shell at its top.
public struct MessageContentView: View {
    @Environment(\.flareContentRenderers) private var renderers
    private let content: FlareMessageContent
    private var ctx: FlareContentContext
    private let onMediaDownload: ((FlareMessageContent) -> Void)?
    private let onMediaReveal: ((FlareMessageContent) -> Void)?
    private let onOpenFile: ((FlareFileContent) -> Void)?
    private let onOpenLink: ((String) -> Void)?
    private let onVote: ((Int) -> Void)?
    private let onTaskToggle: ((Bool) -> Void)?
    private let onCardOpen: ((String) -> Void)?
    private let onLocationOpen: ((FlareLocationContent) -> Void)?
    private let selectionMode: Bool
    /// The surface the row draws this body on; nil outside a row (the body's own look).
    private var surface: FlareMessageSurface?
    /// The row is a failed outgoing message: its bubble is the failure surface, so the body takes its foreground.
    private var failed = false
    /// The list's media defaults; nil outside a list, where a media body owns its own.
    private var mediaSession: FlareMediaSession?
    /// The message this body belongs to: a voice message's playback identity, and where its pictures are in
    /// the timeline's gallery.
    private var messageId: String?
    /// The timeline's gallery; nil outside a list, where a picture opens alone.
    private var gallery: FlareImageGallerySource?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareCodeSelection) private var codeSelection
    @Environment(\.flareTimelineWidth) private var timelineWidth
    @Environment(\.flareCompactOverlays) private var compact
    @Environment(\.flareStrings) private var strings
    @ScaledMetric(relativeTo: .caption) private var captionSize = FlareSizes.fontSizeSm

    public init(
        content: FlareMessageContent,
        isSelf: Bool = false,
        previewMode: Bool = false,
        senderName: String? = nil,
        senderId: String? = nil,
        mediaState: FlareMediaDownloadState? = nil,
        onMediaAction: ((FlareMessageContent) -> Void)? = nil,
        onMediaDownload: ((FlareMessageContent) -> Void)? = nil,
        onMediaReveal: ((FlareMessageContent) -> Void)? = nil,
        onOpenFile: ((FlareFileContent) -> Void)? = nil,
        onOpenLink: ((String) -> Void)? = nil,
        onVote: ((Int) -> Void)? = nil,
        onTaskToggle: ((Bool) -> Void)? = nil,
        onCardOpen: ((String) -> Void)? = nil,
        onLocationOpen: ((FlareLocationContent) -> Void)? = nil,
        messageId: String? = nil,
        conversationId: String? = nil,
        selectionMode: Bool = false
    ) {
        self.content = content
        // In multi-select nothing in the body acts: the row's tap selects it.
        self.ctx = FlareContentContext(
            isSelf: isSelf, previewMode: previewMode, senderName: senderName, senderId: senderId,
            mediaState: mediaState, onMediaAction: selectionMode ? nil : onMediaAction,
            messageId: messageId, conversationId: conversationId, selectionMode: selectionMode)
        self.selectionMode = selectionMode
        self.onMediaDownload = selectionMode ? nil : onMediaDownload
        self.onMediaReveal = selectionMode ? nil : onMediaReveal
        self.onOpenFile = selectionMode ? nil : onOpenFile
        self.onOpenLink = selectionMode ? nil : onOpenLink
        self.onVote = selectionMode ? nil : onVote
        self.onTaskToggle = selectionMode ? nil : onTaskToggle
        self.onCardOpen = selectionMode ? nil : onCardOpen
        self.onLocationOpen = selectionMode ? nil : onLocationOpen
    }

    /// The message this body draws, for a custom renderer's context: the core's id and the conversation.
    func messageIdentity(messageId: String?, conversationId: String?) -> MessageContentView {
        var copy = self
        copy.ctx = ctx.with(messageId: .some(messageId), conversationId: .some(conversationId))
        return copy
    }

    /// This body on `surface`, as the row draws it; `failed` is a failed outgoing bubble (the failure surface).
    func onSurface(_ surface: FlareMessageSurface?, failed: Bool = false) -> MessageContentView {
        var copy = self
        copy.surface = surface
        copy.failed = failed
        copy.ctx = ctx.with(surface: .some(surface))
        return copy
    }

    /// The renderer the host registered for `content`, most specific key first (`type:subtype`, then `type`).
    static func renderer(for content: FlareMessageContent,
                         in renderers: [String: FlareContentBuilder]) -> FlareContentBuilder? {
        for key in content.rendererKeys {
            if let builder = renderers[key] ?? FlareContentRegistry.lookup(key) { return builder }
        }
        return nil
    }

    /// Whether the kit draws this body in its card shell: one of its own card bodies on a card surface.
    /// A forward record draws its own shell everywhere (``FlareForwardMessageView``).
    static func drawsCardShell(_ content: FlareMessageContent, surface: FlareMessageSurface?, custom: Bool) -> Bool {
        surface == .card && !custom && !(content is FlareForwardContent)
    }

    /// The kit card bodies that have no inner padding of their own.
    static func cardShellPadded(_ content: FlareMessageContent) -> Bool {
        content is FlareCardContent || content is FlareTaskContent || content is FlareGenericContent
    }

    /// This body inside a timeline: `session` is the list's media defaults, `messageId` the message, `gallery` the
    /// timeline's pictures.
    func mediaDefaults(_ session: FlareMediaSession?, messageId: String?,
                       gallery: FlareImageGallerySource? = nil) -> MessageContentView {
        var copy = self
        copy.mediaSession = session
        copy.messageId = messageId
        copy.gallery = gallery
        return copy
    }

    /// Whether a tap on `content` uses the kit default: an image, album, video or voice message whose host
    /// passed no media handler.
    static func usesMediaDefaults(_ content: FlareMessageContent, hostHandles: Bool) -> Bool {
        !hostHandles && (content is FlareImageContent || content is FlareImageGroupContent || content is FlareVideoContent
            || content is FlareAudioContent)
    }

    public var body: some View {
        dispatched
            // Multi-select: the body takes no taps, so the row's own tap selects it.
            .allowsHitTesting(!selectionMode)
    }

    @ViewBuilder private var dispatched: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        // Only a bubble is coloured by its side; a card or a bare picture sits on the canvas in the neutral palette.
        let onBubble = surface == nil || surface == .bubble
        let foreground: Color? = !onBubble ? nil
            : failed ? colors.messageFailedForeground
            : ctx.isSelf ? colors.messageOutgoingForeground : colors.messageIncomingForeground
        if let custom = Self.renderer(for: content, in: renderers) {
            custom(content, ctx)
        } else if mediaSession == nil, Self.usesMediaDefaults(content, hostHandles: ctx.onMediaAction != nil),
                  !selectionMode {
            // Outside a list the body owns its viewer, which follows this body's state.
            FlareOwnedMediaSession(downloads: ctx.mediaState.map { [downloadId: $0] } ?? [:]) { session in
                shelled(framedBody(session, foreground: foreground))
            }
        } else {
            shelled(framedBody(selectionMode ? nil : mediaSession, foreground: foreground))
        }
    }

    /// The kit's own card bodies on a card surface draw in the kit card shell.
    @ViewBuilder private func shelled<Body: View>(_ body: Body) -> some View {
        if Self.drawsCardShell(content, surface: surface, custom: false) {
            let width = (content as? FlareCardContent)?.kind.cardWidth ?? FlareSizes.componentRichCardWidth
            FlareMessageCardShell(padded: Self.cardShellPadded(content), maxWidth: width) { body }
        } else {
            body
        }
    }

    @ViewBuilder private func framedBody(_ session: FlareMediaSession?, foreground: Color?) -> some View {
        if let foreground {
            measuredBody(session).environment(\.flareMessageBodyForeground, foreground).foregroundStyle(foreground)
        } else {
            measuredBody(session)
        }
    }

    @ViewBuilder private func measuredBody(_ session: FlareMediaSession?) -> some View {
        let body = canonicalBody(session)
            .modifier(MessageMediaIssues(state: ctx.mediaState, messageId: messageId,
                                         gallery: content is FlareImageGroupContent ? gallery : nil,
                                         retry: download))
            // A picture or a video being saved shows it along its bottom edge, inside the media, so the bubble keeps
            // the media's width; a file card shows it in its own key.
            .overlay(alignment: .bottom) {
                if let media = ctx.mediaState, media.isDownloading, !(content is FlareFileContent) {
                    ProgressView(value: Double(min(max(media.progressPct, 0), 100)), total: 100)
                        .tint(.white)
                        .padding(FlareSizes.spacingSm)
                }
            }
        if let caption = content.mediaCaption {
            // Keep the caption clear of the thumbnail's tap target and download progress.
            let width = (content as? FlareImageContent).map { imageFrameSpec($0).width } ?? VideoMessageView.defaultWidth
            VStack(alignment: .leading, spacing: FlareSizes.spacing2xs) {
                body
                Text(caption)
                    .font(.system(size: captionSize))
                    .lineSpacing(captionSize * (1.45 - FlareSizes.lineHeightTight))
                    .frame(minHeight: captionSize * 1.45)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true) // The thumbnail already reads its caption.
            }
            .frame(width: width, alignment: .leading)
        } else {
            body
        }
    }

    private var action: (() -> Void)? {
        guard let handler = ctx.onMediaAction else { return nil }
        return { handler(content) }
    }

    /// The host's download handler for this body, as the download key of the image preview or the video player.
    private var download: (() -> Void)? {
        guard let onMediaDownload else { return nil }
        return { onMediaDownload(content) }
    }

    /// The host's reveal handler for this body: the folder key of the file card, the preview and the player.
    private var reveal: (() -> Void)? {
        guard let onMediaReveal else { return nil }
        return { onMediaReveal(content) }
    }

    /// Where the viewer finds this body's state: the message in a list; outside one, the body's own session holds
    /// only this body's.
    private var downloadId: String { messageId ?? "" }

    /// Opening an album tile: the host's media handler takes the whole album; without one the kit previews the
    /// tile's image — in a timeline, the conversation's gallery from it — which the host's download handler can save.
    private func albumOpener(_ album: FlareImageGroupContent, session: FlareMediaSession?) -> ((Int) -> Void)? {
        if let handler = ctx.onMediaAction { return { _ in handler(album) } }
        guard let session else { return nil }
        return { index in
            let image = album.images[index]
            session.open(image, messageId: messageId, index: index, gallery: gallery,
                         onDownload: onMediaDownload.map { download in { download(image) } })
        }
    }

    @ViewBuilder private func canonicalBody(_ session: FlareMediaSession?) -> some View {
        switch content {
        case let c as FlareForwardContent:
            FlareForwardMessageView(content: c, isSelf: ctx.isSelf, selectionMode: selectionMode)
        case let c as FlareTextContent:
            if surface == .bareMedia, c.mentions.isEmpty, flareLoneEmojiPackKey(c.text) == nil,
               let emoji = flareSingleEmoji(c.text) {
                // One emoji on its own is drawn large, as an emoji message is.
                EmojiMessageView(emoji: emoji)
            } else {
                TextMessageView(text: c.text, isSelf: ctx.isSelf, mentions: c.mentions, onLinkTap: onOpenLink)
            }
        case let c as FlareRichTextContent:
            RichTextMessageView(docJson: c.docJson, plainText: c.plainText, title: c.title, isSelf: ctx.isSelf,
                                onLinkTap: onOpenLink)
                .id(ctx.messageId)
                .environment(\.flareCodeSelection, codeSelection && !ctx.previewMode && !ctx.selectionMode)
        case let c as FlareEmojiContent:
            EmojiMessageView(emoji: c.emoji, onTap: action)
        case let c as FlareStickerContent:
            FlareStickerPackMessage(stickerId: c.stickerId ?? "", packageId: c.packageId,
                                    url: c.url, width: c.width, height: c.height)
                .flareMessageTap(action)
        case let c as FlareImageContent:
            let picture = flarePictureSource(c)
            let frame = imageFrameSpec(c)
            ImageMessageView(src: picture.src, width: frame.width, height: frame.height, alt: c.mediaCaption,
                             onTap: action ?? session.map { session in
                                 { session.open(c, messageId: messageId, index: 0, gallery: gallery, onDownload: download,
                                                onReveal: reveal, downloadId: downloadId) }
                             },
                             allowLocalFile: picture.local, animated: c.animated, placeholderDataUrl: c.placeholderDataUrl,
                             cropTop: frame.tallCropped)
        case let c as FlareImageGroupContent:
            ImageGroupMessageView(images: c.images, description: c.description, isSelf: ctx.isSelf,
                                  onOpen: albumOpener(c, session: session))
        case let c as FlareVideoContent:
            VideoMessageView(poster: c.poster, duration: c.durationSec > 0 ? Self.duration(c.durationSec) : "",
                             alt: c.mediaCaption, localVideoPath: c.localPath,
                             onPlay: action ?? session.map { session in
                                 { session.present(c, onDownload: download, onReveal: reveal, downloadId: downloadId) }
                             })
        case let c as FlareAudioContent:
            let outbound = ctx.isSelf && !failed
            if let action {
                VoiceMessageView(seconds: c.durationSec, outbound: outbound, onPlay: action)
            } else if let session {
                FlareVoiceMessageBody(content: c, id: messageId ?? c.url, playback: session.voice, outbound: outbound)
            } else {
                VoiceMessageView(seconds: c.durationSec, outbound: outbound)
            }
        case let c as FlareFileContent:
            FileMessageView(name: c.name, size: Self.bytes(c.sizeBytes), ext: Self.fileExtension(c.name),
                            onOpen: action ?? onOpenFile.map { open in { open(c) } },
                            onDownload: ctx.mediaState?.hasIssue == true ? nil : download,
                            downloadState: ctx.mediaState, onReveal: reveal)
        case let c as FlareLocationContent:
            LocationMessageView(title: c.name, address: c.address, latitude: c.latitude, longitude: c.longitude,
                                snapshotUrl: c.snapshotUrl, provider: c.provider,
                                onOpen: onLocationOpen.map { open in { open(c) } } ?? action)
        case let c as FlareCardContent:
            ContactMessageView(card: c, onOpen: Self.cardOpener(c, onCardOpen: onCardOpen, onMediaAction: ctx.onMediaAction))
        case let c as FlareLinkCardContent:
            CheckedLinkCardView(card: c, mediaAction: action, onOpenLink: onOpenLink)
        case let c as FlarePollContent:
            VoteMessageView(title: c.title, options: c.options.map { FlareVoteOption($0) },
                            onSelect: onVote.map { vote in { _, index in vote(index) } })
        case let c as FlareTaskContent:
            TaskMessageView(title: c.title, meta: c.detail, done: c.done,
                            onToggle: onTaskToggle.map { toggle in { toggle(!c.done) } })
        case let c as FlareCalendarContent:
            LinkCardMessageView(title: c.title, description: c.timeRange, onOpen: action,
                icon: AnyView(Image(systemName: "calendar")))
        case let c as FlareMiniAppContent:
            LinkCardMessageView(title: c.title, domain: c.appId, thumb: c.thumbnailUrl,
                description: c.description, onOpen: action)
        case let c as FlareAnnouncementContent:
            LinkCardMessageView(title: c.title, description: c.body, onOpen: action,
                icon: AnyView(Image(systemName: "megaphone")), descriptionMaxLines: nil)
        case let c as FlareNotificationContent:
            SystemMessageView(text: c.text)
        case let c as FlarePlaceholderContent:
            SystemMessageView(text: c.label)
        case let c as FlareGenericContent:
            // A picture, a video or a voice message whose address is missing is still that kind of message: it says
            // it cannot be loaded right now, never "unsupported" (the same in all four kits).
            if let unavailable = MediaUnavailableView.line(c.contentType, strings: strings) {
                MediaUnavailableView(icon: unavailable.icon, text: unavailable.text)
            } else {
                // The kit's own one-line summary: the body's label when it has one, else the word for
                // its wire type. Wrapping the label in brackets drew a literal "[]" for a body without one.
                UnknownMessageView(contentType: c.type, summary: flareMessagePreviewText(c, strings: strings), isSelf: ctx.isSelf)
            }
        default:
            UnknownMessageView(contentType: content.type, isSelf: ctx.isSelf)
        }
    }

    /// Only a named person or a generic fallback can dispatch a tap. Group and unknown cards stay read-only.
    static func cardOpener(_ card: FlareCardContent, onCardOpen: ((String) -> Void)?,
                           onMediaAction: ((FlareMessageContent) -> Void)?) -> (() -> Void)? {
        if let onCardOpen, let userId = card.userId { return { onCardOpen(userId) } }
        guard card.kind == .generic || card.userId != nil, let onMediaAction else { return nil }
        return { onMediaAction(card) }
    }

    struct ImageFrameSpec: Equatable {
        let width: CGFloat
        let height: CGFloat
        let tallCropped: Bool
    }

    private func imageFrameSpec(_ image: FlareImageContent) -> ImageFrameSpec {
        let inset: CGFloat = compact ? 11 : FlareSizes.componentMessageGutterInline
        return Self.imageFrameSize(image, columnWidth: max(0, timelineWidth - inset * 2))
    }

    /// The timeline's proportional picture frame (`spec/image-frame-vectors.json`):
    /// maxWidth = min(290, columnWidth * 0.75), maxHeight = 340, minWidth = 96, minHeight = 48.
    /// Portrait screenshots scale proportionally up to 340 without cropping; only ultra-tall stitched images
    /// narrower than minWidth clamp to minWidth × maxHeight with `tallCropped = true` (top-aligned).
    static func imageFrameSize(_ image: FlareImageContent, columnWidth: CGFloat = FlareSizes.messageTimelineContentMaxWidth) -> ImageFrameSpec {
        let maxWidth = min(290, columnWidth * 0.75)
        let maxHeight: CGFloat = 340
        let minWidth: CGFloat = 96
        let minHeight = FlareSizes.touchTarget
        guard maxWidth > 0 else { return ImageFrameSpec(width: 0, height: 0, tallCropped: false) }
        if maxWidth < minHeight {
            return ImageFrameSpec(width: maxWidth, height: maxWidth, tallCropped: false)
        }
        guard let w = image.width, let h = image.height, w > 0, h > 0 else {
            return ImageFrameSpec(width: maxWidth, height: min(maxHeight, maxWidth * 0.75), tallCropped: false)
        }
        let idealHeight = maxWidth * CGFloat(h / w)
        if idealHeight <= maxHeight {
            return ImageFrameSpec(width: maxWidth, height: max(minHeight, idealHeight), tallCropped: false)
        }
        let floorWidth = min(minWidth, maxWidth)
        let scaledWidth = maxHeight * CGFloat(w / h)
        if scaledWidth >= floorWidth {
            return ImageFrameSpec(width: scaledWidth, height: maxHeight, tallCropped: false)
        }
        return ImageFrameSpec(width: floorWidth, height: maxHeight, tallCropped: true)
    }

    /// The timeline's picture frame size (`spec/image-frame-vectors.json`).
    static func imageSize(_ image: FlareImageContent, columnWidth: CGFloat = FlareSizes.messageTimelineContentMaxWidth) -> CGSize {
        let spec = imageFrameSize(image, columnWidth: columnWidth)
        return CGSize(width: spec.width, height: spec.height)
    }

    /// A file's type as its card names it: the name's extension, upper-cased; nil without one.
    static func fileExtension(_ name: String) -> String? {
        let ext = (name as NSString).pathExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        return ext.isEmpty || ext.count > 8 ? nil : ext.uppercased()
    }

    static func duration(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    static func bytes(_ b: Int) -> String {
        if b < 1024 { return "\(b) B" }
        if b < 1024 * 1024 { return String(format: "%.1f KB", Double(b) / 1024) }
        if b < 1024 * 1024 * 1024 { return String(format: "%.1f MB", Double(b) / 1024 / 1024) }
        return String(format: "%.1f GB", Double(b) / 1024 / 1024 / 1024)
    }
}

/// One timeline owns playback. Each player reflects only its own position and the shared speed.
struct FlareVoiceMessageBody: View {
    let content: FlareAudioContent
    let id: String
    @ObservedObject var playback: FlareVoicePlayback
    var outbound = false

    var body: some View {
        let active = playback.activeId == id
        let duration = (active ? playback.duration : nil) ?? TimeInterval(max(0, content.durationSec))
        let elapsed = active ? playback.elapsed : 0
        let shown = duration > 0 ? max(0, duration - elapsed).rounded(.up) : elapsed.rounded(.down)
        let seconds = Int(exactly: shown) ?? 0
        if active && playback.phase == .failed {
            VoiceMessageView(seconds: content.durationSec, failed: true, outbound: outbound, onPlay: toggle)
        } else {
            VoicePlayerView(durationLabel: flareVoiceDuration(seconds), progress: duration > 0 ? elapsed / duration : 0,
                            playing: active && playback.phase == .playing, speed: playback.speed, outbound: outbound,
                            onToggle: toggle, onSeek: seek(duration: duration), onCycleSpeed: playback.cycleSpeed)
                .inMessage(seconds: seconds)
        }
    }

    private func toggle() { playback.toggle(id: id, url: content.url) }

    private func seek(duration: TimeInterval) -> ((Double) -> Void)? {
        guard duration > 0, !content.url.isEmpty else { return nil }
        return { playback.seek(id: id, url: content.url, fraction: $0, duration: duration) }
    }
}

/// The kit card shell: the card surface of the kit's own card bodies (`spec/message-surface-vectors.json`
/// rules.cardShell) — card radius, the primary background and a hairline, at most ``FlareSizes/componentRichCardWidth``
/// wide — with the quote slot inside it at its top. `padded` gives a body without inner padding the shell's md.
public struct FlareMessageCardShell<Content: View>: View {
    let padded: Bool
    var fillWidth = true
    var maxWidth = FlareSizes.componentRichCardWidth
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageCardQuote) private var quote

    public init(padded: Bool, fillWidth: Bool = true, maxWidth: CGFloat = FlareSizes.componentRichCardWidth,
                @ViewBuilder content: () -> Content) {
        self.padded = padded
        self.fillWidth = fillWidth
        self.maxWidth = maxWidth
        self.content = content()
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous)
        FlareMessageCardLayout(fillWidth: fillWidth, maxWidth: maxWidth) {
            VStack(alignment: .leading, spacing: 0) {
                if quote != nil {
                    FlareMessageCardQuoteSlot()
                        .padding(.horizontal, FlareSizes.spacingMd)
                        .padding(.top, FlareSizes.spacingMd)
                        .padding(.bottom, padded ? 0 : FlareSizes.spacingSm)
                }
                content
                    .environment(\.flareInMessageCardShell, true)
                    .padding(padded ? FlareSizes.spacingMd : 0)
                    .frame(maxWidth: fillWidth ? .infinity : nil, alignment: .leading)
            }
        }
        .background(shape.fill(colors.bgPrimary))
        .clipShape(shape)
        // Decoration only: a stroke over the body must not take the taps meant for its controls.
        .overlay(shape.strokeBorder(colors.borderPrimary, lineWidth: 1).allowsHitTesting(false))
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Bounds a card without making a content-sized card occupy the entire width proposal.
/// A maxWidth frame alone expands even when the content does not request that space.
private struct FlareMessageCardLayout: Layout {
    let fillWidth: Bool
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let cap = min(proposal.width ?? maxWidth, maxWidth)
        let width = fillWidth ? cap : min(content.sizeThatFits(.unspecified).width, cap)
        let size = content.sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}
