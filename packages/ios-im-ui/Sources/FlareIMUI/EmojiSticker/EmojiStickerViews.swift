import SwiftUI

private let bracketKey = try! NSRegularExpression(pattern: "^\\[([a-z][a-z0-9_]*)\\]$")
private let bareKey = try! NSRegularExpression(pattern: "^([a-z][a-z0-9_]*)$")
private let emojiToken = try! NSRegularExpression(pattern: "\\[([a-z][a-z0-9_]*)\\]")

private func firstGroup(_ re: NSRegularExpression, _ s: String) -> String? {
    let range = NSRange(s.startIndex..<s.endIndex, in: s)
    guard let m = re.firstMatch(in: s, range: range), m.numberOfRanges > 1,
          let r = Range(m.range(at: 1), in: s) else { return nil }
    return String(s[r])
}

private func resolvePackKey(_ raw: String) -> String? {
    let t = raw.trimmingCharacters(in: .whitespaces)
    return firstGroup(bracketKey, t) ?? firstGroup(bareKey, t)
}

/// A text body animates only when the entire trimmed wire value is one known
/// bracket token. Mixed/inline emoji remain static first-frame images.
func flareLoneEmojiPackKey(_ text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.hasPrefix("["), trimmed.hasSuffix("]"),
          let key = resolvePackKey(trimmed),
          FlareEmojiStickerCatalog.shared.hasEmojiKey(key) else { return nil }
    return key
}

private func flareResized(_ image: FlarePlatformImage, to side: CGFloat) -> FlarePlatformImage {
    #if canImport(UIKit)
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
    return renderer.image { _ in image.draw(in: CGRect(x: 0, y: 0, width: side, height: side)) }
    #else
    let out = NSImage(size: CGSize(width: side, height: side))
    out.lockFocus()
    image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
    out.unlockFocus()
    return out
    #endif
}

// MARK: - Emoji-pack tokens inside a text body

/// One run of a text body: plain text, or an emoji-pack token (`[key]`) the catalog can draw.
enum FlareInlineEmojiRun: Equatable {
    case text(String)
    case emoji(key: String)
}

/// Splits `text` at the emoji-pack tokens the catalog knows, so a text body can draw them inline
/// (Vue `PlainTextEmojiRich`). A token whose key the catalog does not have stays inside the plain
/// text, so `[not_a_key]` reads exactly as it was written.
func flareInlineEmojiRuns(_ text: String,
                          isKnown: (String) -> Bool = { FlareEmojiStickerCatalog.shared.hasEmojiKey($0) })
    -> [FlareInlineEmojiRun] {
    guard text.contains("[") else { return text.isEmpty ? [] : [.text(text)] }
    let ns = text as NSString
    var runs: [FlareInlineEmojiRun] = []
    var last = 0
    emojiToken.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { match, _, _ in
        guard let match, match.numberOfRanges > 1 else { return }
        let key = ns.substring(with: match.range(at: 1))
        guard isKnown(key) else { return }
        if match.range.location > last {
            runs.append(.text(ns.substring(with: NSRange(location: last, length: match.range.location - last))))
        }
        runs.append(.emoji(key: key))
        last = match.range.location + match.range.length
    }
    if last < ns.length { runs.append(.text(ns.substring(from: last))) }
    return runs
}

/// Whether `text` carries at least one emoji-pack token the catalog can draw inline.
func flareHasInlineEmoji(_ text: String,
                         isKnown: (String) -> Bool = { FlareEmojiStickerCatalog.shared.hasEmojiKey($0) }) -> Bool {
    flareInlineEmojiRuns(text, isKnown: isKnown).contains {
        if case .emoji = $0 { return true }
        return false
    }
}

// Text-sized images of a bounded pack, kept in a plain table: an NSCache dropped them whenever the system
// was under memory pressure, so the same token was decoded again on every draw.
private let inlineEmojiLock = NSLock()
private nonisolated(unsafe) var inlineEmojiImages: [String: FlarePlatformImage] = [:]
// shortcut: emptied whole past this many key/size pairs; make it an LRU if packs grow far past it.
private let inlineEmojiLimit = 512

/// The image for an emoji-pack key at `side` points, resized once and kept: an inline token sits in a
/// line of text, where an animation per token would cost far more than it says, so this is the pack
/// image's first frame at text size.
func flareInlineEmojiImage(key: String, side: CGFloat) -> FlarePlatformImage? {
    let rounded = max(8, (side * 2).rounded() / 2)
    let cacheKey = "\(key)@\(rounded)"
    inlineEmojiLock.lock()
    let cached = inlineEmojiImages[cacheKey]
    inlineEmojiLock.unlock()
    if let cached { return cached }
    guard let image = FlareEmojiStickerCatalog.shared.emojiStaticImage(key) else { return nil }
    let resized = flareResized(image, to: rounded)
    inlineEmojiLock.lock(); defer { inlineEmojiLock.unlock() }
    if inlineEmojiImages.count >= inlineEmojiLimit { inlineEmojiImages.removeAll() }
    // Two first draws of one token keep the first image, so every later draw shares it.
    if let first = inlineEmojiImages[cacheKey] { return first }
    inlineEmojiImages[cacheKey] = resized
    return resized
}

func stickerMessageSize(_ pixels: CGSize) -> CGSize {
    guard pixels.width > 0, pixels.height > 0, pixels.width.isFinite, pixels.height.isFinite else {
        let side = FlareSizes.componentMessageStickerPlaceholderSize
        return CGSize(width: side, height: side)
    }
    let scale = min(FlareSizes.componentMessageStickerPixelScale,
                    FlareSizes.componentMessageStickerSize / max(pixels.width, pixels.height))
    return CGSize(width: pixels.width * scale, height: pixels.height * scale)
}

/// An animated (or static) webp from the bundled resource, with a fallback view.
/// Decodes every frame via ImageIO and cycles them at each frame's own duration.
struct FlareAnimatedBundleImage<Fallback: View>: View {
    private let url: URL?
    private let pixels: CGSize
    private let previewFrame: ((Image) -> AnyView)?
    private let fallback: () -> Fallback
    @State private var animation: FlareAnimatedFrames?
    @State private var index = 0
    @State private var decoded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(url: URL?, pixels: CGSize = .zero, previewFrame: ((Image) -> AnyView)? = nil,
                @ViewBuilder fallback: @escaping () -> Fallback) {
        self.previewFrame = previewFrame
        self.url = url
        self.pixels = pixels
        self.fallback = fallback
    }

    public var body: some View {
        let size = stickerMessageSize(animation?.frames.first?.size ?? pixels)
        Group {
            if let animation {
                let image = Image(flarePlatformImage: animation.frames[min(index, animation.frames.count - 1)])
                if let previewFrame { previewFrame(image) }
                else { image.resizable().scaledToFit() }
            } else if decoded || url == nil {
                fallback()
            } else if previewFrame != nil {
                ProgressView()
            } else {
                Color.clear
            }
        }
        .frame(width: previewFrame == nil ? size.width : nil, height: previewFrame == nil ? size.height : nil)
        .task(id: "\(url?.absoluteString ?? ""):\(reduceMotion)") {
            index = 0
            animation = nil
            decoded = false
            guard let url else { return }
            let source: FlareAnimatedImageSource
            if ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
                do { source = .data(try await flareLoadAnimatedData(from: url)) }
                catch {
                    if !Task.isCancelled { decoded = true }
                    return
                }
            } else {
                source = .file(url)
            }
            await play(source)
        }
    }

    @MainActor
    private func play(_ source: FlareAnimatedImageSource) async {
        var batch = await source.frames(firstFrameOnly: reduceMotion, messageStart: 0)
        guard !Task.isCancelled else { return }
        decoded = true
        while let current = batch, !Task.isCancelled {
            animation = current
            guard current.isAnimated || current.nextFrame != nil else { return }
            async let next = source.nextMessageFrames(after: current)
            for (i, delay) in current.durations.enumerated() {
                index = i
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            }
            if current.nextFrame != nil { batch = await next }
        }
    }
}

/// A static webp image from the bundled resource, with a fallback view.
struct FlareBundleImage<Fallback: View>: View {
    private let url: URL?
    private let fallback: () -> Fallback
    public init(url: URL?, @ViewBuilder fallback: @escaping () -> Fallback) {
        self.url = url
        self.fallback = fallback
    }
    public var body: some View {
        if let url, let img = FlareEmojiStickerCatalog.shared.image(at: url) {
            Image(flarePlatformImage: img).resizable().scaledToFit()
        } else {
            fallback()
        }
    }
}

/// Static first-frame renderer for local/remote and runtime-registered assets.
/// It never schedules a frame loop, even when [url] points to animated webp.
struct FlareStaticResourceImage<Fallback: View>: View {
    private let url: URL?
    private let data: Data?
    private let fallback: () -> Fallback
    @State private var image: FlarePlatformImage?
    @State private var decoded = false

    private let onReady: ((Bool) -> Void)?

    init(url: URL?, data: Data? = nil, onReady: ((Bool) -> Void)? = nil, @ViewBuilder fallback: @escaping () -> Fallback) {
        self.onReady = onReady
        self.url = url
        self.data = data
        self.fallback = fallback
    }

    var body: some View {
        Group {
            if let image { Image(flarePlatformImage: image).resizable().scaledToFit() }
            else if decoded { fallback() }
            else { Color.clear }
        }
        .task(id: "\(url?.absoluteString ?? ""):\(data?.count ?? 0)") {
            decoded = false
            image = nil
            onReady?(false)
            let frame: FlarePlatformImage?
            if let data {
                frame = await flareDecodeAnimatedDataAsync(data, firstFrameOnly: true)?.frames.first
            } else if let url, ["https", "http"].contains(url.scheme?.lowercased() ?? "") {
                let remote = try? await flareLoadAnimatedData(from: url)
                if let remote { frame = await flareDecodeAnimatedDataAsync(remote, firstFrameOnly: true)?.frames.first }
                else { frame = nil }
            } else {
                frame = await flareDecodeAnimatedFileAsync(url: url, firstFrameOnly: true)?.frames.first
            }
            guard !Task.isCancelled else { return }
            image = frame
            decoded = true
            onReady?(frame != nil)
        }
    }
}

/// Emoji-pack message body (`[key]` / bare key / a raw unicode emoji).
public struct FlareEmojiPackMessage: View {
    private let emoji: String
    private let isSelf: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.locale) private var locale
    @ObservedObject private var catalog = FlareEmojiStickerCatalog.shared

    public init(emoji: String, isSelf: Bool = false) {
        self.emoji = emoji
        self.isSelf = isSelf
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if let key = resolvePackKey(emoji) {
            let label = catalog.emojiBracketLabel(key, locale: locale.identifier)
            FlareAnimatedBundleImage(url: catalog.emojiImageURL(key)) {
                Text(label)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
        } else {
            Text(emoji).font(.system(size: 48))
        }
    }
}

/// Sticker message body — a bundled pack sticker (packageId + stickerId), else url.
public struct FlareStickerPackMessage: View {
    @Environment(\.flareStrings) private var strings
    private let stickerId: String
    private let packageId: String?
    private let url: String?
    private let width: Int?
    private let height: Int?
    private let isSelf: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ObservedObject private var catalog = FlareEmojiStickerCatalog.shared

    public init(stickerId: String, packageId: String? = nil, url: String? = nil,
                width: Int? = nil, height: Int? = nil, isSelf: Bool = false) {
        self.stickerId = stickerId
        self.packageId = packageId
        self.url = url
        self.width = width
        self.height = height
        self.isSelf = isSelf
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let pixels = CGSize(width: width ?? 0, height: height ?? 0)
        let bundleURL = stickerId.trimmingCharacters(in: .whitespaces).isEmpty
            ? nil
            : catalog.stickerImageURL(stickerId: stickerId, packageId: packageId)
        let remoteURL = url.flatMap(URL.init(string:)).flatMap {
            ["https", "http"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil
        }
        // The message plays the sticker (a GIF / animated WebP); the picker and previews keep the first frame.
        return FlareAnimatedBundleImage(url: bundleURL, pixels: pixels) {
            FlareAnimatedBundleImage(url: remoteURL, pixels: pixels) {
                VStack(spacing: FlareSizes.spacingXs) {
                    Image(systemName: "face.smiling")
                    Text(strings.stickerLoadFailed).font(.caption).multilineTextAlignment(.center)
                }
                .foregroundColor(colors.textSecondary)
                .padding(FlareSizes.spacingXs)
                .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).fill(colors.bgHover))
                .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).stroke(colors.borderPrimary))
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(strings.stickerLoadFailed)
            }
        }
    }
}

/// The composer picker uses resource keys for insertion and the host's
/// account-scoped history. Each presentation keeps its initial order even
/// when the host immediately persists and publishes a new list.
public struct FlareEmojiStickerPicker: View {
    private let onClose: (() -> Void)?
    private let onInsertEmoji: ((String) -> Void)?
    private let onSendSticker: ((_ packageId: String, _ stickerId: String) -> Void)?
    private let stickerDisabledReason: String?
    private let keyboard: FlareSearchKeyboard?
    private let emojiLabel: String?
    private let height: CGFloat?
    @State private var openedRecents: [String]
    @State private var query = ""
    @State private var stickers = false
    @State private var tab = 0
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ObservedObject private var catalog = FlareEmojiStickerCatalog.shared

    /// Pass nil for height in a constrained overlay. While search owns the
    /// keyboard it forwards Escape only after the input method is finished.
    public init(emojiLabel: String? = nil, height: CGFloat? = FlareSizes.componentEmojiPanelHeight,
                recentEmojiKeys: [String] = [], keyboard: FlareSearchKeyboard? = nil,
                stickerDisabledReason: String? = nil,
                onClose: (() -> Void)? = nil,
                onInsertEmoji: ((String) -> Void)? = nil,
                onSendSticker: ((_ packageId: String, _ stickerId: String) -> Void)? = nil) {
        self.emojiLabel = emojiLabel
        self.height = height
        _openedRecents = State(initialValue: recentEmojiKeys)
        self.keyboard = keyboard
        self.onClose = onClose
        self.onInsertEmoji = onInsertEmoji
        self.onSendSticker = onSendSticker
        self.stickerDisabledReason = stickerDisabledReason
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let packs = catalog.loadedStickerPacks()
        VStack(spacing: FlareSizes.spacingSm) {
            HStack(spacing: FlareSizes.spacingXs) {
                segment(emojiLabel ?? strings.composerEmoji, selected: !stickers, colors: colors) { stickers = false }
                segment(strings.sticker, selected: stickers, colors: colors) { stickers = true }
                Spacer(minLength: 0)
                if let onClose {
                    IconButtonView(icon: "close", accessibilityLabel: strings.emojiPanelCollapse,
                                   customSize: FlareSizes.componentComposerToolbarIcon, action: onClose)
                }
            }
            if !stickers {
                SearchBarView(text: $query, placeholder: strings.searchEmoji, appearance: .compact,
                              dismissesKeyboardOnOutsideTap: true, committedOnly: true, keyboard: keyboard)
                EmojiResults(query: query, recent: openedRecents, catalog: catalog, onInsert: onInsertEmoji)
            } else if packs.isEmpty {
                Text(strings.emptyStickerPack)
                    .foregroundColor(colors.textSecondary)
                    .frame(maxHeight: .infinity)
            } else {
                let current = min(tab, packs.count - 1)
                packTabs(packs.map(\.title), current: current, colors: colors)
                StickerPage(pack: packs[current], catalog: catalog, disabledReason: stickerDisabledReason,
                            onSend: onSendSticker)
            }
        }
        .padding(.top, FlareSizes.spacing2sm)
        .padding([.horizontal, .bottom], FlareSizes.spacing2md)
        .frame(height: height)
        .background(colors.bgPrimary)
    }

    private func segment(_ label: String, selected: Bool, colors: FlareColors,
                         onSelect: @escaping () -> Void) -> some View {
        Button(action: onSelect) {
            Text(label)
                .font(.system(size: FlareTextRoles.section.fontSize, weight: .medium))
                .foregroundColor(selected ? colors.primaryText : colors.textSecondary)
                .padding(.horizontal, FlareSizes.spacingMd)
                .frame(height: FlareSizes.controlHeightSm)
                .background(RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
                    .fill(selected ? colors.bgSelected : Color.clear))
                .flareTouchTarget()
        }
        .buttonStyle(.plain)
        .flareCompactLayout(height: FlareSizes.componentComposerToolbarIcon)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func packTabs(_ labels: [String], current: Int, colors: FlareColors) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: FlareSizes.spacing2xs) {
                ForEach(Array(labels.enumerated()), id: \.offset) { idx, label in
                    let selected = idx == current
                    segment(label, selected: selected, colors: colors) { tab = idx }
                }
            }
            .padding(.horizontal, FlareSizes.spacingSm)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    struct EmojiResults: View {
        let query: String
        let recent: [String]
        let catalog: FlareEmojiStickerCatalog
        let onInsert: ((String) -> Void)?

        /// The picker opens with three rows of favorites, then follows the project manifest.
        static func orderedKeys(_ keys: [String]) -> [String] {
            let favorites = [
                "smiling_face", "face_with_tears_of_joy", "grinning_face_with_big_eyes", "winking_face",
                "smiling_face_with_open_hands", "smiling_face_with_hearts", "thinking_face", "red_heart",
                "partying_face", "smiling_face_with_sunglasses", "beaming_face_with_smiling_eyes",
                "rolling_on_the_floor_laughing", "smiling_face_with_smiling_eyes", "grinning_face_with_smiling_eyes",
                "face_blowing_a_kiss", "smirking_face", "face_with_open_mouth", "loudly_crying_face",
                "face_holding_back_tears", "saluting_face", "squinting_face_with_tongue",
                "grinning_squinting_face", "expressionless_face", "grinning_cat"
            ]
            let available = Set(keys)
            let pinned = Set(favorites)
            return favorites.filter(available.contains) + keys.filter { !pinned.contains($0) }
        }

        @Environment(\.locale) private var locale
        @Environment(\.flareStrings) private var strings
        @Environment(\.colorScheme) private var scheme
        @Environment(\.flareBrandTheme) private var flareBrandTheme

        var body: some View {
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let keys = Self.orderedKeys(catalog.loadedEmojiKeys())
            let term = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let matches = term.isEmpty ? keys : keys.filter {
                $0.contains(term) || catalog.emojiLabel($0, locale: "zh-Hans").contains(term)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                    if term.isEmpty { recentRow(available: keys, colors: colors) }
                    if matches.isEmpty {
                        Text(strings.noMatchingEmoji)
                            .font(.system(size: FlareSizes.fontSizeLg))
                            .foregroundColor(colors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, FlareSizes.spacingLg)
                    } else {
                        Text(term.isEmpty ? strings.emojiAll : strings.emojiSearchResults)
                            .font(.system(size: FlareTextRoles.caption.fontSize, weight: .medium))
                            .foregroundColor(colors.textSecondary)
                            .accessibilityAddTraits(.isHeader)
                        grid(matches)
                    }
                }
            }
            .id(term)
        }

        @ViewBuilder
        private func recentRow(available: [String], colors: FlareColors) -> some View {
            let visible = flareVisibleRecentEmoji(recent, available: available)
            if !visible.isEmpty {
                VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                    Text(strings.emojiRecent)
                        .font(.system(size: FlareTextRoles.caption.fontSize, weight: .medium))
                        .foregroundColor(colors.textSecondary)
                        .accessibilityHidden(true)
                    grid(Array(visible.prefix(flareEmojiRecentMax)))
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(strings.emojiRecent)
                Divider()
            }
        }

        private func grid(_ keys: [String]) -> some View {
            let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 8)
            return LazyVGrid(columns: columns, spacing: 0) {
                ForEach(keys, id: \.self) { key in
                    let label = catalog.emojiBracketLabel(key, locale: locale.identifier)
                    Button { onInsert?(key) } label: {
                        FlareStaticResourceImage(
                            url: catalog.emojiImageURL(key),
                            data: catalog.emojiStaticPreviewData(key)
                        ) { Text(label) }
                            .frame(width: FlareSizes.iconSizeXl, height: FlareSizes.iconSizeXl)
                            .frame(maxWidth: .infinity)
                            .frame(height: FlareSizes.touchTargetMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(onInsert == nil)
                    .accessibilityLabel(label)
                }
            }
        }
    }

    struct StickerPage: View {
        let pack: FlareStickerPack
        let catalog: FlareEmojiStickerCatalog
        var disabledReason: String?
        let onSend: ((_ packageId: String, _ stickerId: String) -> Void)?
        private var canSend: Bool { disabledReason == nil && onSend != nil }
        @Environment(\.flareStrings) private var strings
        @Environment(\.colorScheme) private var scheme
        @Environment(\.flareBrandTheme) private var flareBrandTheme

        var body: some View {
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let side = FlareSizes.componentDocumentThumbHeight
            let columns = [GridItem(.adaptive(minimum: side), spacing: FlareSizes.spacingSm)]
            VStack(spacing: 0) {
                if canSend {
                    Text(strings.stickerTapToSend)
                        .font(.system(size: FlareSizes.fontSizeSm))
                        .foregroundColor(colors.textSecondary)
                        .padding(.vertical, FlareSizes.spacingSm)
                }
                ScrollView {
                    LazyVGrid(columns: columns, spacing: FlareSizes.spacingSm) {
                        ForEach(pack.stickerIds, id: \.self) { id in sticker(id, side: side) }
                    }
                    .padding(FlareSizes.spacingSm)
                }
                .id(pack.id)
            }
        }

        private func sticker(_ id: String, side: CGFloat) -> some View {
            let source = StickerSource(url: catalog.stickerImageURL(stickerId: id, packageId: pack.id),
                                       data: catalog.stickerStaticPreviewData(stickerId: id, packageId: pack.id))
            return StickerTile(source: source, pack: pack, id: id, side: side,
                               disabledReason: disabledReason, onSend: onSend)
                .id(source)
        }
    }

    struct StickerSource: Hashable {
        let url: URL?
        let data: Data?
    }

    struct StickerTile: View {
        let source: StickerSource
        let pack: FlareStickerPack
        let id: String
        let side: CGFloat
        let disabledReason: String?
        let onSend: ((String, String) -> Void)?
        @State private var ready = false
        @Environment(\.flareStrings) private var strings

        var body: some View { button(frameReady: ready) }

        func button(frameReady: Bool) -> some View {
            let canSend = frameReady && disabledReason == nil && onSend != nil
            return Button { if canSend { onSend?(pack.id, id) } } label: {
                FlareStaticResourceImage(url: source.url, data: source.data, onReady: { ready = $0 }) { Text(id) }
                    .frame(width: side, height: side)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .opacity(canSend ? 1 : FlareOpacity.disabled)
            .accessibilityLabel("\(pack.title) \(id)")
            .accessibilityHint(canSend ? strings.stickerTapToSend : disabledReason ?? "")
        }
    }
}
