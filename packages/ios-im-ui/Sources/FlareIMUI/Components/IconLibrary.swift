import SwiftUI

/// Ordered list of the semantic icon names supported by `IconView`.
public let flareIconNames: [String] = [
    "search", "send", "more", "back", "close",
    "check", "add", "remove", "edit", "delete",
    "heart", "comment", "chats", "moments", "share", "camera",
    "image", "location", "mic", "phone", "video",
    "settings", "person", "people", "person-add", "star",
    "download", "link", "emoji", "file",
    "folder", "notification", "mute", "copy", "forward",
    "reply", "refresh", "chevron-down", "chevron-right", "arrow-down",
    "warning", "info", "success", "error", "calendar",
    "clock", "eye", "eye-off", "lock", "qr",
    "block", "tag", "announcement", "theme", "language", "devices", "logout",
    "pin", "poll",
    // Message actions
    "recall", "unpin", "merge-forward", "multi-select", "quote",
    "reaction", "translate", "mention", "read", "mark",
    // Composer
    "rich-text", "attachment",
    // Conversation
    "mark-unread", "archive", "unarchive", "clear-history",
    // Calls
    "mic-off", "camera-off", "speaker", "speaker-off", "end-call",
    "switch-camera", "screen-share",
    // Media
    "play", "pause", "expand", "collapse", "zoom-in", "zoom-out", "rotate",
    // Members
    "group", "admin", "remove-member", "transfer-owner", "silence", "report", "reports",
    // General
    "chevron-up", "chevron-left", "keyboard", "mini-app",
    "pin-self", "diagnostics", "card", "id", "join-request", "storage",
    "red-packet", "plugin",
    // The location picker's "use current location" key.
    "locate",
    // The wallet entry of the 我 page (a plugin's account entry).
    "wallet", "scan", "flashlight", "chart", "gift",
    "images", "key", "sliders", "help", "tags", "compose", "cloud-off",
    "message-circle-plus", "globe", "flag", "user-round", "smile", "list-filter", "pencil-line",
    "layers", "list-tree", "calendar-check", "circle", "sun", "receipt", "waveform",
]

/// Preferred SF Symbols for semantic icons. ``IconView`` handles system availability and shared paths.
public let flareIconMap: [String: String] = [
    "search": "magnifyingglass",
    "send": "paperplane",
    "more": "ellipsis",
    "back": "arrow.left",
    "close": "xmark",
    "check": "checkmark",
    "add": "plus",
    "remove": "minus",
    "edit": "pencil",
    "delete": "trash",
    "heart": "heart",
    "comment": "bubble.left",
    "share": "square.and.arrow.up", // Raw SF Symbol only. FlareIconImage draws the three connected nodes.
    "camera": "camera",
    "image": "photo",
    // A map pin, as the location message and attach tile draw it (`location` is the current-position arrow).
    "location": "mappin.and.ellipse",
    "mic": "mic",
    "phone": "phone",
    "video": "video",
    "settings": "gearshape",
    "person": "person",
    "people": "person.2",
    "person-add": "person.badge.plus",
    "star": "star",
    "download": "arrow.down.circle",
    "link": "link",
    "emoji": "face.smiling",
    "file": "doc",
    "folder": "folder",
    "notification": "bell",
    "mute": "bell.slash",
    "copy": "doc.on.doc",
    "forward": "arrowshape.turn.up.right",
    "reply": "arrowshape.turn.up.left",
    "refresh": "arrow.clockwise",
    "chevron-down": "chevron.down",
    "chevron-right": "chevron.right",
    "arrow-down": "arrow.down",
    "warning": "exclamationmark.triangle",
    "info": "info.circle",
    "success": "checkmark.circle",
    // An exclamation circle: an x-circle reads as cancel.
    "error": "exclamationmark.circle",
    "calendar": "calendar",
    "clock": "clock",
    "eye": "eye",
    "eye-off": "eye.slash",
    "lock": "lock",
    "qr": "qrcode",
    "scan": "qrcode.viewfinder",
    "flashlight": "flashlight.on.fill",
    "chart": "chart.bar",
    "gift": "gift",
    "images": "photo.on.rectangle",
    "key": "key",
    "sliders": "slider.horizontal.3",
    "help": "questionmark.circle",
    "tags": "tag",
    "compose": "square.and.pencil",
    "cloud-off": "icloud.slash",
    "message-circle-plus": "plus.bubble",
    "globe": "globe",
    "flag": "flag",
    "user-round": "person",
    "smile": "face.smiling",
    "list-filter": "line.3.horizontal.decrease",
    "layers": "square.3.layers.3d",
    "list-tree": "list.bullet.indent",
    "calendar-check": "calendar.badge.checkmark",
    "circle": "circle",
    "sun": "sun.max",
    "receipt": "receipt",
    "waveform": "waveform",
    "pencil-line": "pencil.line",
    "chats": "bubble.left.and.bubble.right",
    "moments": "safari",
    "block": "nosign",
    "tag": "tag",
    "announcement": "megaphone",
    "theme": "moon",
    "language": "globe",
    // More than one device, not a single laptop.
    "devices": "laptopcomputer.and.iphone",
    "logout": "rectangle.portrait.and.arrow.right",
    "pin": "pin",
    "poll": "chart.bar",
    "recall": "arrow.uturn.backward",
    "unpin": "pin.slash",
    "merge-forward": "arrow.triangle.merge",
    "multi-select": "checklist",
    "quote": "quote.opening",
    // SF Symbols has no face-with-plus; the add-reaction key shares the emoji face.
    "reaction": "face.smiling",
    // `translate` needs iOS 17.4; `character.bubble` is the translation glyph available at iOS 16.
    "translate": "character.bubble",
    "mention": "at",
    // SF Symbols has no double check; an opened envelope reads as "read".
    "read": "envelope.open",
    // The kit draws the bookmark with a plus (``FlareBookmarkAddIcon``), as the other kits do; SF Symbols has none,
    // so the stand-in for a raw `Image(systemName:)` is the filled bookmark, unlike `pin-self`'s outline.
    "mark": "bookmark.fill",
    // The fallback for a raw SF Symbol consumer stays a literal T in every locale.
    "rich-text": "t.square",
    "attachment": "paperclip",
    "mark-unread": "message.badge",
    "archive": "archivebox",
    "unarchive": "tray.and.arrow.up",
    "clear-history": "eraser",
    "mic-off": "mic.slash",
    "camera-off": "video.slash",
    "speaker": "speaker.wave.2",
    "speaker-off": "speaker.slash",
    "end-call": "phone.down",
    "switch-camera": "arrow.triangle.2.circlepath.camera",
    "screen-share": "rectangle.on.rectangle",
    "play": "play",
    "pause": "pause",
    "expand": "arrow.up.left.and.arrow.down.right",
    "collapse": "arrow.down.right.and.arrow.up.left",
    "zoom-in": "plus.magnifyingglass",
    "zoom-out": "minus.magnifyingglass",
    "rotate": "rotate.right",
    "group": "person.3",
    "admin": "checkmark.shield",
    "remove-member": "person.badge.minus",
    "transfer-owner": "key",
    // A member who cannot speak. SF Symbols has no slashed speech bubble; a silenced voice waveform
    // is the same concept and stays apart from `speaker-off` (audio output) and `mic-off`.
    "silence": "waveform.slash",
    "report": "flag",
    "reports": "exclamationmark.octagon",
    "chevron-up": "chevron.up",
    "chevron-left": "chevron.left",
    "keyboard": "keyboard",
    "mini-app": "square.grid.2x2",
    // Round 9: concepts every kit drew under a name that meant something else.
    "pin-self": "bookmark",
    "diagnostics": "ladybug",
    "card": "person.crop.rectangle",
    "id": "number",
    "join-request": "tray.and.arrow.down",
    "storage": "internaldrive",
    // SF Symbols has no red packet: the kit draws its own glyph (``FlareIconImage``); the envelope is what a raw
    // `Image(systemName:)` of this name shows.
    "red-packet": "envelope",
    // The generic plugin glyph: a "+" tile whose icon is not a registry name draws it.
    "plugin": "puzzlepiece.extension",
    // A crosshair, not the map pin `location` draws.
    "locate": "scope",
    // iOS 18 / macOS 15 (SF Symbols 6); below that the symbol in ``flareIconFloorSymbols`` is drawn.
    "wallet": "wallet.bifold",
]

/// Symbols for the names whose ``flareIconMap`` symbol is newer than the package's iOS 16 / macOS 13 floor: what
/// ``flareIconSymbol(_:)`` draws on an older system.
let flareIconFloorSymbols: [String: String] = [
    "calendar-check": "calendar",
    "receipt": "doc.text",
    "wallet": "creditcard",
]

/// Names drawn by the kit in the caller's foreground colour.
let flareKitGlyphNames = Set(StrokeGlyphs.paths.keys).union(["share", "red-packet", "mark"])

/// Shared drawing for semantic icons, buttons and menus.
struct FlareIconImage: View {
    let name: String
    let size: CGFloat
    var weight: Font.Weight = .regular

    /// Flutter's glyph size is a square canvas. SF Symbol point sizes
    /// describe the font, so wide symbols otherwise push the next label over.
    static func symbol(_ name: String, size: CGFloat, weight: Font.Weight = .regular) -> some View {
        let fraction: CGFloat
        switch name {
        case "chevron-right", "chevron-left", "chevron-down", "chevron-up": fraction = 0.5
        default: fraction = 20 / 24
        }
        let ink = size * fraction
        return Image(systemName: flareIconSymbol(name))
            .resizable()
            .scaledToFit()
            .fontWeight(weight)
            .frame(width: ink, height: ink)
            .rotationEffect(.degrees(name == "pin" ? 45 : 0))
            .frame(width: size, height: size)
    }

    var body: some View {
        if let path = StrokeGlyphs.paths[name] {
            StrokeGlyphView(path: path, size: size)
                .flipsForRightToLeftLayoutDirection(name == "send")
        } else {
            switch name {
            case "share": share.frame(width: size, height: size)
            case "red-packet": FlareRedPacketIcon().frame(width: size, height: size)
            case "mark": FlareBookmarkAddIcon(size: size, weight: weight)
            default: Self.symbol(name, size: size, weight: weight)
            }
        }
    }

    /// Flutter's Material `share_outlined` on its 24-unit grid.
    private var share: Path {
        var path = Path()
        for center in [CGPoint(x: 6, y: 12), CGPoint(x: 18, y: 5), CGPoint(x: 18, y: 19)] {
            path.addEllipse(in: CGRect(origin: center, size: .zero).insetBy(dx: -2, dy: -2))
        }
        path.move(to: CGPoint(x: 8, y: 11))
        path.addLine(to: CGPoint(x: 16, y: 6))
        path.move(to: CGPoint(x: 8, y: 13))
        path.addLine(to: CGPoint(x: 16, y: 18))
        return path.strokedPath(StrokeStyle(lineWidth: 2)).applying(.init(scaleX: size / 24, y: size / 24))
    }
}

/// `mark`: the bookmark with a plus that Flutter's `bookmark_add` and Lucide's `BookmarkPlus` draw, built from the
/// outline bookmark symbol with a plus inside its body.
struct FlareBookmarkAddIcon: View {
    let size: CGFloat
    var weight: Font.Weight = .regular

    var body: some View {
        Image(systemName: "bookmark")
            .font(.system(size: size, weight: weight))
            .overlay(Image(systemName: "plus").font(.system(size: size * 0.4, weight: weight)).offset(y: -size * 0.06))
            .accessibilityHidden(true)
    }
}

/// `red-packet`: the card's small envelope as a single-colour line glyph on the 24 grid — a 15 x 19.5 body with 2.7
/// corners, a flap curve hanging from the sides (at 0.7 of the flap) to the flap's depth (0.42 of the height) in
/// the middle, and a solid seal of radius 2.6 on its lowest point. Lines follow SF Symbols' regular weight.
struct FlareRedPacketIcon: View {
    var body: some View {
        ZStack {
            FlareRedPacketIconLines().fill()
            FlareRedPacketIconSeal().fill()
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// The glyph's geometry on the 24 grid.
    enum Grid {
        static let left: CGFloat = 4.5, right: CGFloat = 19.5, top: CGFloat = 2.25, bottom: CGFloat = 21.75
        static let corner: CGFloat = 2.7
        static let flap: CGFloat = (bottom - top) * 0.42
        static let side: CGFloat = flap * 0.7
        static let seal: CGFloat = 2.6
        /// The line, in grid units: SF Symbols' regular weight at this size.
        static let line: CGFloat = 1.8
    }
}

private struct FlareRedPacketIconLines: Shape {
    func path(in rect: CGRect) -> Path {
        typealias G = FlareRedPacketIcon.Grid
        let u = min(rect.width, rect.height) / 24
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * u, y: rect.minY + y * u) }
        var path = Path(roundedRect: CGRect(origin: p(G.left, G.top), size: CGSize(width: (G.right - G.left) * u,
                                                                                    height: (G.bottom - G.top) * u)),
                        cornerRadius: G.corner * u)
        // The flap: a quadratic through (12, top + flap), its control as far below that point as the sides are above.
        path.move(to: p(G.left, G.top + G.side))
        path.addQuadCurve(to: p(G.right, G.top + G.side), control: p(12, G.top + G.flap + (G.flap - G.side)))
        // Stroked here, so the line scales with the glyph as a symbol's does.
        return path.strokedPath(StrokeStyle(lineWidth: G.line * u, lineCap: .round, lineJoin: .round))
    }
}

private struct FlareRedPacketIconSeal: Shape {
    func path(in rect: CGRect) -> Path {
        typealias G = FlareRedPacketIcon.Grid
        let u = min(rect.width, rect.height) / 24
        let centre = CGPoint(x: rect.minX + 12 * u, y: rect.minY + (G.top + G.flap) * u)
        return Path(ellipseIn: CGRect(x: centre.x - G.seal * u, y: centre.y - G.seal * u,
                                      width: G.seal * 2 * u, height: G.seal * 2 * u))
    }
}

/// The registry name an icon name from data resolves to (a plugin's manifest, the IM SDK, a host's
/// configuration): the name trimmed; a registry name is itself, an empty name is nil (no icon is drawn), and any
/// other name is `plugin`, the neutral extension glyph — never a question mark, a blank or the name drawn as text.
/// A debug build says so once per unknown name. The same function on every kit (spec/icon-fallback-vectors.json).
public func flareIconNameOrFallback(_ name: String?) -> String? {
    let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return nil }
    if flareIconMap[trimmed] != nil { return trimmed }
    #if DEBUG
    flareWarnUnknownIcon(trimmed)
    #endif
    return "plugin"
}

/// Resolves a semantic name for controls that require an SF Symbol. Empty and unknown names draw `plugin`.
///
/// A name that is not in the registry says so once in a debug build — an SF Symbol name passed where a kit name
/// belongs (`"person.2"` for `people`) is not a compile error and would otherwise be a silent wrong glyph.
func flareIconSymbol(_ name: String) -> String {
    let resolved = flareIconNameOrFallback(name) ?? "plugin"
    if let floor = flareIconFloorSymbols[resolved] {
        switch resolved {
        case "calendar-check":
            if #unavailable(iOS 17.0, macOS 14.0) { return floor }
        case "receipt":
            if #unavailable(iOS 18.2, macOS 15.2) { return floor }
        default:
            if #unavailable(iOS 18.0, macOS 15.0) { return floor }
        }
    }
    return flareIconMap[resolved] ?? "puzzlepiece.extension"
}

#if DEBUG
private let flareUnknownIconLock = NSLock()
private nonisolated(unsafe) var flareWarnedIcons: Set<String> = []

/// Says an icon name is unknown once per name, so a list of 200 rows does not print 200 lines.
private func flareWarnUnknownIcon(_ name: String) {
    flareUnknownIconLock.lock()
    let unseen = flareWarnedIcons.insert(name).inserted
    flareUnknownIconLock.unlock()
    guard unseen else { return }
    print("[FlareIMUI] unknown icon name \"\(name)\" — pass one of flareIconNames; drawing the fallback glyph")
}
#endif

/// Action ids that stand for a kit icon name, so a header action needs no `icon` of its own to draw
/// the right glyph. The same four on every platform.
let flareActionIconAliases: [String: String] = [
    "audioCall": "phone",
    "videoCall": "video",
    "addMember": "person-add",
    "details": "info",
]

/// Whether an action id names an icon by itself: an alias or a kit icon name.
func flareActionIdNamesIcon(_ id: String) -> Bool {
    flareActionIconAliases[id] != nil || flareIconMap[id] != nil
}

/// Renders a Flare semantic icon, using the shared stroke paths for chat controls.
///
/// A name outside the registry draws the `plugin` glyph and an empty name draws
/// nothing (``flareIconNameOrFallback(_:)``). The default colour is the
/// theme-aware `textSecondary` token.
public struct IconView: View {
    private let name: String
    private let size: CGFloat
    private let color: Color?
    private let accessibilityLabel: String?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    /// `accessibilityLabel` is the icon's own name. Leave it nil for a decorative
    /// icon inside an already-labelled control: the symbol is hidden from
    /// VoiceOver instead of announcing SF Symbols' own name over that label.
    public init(_ name: String, size: CGFloat = 20, color: Color? = nil, accessibilityLabel: String? = nil) {
        self.name = name
        self.size = size
        self.color = color
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        let tint = color ?? FlareColors.of(scheme, brand: flareBrandTheme).textSecondary
        if let name = flareIconNameOrFallback(name), flareKitGlyphNames.contains(name) {
            FlareIconImage(name: name, size: size)
                .foregroundColor(tint)
                .accessibilityLabel(accessibilityLabel ?? "")
                .accessibilityHidden(accessibilityLabel == nil)
        } else if let name = flareIconNameOrFallback(name) {
            FlareIconImage.symbol(name, size: size)
                .foregroundColor(tint)
                .accessibilityLabel(accessibilityLabel ?? "")
                .accessibilityHidden(accessibilityLabel == nil)
        }
    }
}
