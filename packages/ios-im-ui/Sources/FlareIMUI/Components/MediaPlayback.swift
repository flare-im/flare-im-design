import AVFoundation
import SwiftUI

// The kit's default media behaviour for a timeline whose host passes no media handler: an image opens
// the kit preview full screen, a video opens the kit player full screen and plays, and a voice message
// plays inside its bubble, one at a time. Leaving the app (files, links, locations) stays with the host.

/// What the kit viewer shows full screen.
struct FlareMediaPresentation: Identifiable, Equatable {
    enum Kind: Equatable {
        /// The full-size image (else the thumbnail) and its description; `local` when `url` is the picture's local
        /// copy (``flarePictureSource(_:preferThumbnail:)``).
        case image(url: String, alt: String?, local: Bool = false)
        /// A gallery of images (address and description each), starting at `index`.
        case gallery(images: [FlareGalleryImage], index: Int)
        /// The video and its poster.
        case video(url: String, poster: String?)
    }

    let id = UUID()
    let kind: Kind
    /// The host's download handler for this media; the viewer offers a download control only with one.
    let onDownload: (() -> Void)?
    /// The host's reveal handler for this media: the viewer's key once the media is saved.
    let onReveal: (() -> Void)?
    /// Where the viewer reads this media's state on the session's download board.
    let downloadId: String?

    init(_ kind: Kind, onDownload: (() -> Void)? = nil, onReveal: (() -> Void)? = nil, downloadId: String? = nil) {
        self.kind = kind; self.onDownload = onDownload; self.onReveal = onReveal; self.downloadId = downloadId
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id && lhs.kind == rhs.kind }
}

/// One image of a presented gallery.
struct FlareGalleryImage: Equatable {
    let url: String
    let alt: String?
    let animated: Bool
    let thumbnailOnly: Bool
    /// Drawn while the full size loads and if it fails. The strip draws it too, except a remote thumbnail of a
    /// picture whose full size is a local copy.
    let previewThumbnail: FlarePictureSource?
    var thumbnail: FlarePictureSource {
        if let previewThumbnail, previewThumbnail.local || !local { return previewThumbnail }
        return FlarePictureSource(src: url, local: local)
    }
    /// Drawn while nothing has loaded, at the picture's aspect when it is known (width / height).
    let blurhash: String?
    let aspect: CGFloat?
    let author: String
    let timeLabel: String
    let sentAt: Date?
    /// `url` is the picture's local copy (``flarePictureSource(_:preferThumbnail:)``).
    let local: Bool
    /// The host's download handler for this image; the viewer offers a download control only with one.
    let onDownload: (() -> Void)?
    /// The message and, for albums, the original picture index inside that message.
    let downloadId: String?
    /// The host's reveal handler for this image, once it is saved.
    let onReveal: (() -> Void)?

    let retry: (@MainActor () async -> FlareImageContent?)?

    init(url: String, alt: String?, local: Bool = false, onDownload: (() -> Void)?, downloadId: String? = nil,
         onReveal: (() -> Void)? = nil, thumbnail: FlarePictureSource? = nil,
         thumbnailOnly: Bool = false, animated: Bool = false, author: String = "", timeLabel: String = "", sentAt: Date? = nil,
         retry: (@MainActor () async -> FlareImageContent?)? = nil, blurhash: String? = nil, aspect: CGFloat? = nil) {
        self.animated = animated
        self.blurhash = blurhash; self.aspect = aspect
        self.retry = retry
        self.url = url; self.alt = alt; self.local = local; self.onDownload = onDownload
        self.downloadId = downloadId; self.onReveal = onReveal
        self.thumbnailOnly = thumbnailOnly
        self.previewThumbnail = thumbnail
        self.author = author; self.timeLabel = timeLabel; self.sentAt = sentAt
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.url == rhs.url && lhs.alt == rhs.alt && lhs.local == rhs.local && lhs.downloadId == rhs.downloadId
            && lhs.previewThumbnail == rhs.previewThumbnail && lhs.thumbnailOnly == rhs.thumbnailOnly
            && lhs.animated == rhs.animated && lhs.blurhash == rhs.blurhash && lhs.aspect == rhs.aspect
            && lhs.author == rhs.author && lhs.timeLabel == rhs.timeLabel && lhs.sentAt == rhs.sentAt
    }
}

/// The host's media download states (``FlareMediaDownloadState``) by message id, as the list last received them. The
/// full-screen viewer is presented over the list and reads its key from here, so a download started in the viewer
/// shows its progress and then the folder without the viewer being closed.
@MainActor
final class FlareMediaDownloadBoard: ObservableObject {
    @Published private(set) var states: [String: FlareMediaDownloadState] = [:]

    /// Takes the host's states; publishes only a change.
    func update(_ next: [String: FlareMediaDownloadState]) {
        if next != states { states = next }
    }
}

/// The media the kit viewer presents, if any.
@MainActor
final class FlareMediaViewerState: ObservableObject {
    @Published var presentation: FlareMediaPresentation?
}

/// Video playback for the kit player: loads and plays the URL, and reports a load failure so the player
/// shows a failed state with retry instead of a blank screen.
@MainActor
final class FlareVideoPlayback: ObservableObject {
    enum Phase: Equatable { case idle, loading, ready, failed }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var timeline = FlareVideoTimeline()
    private(set) lazy var player = AVPlayer()
    private var playbackStatus: NSKeyValueObservation?
    private var timeObserver: Any?
    private var url: URL?
    private var status: NSKeyValueObservation?
    private var observers: [NSObjectProtocol] = []
    /// Bumped by every load, so a late callback for an earlier item does nothing.
    private var generation = 0

    /// Loads `raw` and starts playing; an unplayable URL fails at once.
    func load(_ raw: String) {
        url = nil
        guard let url = FlareVoicePlayback.playableURL(raw) else {
            fail()
            return
        }
        self.url = url
        start(url)
    }

    /// Loads the last URL again after a failure.
    func retry() {
        guard let url else { return fail() }
        start(url)
    }

    /// Stops playing and releases the item; the player calls it when it closes.
    func stop() {
        release(to: .idle)
    }

    /// Shows the failed state: the item could not load or play.
    func fail() {
        release(to: .failed)
    }

    private func release(to next: Phase) {
        let active = phase == .loading || phase == .ready
        detach()
        phase = next
        if active { FlareMediaAudioSession.deactivate() }
    }

    func toggle() {
        guard phase == .ready else { return }
        switch timeline.action {
        case .pause:
            player.pause()
            timeline.playing = false
        case .play, .replay:
            if timeline.ended {
                timeline.ended = false
                player.seek(to: .zero)
            }
            player.play()
            timeline.playing = true
        }
    }

    func seek(_ fraction: Double) {
        guard phase == .ready, let seconds = timeline.seek(fraction) else { return }
        if timeline.ended { player.pause() }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: CMTimeScale(NSEC_PER_SEC)))
    }

    private func updateProgress() {
        guard let item = player.currentItem else { return }
        let elapsed = player.currentTime()
        let buffered = item.loadedTimeRanges.map(\.timeRangeValue)
            .first(where: { $0.containsTime(elapsed) })?.end.seconds
        timeline.update(position: elapsed.seconds, duration: item.duration.seconds, bufferedUntil: buffered ?? .zero)
    }

    private func start(_ url: URL) {
        detach()
        let item = AVPlayerItem(url: url)
        let current = generation
        status = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let value = item.status
            Task { @MainActor in if self?.generation == current { self?.statusChanged(value) } }
        }
        playbackStatus = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in
                guard let self, self.generation == current else { return }
                self.timeline.playing = self.player.timeControlStatus != .paused
            }
        }
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 1),
                                                       queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.generation == current else { return }
                self.updateProgress()
            }
        }
        observers = [
            NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.generation == current else { return }
                    self.timeline.ended = true
                    self.timeline.playing = false
                    self.updateProgress()
                }
            },
            NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                Task { @MainActor in if self?.generation == current { self?.fail() } }
            },
        ]
        phase = .loading
        FlareMediaAudioSession.activate()
        player.replaceCurrentItem(with: item)
        player.play()
    }

    private func statusChanged(_ value: AVPlayerItem.Status) {
        switch value {
        case .readyToPlay where phase == .loading:
            updateProgress()
            phase = .ready
        case .failed: fail()
        default: break
        }
    }

    private func detach() {
        generation += 1
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        status = nil
        playbackStatus = nil
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        timeline = FlareVideoTimeline()
        if phase != .idle || url != nil {
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
    }
}

/// The media defaults of one timeline: the viewer's presentation and the voice playback. A list owns
/// one; a message body outside a list owns its own.
@MainActor
final class FlareMediaSession: ObservableObject {
    let viewer: FlareMediaViewerState
    let voice: FlareVoicePlayback
    /// The host's download states, which the viewer follows while it is open.
    let downloads: FlareMediaDownloadBoard

    init(voice: FlareVoicePlayback? = nil) {
        viewer = FlareMediaViewerState()
        self.voice = voice ?? FlareVoicePlayback()
        downloads = FlareMediaDownloadBoard()
    }

    /// Opens the kit preview on the image: its local copy, else its full-size URL, else the thumbnail. Its key follows
    /// the state of `downloadId`.
    func present(_ image: FlareImageContent, onDownload: (() -> Void)?, onReveal: (() -> Void)? = nil,
                 downloadId: String? = nil) {
        let picture = flarePictureSource(image, preferThumbnail: false)
        viewer.presentation = FlareMediaPresentation(.image(url: picture.src, alt: image.alt, local: picture.local),
                                                     onDownload: onDownload, onReveal: onReveal, downloadId: downloadId)
    }

    /// Opens the picture at `index` of message `messageId`: inside a timeline (`gallery`) as the conversation's gallery
    /// starting at that picture, each picture downloadable with the timeline's handler; else — or when the picture is
    /// not in the gallery — `image` alone, downloadable with `onDownload`, its key following `downloadId`.
    func open(_ image: FlareImageContent, messageId: String?, index: Int, gallery: FlareImageGallerySource?,
              onDownload: (() -> Void)?, onReveal: (() -> Void)? = nil, downloadId: String? = nil) {
        guard let gallery, let messageId else {
            present(image, onDownload: onDownload, onReveal: onReveal, downloadId: downloadId)
            return
        }
        var owners: [String: FlareMessageData] = [:]
        for message in gallery.messages where owners[message.id] == nil { owners[message.id] = message }
        let items = flareImageGalleryItems(gallery.messages)
        let start = flareImageGalleryStart(items, messageId: messageId, index: index)
        // A tapped placeholder has no gallery position. Show it alone, retaining the original
        // owner and index for saving, without adding a blank page to anyone else's gallery.
        if start == nil, owners[messageId].flatMap({ flareMediaDownloadStateKey($0, imageIndex: index) }) == nil {
            present(image, onDownload: onDownload, onReveal: onReveal, downloadId: downloadId)
            return
        }
        let visible = start == nil ? [FlareImageGalleryItem(messageId: messageId, index: index, image: image)] : items
        let images = visible.map { item in
            let picture = flarePictureSource(item.image, preferThumbnail: false)
            let owner = owners[item.messageId]
            let thumbLocal = item.image.thumbnailLocalPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let thumbnail = thumbLocal.isEmpty
                ? item.image.thumbnailURL.map { FlarePictureSource(src: $0.trimmingCharacters(in: .whitespacesAndNewlines), local: false) }
                : FlarePictureSource(src: thumbLocal, local: true)
            return FlareGalleryImage(
                url: picture.src, alt: item.image.alt, local: picture.local,
                onDownload: owner.flatMap { gallery.downloadAction($0, index: item.index) },
                downloadId: owner.flatMap { flareMediaDownloadStateKey($0, imageIndex: item.index) },
                onReveal: owner.flatMap { gallery.revealAction($0, index: item.index) },
                thumbnail: thumbnail,
                thumbnailOnly: !picture.local && item.image.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                animated: item.image.animated, author: owner?.senderName ?? "", timeLabel: owner?.timeLabel ?? "",
                sentAt: owner.flatMap { $0.sentAtMs > 0 ? Date(timeIntervalSince1970: TimeInterval($0.sentAtMs) / 1000) : nil },
                retry: gallery.retry.map { renew in { await renew(item) } },
                blurhash: item.image.blurhash,
                aspect: item.image.width.flatMap { w in item.image.height.flatMap { h in w > 0 && h > 0 ? CGFloat(w / h) : nil } })
        }
        viewer.presentation = FlareMediaPresentation(.gallery(images: images, index: start ?? 0))
    }

    /// Opens the kit player on the video, with a download key only with `onDownload`, following the state of
    /// `downloadId`; a voice message playing stops first.
    func present(_ video: FlareVideoContent, onDownload: (() -> Void)? = nil, onReveal: (() -> Void)? = nil,
                 downloadId: String? = nil) {
        voice.stop()
        let url = flareLocalVideoURL(video.localPath)?.absoluteString ?? video.url
        viewer.presentation = FlareMediaPresentation(.video(url: url, poster: video.poster), onDownload: onDownload,
                                                     onReveal: onReveal, downloadId: downloadId)
    }

    func dismiss() {
        viewer.presentation = nil
    }
}

/// The kit viewer for one presentation: ``ImagePreviewView`` or ``VideoPlayerView`` with the kit's
/// AVKit player. Its key follows `downloads` — the list's states, as they change — for the presented media.
struct FlareMediaViewer: View {
    let presentation: FlareMediaPresentation
    let onClose: () -> Void
    var downloads: FlareMediaDownloadBoard? = nil
    @StateObject private var video = FlareVideoPlayback()

    var body: some View {
        FlareFollowingDownloads(board: downloads) { states in
            let state = presentation.downloadId.flatMap { states[$0] }
            switch presentation.kind {
            case let .image(url, alt, local):
                ImagePreviewView(show: true, imageSrc: url, alt: alt, onClose: onClose,
                                 onDownload: presentation.onDownload, onReveal: presentation.onReveal,
                                 allowLocalFile: local)
                    .mediaDownloadState(state)
            case let .gallery(images, index):
                FlareImageGalleryViewer(images: images, startIndex: index, onClose: onClose, states: states)
            case let .video(url, poster):
                FlareVideoViewer(url: url, poster: poster, playback: video, onClose: onClose,
                                 onDownload: presentation.onDownload, state: state, onReveal: presentation.onReveal)
            }
        }
    }
}

/// Hands `content` the board's states, and again whenever they change; no states without a board.
struct FlareFollowingDownloads<Content: View>: View {
    let board: FlareMediaDownloadBoard?
    @ViewBuilder let content: ([String: FlareMediaDownloadState]) -> Content

    var body: some View {
        if let board {
            Following(board: board, content: content)
        } else {
            content([:])
        }
    }

    private struct Following: View {
        @ObservedObject var board: FlareMediaDownloadBoard
        let content: ([String: FlareMediaDownloadState]) -> Content

        var body: some View { content(board.states) }
    }
}

/// A conversation's image gallery: ``ImagePreviewView`` of one image at a time, paging to its neighbours with the side
/// keys or a sideways swipe and saying where it is. Each image opens fresh at normal size. The key of an image message's
/// picture follows its message's state in `states`.
struct FlareImageGalleryViewer: View {
    let images: [FlareGalleryImage]
    let onClose: () -> Void
    let states: [String: FlareMediaDownloadState]
    @State private var index: Int
    @Environment(\.locale) private var locale

    private func timeLabel(_ image: FlareGalleryImage) -> String {
        image.sentAt.map { FlareTimeFormat.dateTime($0, locale: locale) } ?? image.timeLabel
    }

    private func select(_ target: Int) -> (() -> Void)? {
        guard images.indices.contains(target) else { return nil }
        return { index = target }
    }

    /// Starts loading the full size of the pictures beside `index` — one before, one after, nothing further — so
    /// paging shows them at once. A moving picture or one with only a thumbnail has no still full size to load.
    static func prefetch(_ images: [FlareGalleryImage], around index: Int, loader: FlarePictureLoader) {
        for target in [index - 1, index + 1] where images.indices.contains(target) {
            let image = images[target]
            guard !image.animated, !image.thumbnailOnly, let url = flarePictureURL(image.url, local: image.local) else { continue }
            loader.prefetch(url, .gallery)
        }
    }

    init(images: [FlareGalleryImage], startIndex: Int, onClose: @escaping () -> Void,
         states: [String: FlareMediaDownloadState] = [:]) {
        self.images = images
        self.onClose = onClose
        self.states = states
        _index = State(initialValue: min(max(startIndex, 0), max(images.count - 1, 0)))
    }

    var body: some View {
        if images.indices.contains(index) {
            let image = images[index]
            let state = image.downloadId.flatMap { states[$0] }
            ImagePreviewView(show: true, imageSrc: image.url, alt: image.alt,
                             onClose: onClose, onDownload: image.onDownload, onReveal: image.onReveal,
                             galleryIndex: index, galleryCount: images.count,
                             onPrevious: select(index - 1), onNext: select(index + 1),
                             allowLocalFile: image.local, author: image.author, timeLabel: timeLabel(image))
                .mediaDownloadState(state)
                .galleryThumbnails(images, selection: $index)
                .task(id: index) { Self.prefetch(images, around: index, loader: .shared) }
        }
    }
}

/// ``VideoPlayerView`` over the kit's player surface, with a download key only with the host's `onDownload` — its
/// progress while `state` is downloading, and the folder (`onReveal`) once it is saved; plays on appear and stops when
/// it goes away.
struct FlareVideoViewer: View {
    let url: String
    let poster: String?
    @ObservedObject var playback: FlareVideoPlayback
    let onClose: () -> Void
    var onDownload: (() -> Void)? = nil
    var state: FlareMediaDownloadState? = nil
    var onReveal: (() -> Void)? = nil

    var body: some View {
        VideoPlayerView(show: true, videoSrc: url, poster: poster,
                        player: AnyView(FlareVideoSurface(playback: playback, onClose: onClose, poster: poster)),
                        onClose: onClose, onDownload: state?.hasIssue == true ? nil : onDownload,
                        downloading: state?.isDownloading ?? false, progressPct: state?.progressPct ?? 0,
                        saved: state?.isSaved ?? false, onReveal: onReveal, onCancel: state?.onCancel)
            .safeAreaInset(edge: .top, spacing: .zero) {
                MediaDownloadIssueView(state: state, retry: onDownload)
                    .environment(\.colorScheme, .dark)
            }
            .onAppear { playback.load(url) }
            .onChange(of: url) { playback.load($0) }
            .onDisappear { playback.stop() }
    }
}

/// Only AVFoundation renders the frames. Controls, loading and error states are kit views.
struct FlareVideoSurface: View {
    @ObservedObject var playback: FlareVideoPlayback
    let onClose: () -> Void
    var poster: String? = nil
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareBrandTheme) private var brand
    private var colors: FlareColors { FlareColors.of(.dark, brand: brand) }

    var body: some View {
        if playback.phase == .failed {
            VStack(spacing: FlareSizes.spacingLg) {
                Image(systemName: flareIconSymbol("error"))
                    .font(.system(size: FlareSizes.iconSizeXl))
                    .foregroundColor(colors.mediaOnStage.opacity(FlareOpacity.muted))
                    .accessibilityHidden(true)
                Text(strings.videoLoadFailed)
                    .font(.system(size: FlareSizes.fontSizeLg))
                    .foregroundColor(colors.mediaOnStage)
                HStack(spacing: FlareSizes.spacingMd) {
                    failedAction(strings.retry) { playback.retry() }
                    failedAction(strings.close, onClose)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if playback.phase == .ready {
            FlareVideoControls(player: playback.player, timeline: playback.timeline,
                               toggle: playback.toggle, seek: playback.seek)
        } else {
            ZStack {
                if let poster, let url = FlareVoicePlayback.playableURL(poster), !url.isFileURL {
                    AsyncImage(url: url) { image in image.resizable().scaledToFit() }
                        placeholder: { Color.clear }
                        .accessibilityHidden(true)
                }
                FlareRefreshIndicator(refreshing: true, size: FlareSizes.iconSizeXl)
                    .environment(\.colorScheme, .dark)
                    .accessibilityLabel(strings.loading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func failedAction(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: FlareSizes.fontSizeLg, weight: .medium))
                .foregroundColor(colors.mediaOnStage)
                .padding(.horizontal, FlareSizes.spacingLg)
                .flareTouchTarget()
                .background(Capsule().fill(colors.mediaStageShade))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension View {
    /// Images and videos share the kit preview above the shell.
    /// Voice playback stops when this view goes away or the app enters the background.
    func flareMediaDefaults(_ session: FlareMediaSession) -> some View {
        modifier(FlareMediaDefaultsPresenter(session: session, viewer: session.viewer))
    }
}

private struct FlareMediaDefaultsPresenter: ViewModifier {
    let session: FlareMediaSession
    @ObservedObject var viewer: FlareMediaViewerState
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .modifier(ImagePreviewPresenter(session: session, viewer: viewer))
            .onDisappear { session.voice.stop() }
            .onChange(of: scenePhase) { phase in
                if phase == .background { session.voice.stop() }
            }
    }

}

/// A message body outside a list owns its media defaults, and hands its viewer the body's own download state.
struct FlareOwnedMediaSession<Content: View>: View {
    @StateObject private var session = FlareMediaSession()
    var downloads: [String: FlareMediaDownloadState] = [:]
    let content: (FlareMediaSession) -> Content

    var body: some View {
        content(session).flareMediaDefaults(session)
            .onAppear { session.downloads.update(downloads) }
            .onChange(of: downloads) { session.downloads.update($0) }
    }
}
