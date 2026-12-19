import AVFoundation
import SwiftUI

/// image — a rounded thumbnail named by its description (else 图片); emits `onTap`.
///
/// The picture is decoded at the size it is drawn (``FlarePictureLoader``). Until one has shown it draws
/// `placeholderDataUrl` stretched over the frame, else the plain placeholder; when `src` changes it keeps the picture it
/// drew until the new one has loaded.
///
/// `src` is a web or inline address. It may be a file on this device (a `file:` URL or an absolute path) only with
/// `allowLocalFile`: the picture's local copy, which the host resolved through the SDK media cache
/// (``FlareImageContent/localPath``, ``flarePictureSource(_:preferThumbnail:)``). A file address taken from message
/// content is never drawn.
public struct ImageMessageView: View {
    private let src: String?
    private let width: CGFloat
    private let height: CGFloat
    private let alt: String?
    private let onTap: (() -> Void)?
    private let allowLocalFile: Bool
    private let animated: Bool
    private let placeholderDataUrl: String?
    private let cropTop: Bool
    /// The picture failed to load; the next tap loads it again instead of opening it.
    @State private var failed = false
    @State private var attempt = 0
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    @Environment(\.displayScale) private var displayScale
    public init(src: String? = nil, width: CGFloat = 132, height: CGFloat = 92,
                alt: String? = nil, onTap: (() -> Void)? = nil, allowLocalFile: Bool = false, animated: Bool = false,
                placeholderDataUrl: String? = nil, cropTop: Bool = false) {
        self.animated = animated
        self.placeholderDataUrl = placeholderDataUrl
        self.cropTop = cropTop
        self.src = src; self.width = width; self.height = height; self.alt = alt; self.onTap = onTap
        self.allowLocalFile = allowLocalFile
    }

    /// What a tap does: retry a failed load, else the host's tap.
    static func tap(failed: Bool, retry: @escaping () -> Void, onTap: (() -> Void)?) -> (() -> Void)? {
        failed ? retry : onTap
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        picture(colors)
            .frame(width: width, height: height, alignment: cropTop ? .top : .center)
            .overlay(alignment: .bottomTrailing) { if animated && !failed { AnimatedImageBadge() } }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous))
            .accessibilityElement(children: .ignore)
            .flareMessageTap(Self.tap(failed: failed, retry: { failed = false; attempt += 1 }, onTap: onTap))
            .accessibilityLabel(failed ? "\(strings.imageLoadFailed) · \(strings.retry)"
                                : AnimatedImageBadge.label(alt?.isEmpty == false ? alt! : strings.messageImage,
                                                           animated: animated, strings: strings))
            .accessibilityValue(failed ? alt ?? "" : "")
            .onChange(of: src) { _ in failed = false; attempt = 0 }
    }

    private func picture(_ colors: FlareColors) -> some View {
        FlarePicture(url: flarePictureURL(src, local: allowLocalFile),
                     size: .cover(CGSize(width: width, height: height), scale: displayScale), attempt: attempt) { phase in
            switch phase {
            case .success(let image): AnyView(Image(decorative: image, scale: 1).resizable().scaledToFill())
            case .failure: AnyView(failure(colors).onAppear { failed = true })
            case .empty: AnyView(placeholder(colors))
            }
        }
    }

    private func placeholder(_ colors: FlareColors) -> some View {
        FlarePicturePlaceholder(dataUrl: placeholderDataUrl) {
            colors.bgTertiary.overlay(
                Image(systemName: "photo").font(.system(size: 26 * textScale)).foregroundColor(bodyForeground ?? colors.textTertiary))
        }
    }

    /// The failure placeholder (Vue FlareImageMessage): the broken picture and "图片加载失败 · 重试".
    private func failure(_ colors: FlareColors) -> some View {
        colors.bgTertiary.overlay(
            VStack(spacing: FlareSizes.spacingXs) {
                Image(systemName: "exclamationmark.triangle").font(.system(size: 20 * textScale))
                Text("\(strings.imageLoadFailed) · \(strings.retry)")
                    .font(.system(size: FlareSizes.fontSizeXs * textScale))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .foregroundColor(colors.textSecondary)
            .padding(FlareSizes.spacingSm))
    }
}

/// video — the poster (the tertiary surface while there is none) with the play disc at its centre and the duration
/// in its corner, named by its description (else 视频) with the duration as its value; emits `onPlay`.
///
/// An unknown duration (`duration` empty) draws no badge rather than a made-up 00:00. The timeline draws it at the
/// image width, 16:9 (``defaultWidth`` x ``defaultHeight``).
public struct VideoMessageView: View {
    /// The thumbnail's size when the caller gives none: the timeline's picture width at 16:9.
    public static let defaultWidth: CGFloat = 240
    public static let defaultHeight: CGFloat = 135

    private let poster: String?
    private let duration: String
    private let alt: String?
    private let width: CGFloat
    private let height: CGFloat
    private let localVideoPath: String?
    private let onPlay: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    public init(poster: String? = nil, duration: String = "", alt: String? = nil,
                width: CGFloat = VideoMessageView.defaultWidth, height: CGFloat = VideoMessageView.defaultHeight,
                localVideoPath: String? = nil,
                onPlay: (() -> Void)? = nil) {
        self.poster = poster; self.duration = duration; self.alt = alt; self.onPlay = onPlay
        self.width = width; self.height = height
        self.localVideoPath = localVideoPath
    }

    /// Whether the thumbnail carries a duration badge: only for a duration it knows.
    static func showsDuration(_ duration: String) -> Bool {
        !duration.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        ZStack {
            if let local = flareLocalVideoURL(localVideoPath) {
                FlareLocalVideoFrame(url: local, poster: poster, background: colors.bgTertiary).id(local)
            } else {
                NetImage(url: poster) { colors.bgTertiary }
            }
            FlareVideoPlayDisc()
            if Self.showsDuration(duration) {
                VStack { Spacer(); HStack { Spacer()
                    Text(duration).font(.system(size: FlareSizes.fontSize2xs * textScale).monospacedDigit())
                        .foregroundColor(.white)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Color.black.opacity(0.5)))
                } }.padding(FlareSizes.spacingSm)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous))
        .accessibilityElement(children: .ignore)
        .flareMessageTap(onPlay, minimum: FlareSizes.touchTargetMin)
        .accessibilityLabel(alt?.isEmpty == false ? alt! : strings.messageVideo)
        .accessibilityValue(Self.showsDuration(duration) ? duration : "")
    }
}

func flareLocalVideoURL(_ path: String?) -> URL? {
    guard let path, path.hasPrefix("/"), FileManager.default.isReadableFile(atPath: path) else { return nil }
    return URL(fileURLWithPath: path)
}

private struct FlareLocalVideoFrame: View {
    let url: URL
    let poster: String?
    let background: Color
    @State private var frame: CGImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let frame {
                Image(decorative: frame, scale: 1).resizable().scaledToFill()
            } else if failed {
                NetImage(url: poster) { background }
            } else {
                background
            }
        }.task {
            guard frame == nil, !failed else { return }
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 480, height: 480)
            do {
                let result = try await generator.image(at: .zero)
                guard !Task.isCancelled else { return }
                frame = result.image
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}

/// A video thumbnail's play affordance: the kit's play glyph, filled, in white on a translucent dark disc the size of
/// the minimum touch target — legible on a bright poster, a dark one, and the empty surface alike.
struct FlareVideoPlayDisc: View {
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    var body: some View {
        Circle()
            .fill(Color.black.opacity(0.45))
            .frame(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin)
            .overlay(
                Image(systemName: flareIconSymbol("play"))
                    .symbolVariant(.fill)
                    .font(.system(size: FlareSizes.fontSize3xl * textScale, weight: .semibold))
                    .foregroundColor(.white)
                    // The triangle's visual centre sits right of its box's centre.
                    .offset(x: 1.5)
            )
            .accessibilityHidden(true)
    }
}

/// audio / voice — glyph, waveform and duration; emits `onPlay`.
///
/// The glyph is what a tap does: play, pause while `playing`, or try again when `failed`. While a
/// playback is under way (`elapsedSeconds` set) the time counts down what is left — or up, when the
/// length is unknown (0) — and the waveform fills with what has played; `failed` says the playback
/// failed. With `onPlay` the body is one button named by that action, valued by the seconds shown.
public struct VoiceMessageView: View {
    private let seconds: Int
    private let playing: Bool
    private let elapsedSeconds: Int?
    private let failed: Bool
    private let outbound: Bool
    private let onPlay: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    public init(seconds: Int = 1, playing: Bool = false, elapsedSeconds: Int? = nil, failed: Bool = false,
                outbound: Bool = false, onPlay: (() -> Void)? = nil) {
        self.seconds = seconds; self.playing = playing; self.elapsedSeconds = elapsedSeconds
        self.failed = failed; self.outbound = outbound; self.onPlay = onPlay
    }

    private static let bars = 9

    /// The seconds shown: the whole message until a playback starts, then what is left of it; the
    /// seconds played when the length is unknown.
    static func shownSeconds(_ seconds: Int, elapsed: Int?) -> Int {
        let played = max(0, elapsed ?? 0)
        return seconds > 0 ? max(0, seconds - played) : played
    }

    /// The kit icon for what a tap does.
    static func glyph(playing: Bool, failed: Bool) -> String {
        failed ? "refresh" : playing ? "pause" : "play"
    }

    /// No partial progress can be drawn before playback starts or while the length is unknown.
    static func playedBars(_ seconds: Int, elapsed: Int?) -> Int {
        guard let elapsed, seconds > 0 else { return 0 }
        let fraction = min(1, Double(max(0, elapsed)) / Double(seconds))
        return Int((fraction * Double(bars)).rounded(.up))
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let shown = Self.shownSeconds(seconds, elapsed: elapsedSeconds)
        let wave = FlareVoiceWaveform(colors: colors, outbound: outbound,
                                      played: Self.playedBars(seconds, elapsed: elapsedSeconds))
        HStack(spacing: 8) {
            FlareVoicePlayDisc(icon: Self.glyph(playing: playing, failed: failed), colors: colors,
                               outbound: outbound, failed: failed)
                .flareTouchTarget()
            HStack(spacing: 2) {
                ForEach(1...Self.bars, id: \.self) { n in
                    RoundedRectangle(cornerRadius: 2).fill(wave.color(at: n - 1))
                        .frame(width: 2, height: CGFloat(4 + ((n * 5) % 13)))
                }
            }
            Text(failed ? strings.voicePlaybackFailed : flareVoiceDuration(shown))
                .font(.system(size: FlareSizes.fontSizeMd * textScale).monospacedDigit())
                .foregroundColor(bodyForeground ?? (failed ? colors.errorText : colors.messageMetaForeground))
        }
        .accessibilityElement(children: .ignore)
        .flareMessageTap(onPlay, minimum: FlareSizes.touchTargetMin)
        .accessibilityLabel(onPlay == nil ? strings.messageVoice : failed ? strings.retry : playing ? strings.pause : strings.play)
        .accessibilityValue(failed ? strings.voicePlaybackFailed : strings.voiceSeconds(shown))
    }
}

/// file — icon, name, and its size and type; emits `onOpen` from the card and, from the key at its trailing
/// edge, `onDownload` or `onReveal`. Override the leading [icon] to show a per-file-type glyph.
///
/// The key follows `downloadState`, the host's view of the file on this device: a download while it is not saved
/// (`idle`, or `failed` — try again), the save's progress while `downloading`, and once it is saved
/// (done) a folder that shows where it was saved. A saved file without a reveal handler keeps the download key.
public struct FileMessageView: View {
    enum Key: Equatable {
        case download
        /// A save under way, 0–100.
        case progress(Int)
        case folder
    }

    private let name: String
    private let size: String
    private let ext: String?
    private let icon: AnyView?
    private let onOpen: (() -> Void)?
    private let onDownload: (() -> Void)?
    private let downloadLabel: String?
    private let downloadState: FlareMediaDownloadState?
    private let onReveal: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.mediaLocateTitle) private var locateTitle
    /// - Parameters:
    ///   - downloadLabel: The download key's name; the kit's 下载 when nil.
    ///   - downloadState: The file on this device, as the host knows it; nil is not saved.
    ///   - onReveal: Shows the saved file in its folder; the key of a saved file.
    public init(name: String, size: String = "", ext: String? = nil, icon: AnyView? = nil,
                onOpen: (() -> Void)? = nil, onDownload: (() -> Void)? = nil, downloadLabel: String? = nil,
                downloadState: FlareMediaDownloadState? = nil, onReveal: (() -> Void)? = nil) {
        self.name = name; self.size = size; self.ext = ext; self.icon = icon
        self.onOpen = onOpen; self.onDownload = onDownload
        self.downloadLabel = downloadLabel
        self.downloadState = downloadState; self.onReveal = onReveal
    }

    /// The trailing key for `state`: a folder for a saved file the host can show, the progress while a save runs, else
    /// a download; none without a download handler.
    static func key(_ state: FlareMediaDownloadState?, canDownload: Bool, canReveal: Bool) -> Key? {
        guard canDownload else { return nil }
        switch state?.status {
        case .done? where canReveal: return .folder
        case .downloading?: return .progress(min(max(state?.progressPct ?? 0, 0), 100))
        default: return .download
        }
    }

    static func subtitle(size: String, ext: String?) -> String {
        [size, ext ?? ""].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: 3) {
            HStack(spacing: 11) {
                if let icon {
                    icon
                } else {
                    FlareFileBadge(fileType: ext?.uppercased() ?? MessageContentView.fileExtension(name), colors: colors)
                }
                VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                    Text(name).font(.system(size: FlareTextRoles.listRow.fontSize * textScale, weight: .semibold))
                        .foregroundColor(colors.textPrimary)
                        .lineLimit(2).truncationMode(.middle)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Self.subtitle(size: size, ext: ext))
                        .font(.system(size: FlareSizes.fontSizeSm * textScale).monospacedDigit())
                        .foregroundColor(colors.messageMetaForeground)
                        .lineLimit(1)
                }
            }
            .padding(FlareSizes.spacingSm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .flareMessageTap(onOpen, minimum: FlareSizes.touchTargetMin)
            if let key = Self.key(downloadState, canDownload: onDownload != nil, canReveal: onReveal != nil) {
                keyView(key, colors)
            }
        }
        .padding(.vertical, FlareSizes.spacing2xs)
        .padding(.leading, 5)
        .padding(.trailing, FlareSizes.spacingSm)
        .frame(maxWidth: FlareSizes.componentRichCardWidth, alignment: .leading)
    }

    /// A save offers cancellation when supported, otherwise only the progress ring.
    @ViewBuilder
    private func keyView(_ key: Key, _ colors: FlareColors) -> some View {
        let tint = colors.primaryText
        switch key {
        case .progress(let pct):
            if let cancel = downloadState?.onCancel {
                Button { cancel() } label: {
                    IconView("close", color: tint).frame(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin)
                        .background(Circle().fill(colors.bgTertiary))
                }.buttonStyle(.plain).accessibilityLabel(strings.mediaCancelSave)
            } else {
                ZStack {
                    Circle().stroke(tint.opacity(0.25), lineWidth: 2)
                    Circle().trim(from: 0, to: CGFloat(pct) / 100)
                        .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
                }
                .frame(width: FlareSizes.iconSizeSm, height: FlareSizes.iconSizeSm)
                .frame(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin)
                .background(Circle().fill(colors.bgTertiary))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(strings.downloading)
                .accessibilityValue("\(pct)%")
            }
        case .download, .folder:
            let folder = key == .folder
            Button { (folder ? onReveal : onDownload)?() } label: {
                Image(systemName: flareIconSymbol(folder ? "folder" : "download"))
                    .font(.system(size: FlareSizes.iconSizeMd))
                    .foregroundColor(tint)
                    .frame(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin)
                    .background(Circle().fill(colors.bgTertiary))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(folder ? locateTitle : (downloadLabel ?? strings.download))
        }
    }
}

/// A 35 × 44 document with its fold on the reading end and the extension below the lines.
struct FlareFileBadge: View {
    let fileType: String?
    let colors: FlareColors

    var body: some View {
        let tone: FlareTileTone = fileType == "PDF" ? .red : .amber
        let (paper, ink) = tone.palette(colors)
        paper
            .frame(width: FlareSizes.componentIconTileSize, height: FlareSizes.touchTargetMin)
            .overlay {
                if let fileType, !fileType.isEmpty {
                    ZStack(alignment: .topTrailing) {
                        UnevenRoundedRectangle(bottomLeadingRadius: FlareSizes.radiusXs)
                            .fill(ink.opacity(0.22))
                            .frame(width: FlareSizes.spacing2sm, height: FlareSizes.spacing2sm)
                        VStack(spacing: FlareSizes.spacing3xs) {
                            ForEach(0..<2) { _ in
                                Capsule().fill(ink.opacity(0.38))
                                    .frame(height: FlareSizes.spacing3xs)
                                    .padding(.horizontal, 9)
                            }
                            Spacer(minLength: 0)
                            Text(verbatim: String(fileType.prefix(4)))
                                .font(.system(size: FlareSizes.fontSizeXs, weight: .bold))
                                .lineLimit(1).minimumScaleFactor(0.6)
                                .frame(height: FlareSizes.fontSizeXs)
                        }
                        .padding(.top, 15)
                        .padding(.bottom, FlareSizes.spacingSm)
                    }
                } else {
                    FlareIconImage(name: "file", size: FlareSizes.iconSizeMd)
                }
            }
            .foregroundColor(ink)
            .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusSm))
            .accessibilityHidden(true)
    }
}
