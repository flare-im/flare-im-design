import AVFoundation
import SwiftUI

// Standalone, presentational per-type message bodies (clean params, no SDK /
// media coupling) — drop any single one into your own layout. Interaction is
// surfaced as closures: the host owns the URLs/handlers. The SDK-driven
// dispatcher `MessageContentView` stays the batteries-included path.
// Spec: Message/MessageContentView content types, decomposed into components.

private struct MessageBodyForegroundKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

/// The room a text keeps at the end of its last line for the meta drawn over it (the inline placement of
/// `spec/message-meta-placement-vectors.json`): the meta's words at the meta's size, drawn clear.
struct FlareTextTrailingReservation: Equatable {
    let text: String
    let size: CGFloat
}

private struct FlareTextTrailingReservationKey: EnvironmentKey {
    static let defaultValue: FlareTextTrailingReservation? = nil
}

extension EnvironmentValues {
    var flareTextTrailingReservation: FlareTextTrailingReservation? {
        get { self[FlareTextTrailingReservationKey.self] }
        set { self[FlareTextTrailingReservationKey.self] = newValue }
    }
}

extension EnvironmentValues {
    var flareMessageBodyForeground: Color? {
        get { self[MessageBodyForegroundKey.self] }
        set { self[MessageBodyForegroundKey.self] = newValue }
    }
}

extension View {
    /// Attach an optional tap handler without changing layout.
    @ViewBuilder func flareMessageTap(_ action: (() -> Void)?, minimum: CGFloat = FlareSizes.touchTarget) -> some View {
        if let action {
            Button(action: action) {
                self.frame(minHeight: minimum).contentShape(Rectangle())
            }.buttonStyle(.plain)
        } else { self }
    }
}

extension View {
    /// Text selection when `enabled`: the text and rich-text bodies share it.
    @ViewBuilder func textSelectableIf(_ enabled: Bool) -> some View {
        if enabled { self.textSelection(.enabled) } else { self }
    }
}

/// The URL a message picture loads from. A web or inline address loads as given; a file on this device — a `file:`
/// URL or an absolute path — only when `local`: the picture's local copy, which the host resolved through the SDK
/// media cache (``FlareImageContent/localPath``). Message content is written by someone else, and a file reference in
/// it must not have the reader's app open local data.
func flarePictureURL(_ raw: String?, local: Bool = false) -> URL? {
    guard let raw, !raw.isEmpty else { return nil }
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.hasPrefix("/") { return local ? URL(fileURLWithPath: trimmed) : nil }
    guard let url = URL(string: local ? trimmed : raw) else { return nil }
    return url.isFileURL && !local ? nil : url
}

/// A picture with a placeholder fallback: a network image from a host-provided URL, or — only when `local` — the
/// file on this device that is the picture's local copy (``flarePictureURL(_:local:)``).
struct NetImage<Placeholder: View>: View {
    let url: String?
    let local: Bool
    let placeholder: () -> Placeholder

    init(url: String?, local: Bool = false, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.url = url; self.local = local; self.placeholder = placeholder
    }

    var body: some View {
        if let u = flarePictureURL(url, local: local) {
            AsyncImage(url: u) { image in
                image.resizable().scaledToFill()
            } placeholder: { placeholder() }
        } else {
            placeholder()
        }
    }
}

/// Linkify bare URLs into an AttributedString (built incrementally so ranges
/// stay correct even with repeated links).
private func linkified(_ text: String, linkColor: Color) -> AttributedString {
    var result = AttributedString("")
    let ns = text as NSString
    guard let re = try? NSRegularExpression(
        pattern: "((?:https?://)?[a-z0-9.-]+\\.[a-z]{2,}(?:/\\S*)?)", options: .caseInsensitive)
    else { return AttributedString(text) }
    var last = 0
    re.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { m, _, _ in
        guard let m else { return }
        if m.range.location > last {
            result += AttributedString(ns.substring(with: NSRange(location: last, length: m.range.location - last)))
        }
        let href = ns.substring(with: m.range)
        var link = AttributedString(href)
        link.link = URL(string: href.hasPrefix("http") ? href : "https://\(href)")
        link.foregroundColor = linkColor
        link.underlineStyle = .single
        result += link
        last = m.range.location + m.range.length
    }
    if last < ns.length { result += AttributedString(ns.substring(from: last)) }
    return result
}

/// text — linkifies bare URLs, draws the emoji-pack tokens it knows, and reports `onLinkTap`;
/// `selectable` allows copy.
///
/// A tapped link goes to `onLinkTap`. Without one the body opens a web address itself (`http` and
/// `https`, after ``safeExternalURL(_:)``) rather than swallowing the tap; any other scheme opens
/// nothing (``linkTap(_:hostHandles:)``).
///
/// An emoji-pack token (`[key]`) whose key the bundled catalog has is drawn inline at text size, as
/// the pack image's first frame; a token the catalog does not know stays the text it was written as.
///
/// `mentions` emphasize mention runs, which read as names, not links: in an incoming bubble the
/// primary text colour at weight 500, and a mention of the reader or of everyone also sits on the
/// selected ground (small radius, 2pt past the run on each side; square and flush before iOS 18 and
/// macOS 15, where Text cannot draw a rounded run); in an outgoing bubble the bubble foreground at
/// weight 600 with no ground. Without mentions the text renders exactly as it always has.
public struct TextMessageView: View {
    private let text: String
    private let isSelf: Bool
    private let selectable: Bool
    private let mentions: [FlareTextMentionSpan]
    private let onLinkTap: ((String) -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    @Environment(\.flareCompactOverlays) private var compact
    @Environment(\.flareTextTrailingReservation) private var reservation
    @ObservedObject private var emojiCatalog = FlareEmojiStickerCatalog.shared
    public init(text: String, isSelf: Bool = false, selectable: Bool = false,
                mentions: [FlareTextMentionSpan] = [], onLinkTap: ((String) -> Void)? = nil) {
        self.text = text
        self.isSelf = isSelf
        self.selectable = selectable
        self.mentions = mentions
        self.onLinkTap = onLinkTap
    }
    @ViewBuilder public var body: some View {
        if selectable {
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let role = compact ? FlareTextRoles.messageMobile : FlareTextRoles.message
            MessageTextSelection(text: text, size: role.fontSize * textScale, color: bodyForeground ??
                (isSelf ? colors.messageOutgoingForeground : colors.messageIncomingForeground))
        } else if let loneEmoji = flareLoneEmojiPackKey(text) {
            FlareEmojiPackMessage(emoji: loneEmoji, isSelf: isSelf)
        } else {
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let segments = mentions.isEmpty ? [] : Self.segments(text, mentions: mentions)
            let role = compact ? FlareTextRoles.messageMobile : FlareTextRoles.message
            let messageSize = role.fontSize * textScale
            textContent(segments, colors: colors, fontSize: messageSize)
                .font(.system(size: messageSize))
                .lineSpacing(messageSize * (role.lineHeight - FlareSizes.lineHeightTight))
                .frame(minHeight: messageSize * role.lineHeight)
                // The bubble's foreground when a row sets one (a failed message's failure surface), else the side's.
                .foregroundColor(bodyForeground ?? (isSelf ? colors.messageOutgoingForeground : colors.messageIncomingForeground))
                .environment(\.openURL, OpenURLAction { url in
                    switch Self.linkTap(url.absoluteString, hostHandles: onLinkTap != nil) {
                    case .host(let raw):
                        onLinkTap?(raw)
                        return .handled
                    case .system(let safe):
                        return .systemAction(safe)
                    case .ignored:
                        return .handled
                    }
                })
        }
    }

    /// What a tap on a link inside the body does.
    enum LinkTap: Equatable {
        /// The host was given the raw URL.
        case host(String)
        /// No host handler: the platform opens this web address, which passed ``safeExternalURL(_:)``.
        case system(URL)
        /// No host handler and no web address: nothing opens. Message text is written by other people,
        /// so a `javascript:`, `data:` or `file:` link is never followed.
        case ignored
    }

    /// Where a tapped link goes: to the host when it takes links, else to the platform opener for a
    /// web address, and nowhere for any other scheme.
    static func linkTap(_ url: String, hostHandles: Bool) -> LinkTap {
        if hostHandles { return .host(url) }
        guard let safe = safeExternalURL(url), let parsed = URL(string: safe) else { return .ignored }
        return .system(parsed)
    }

    /// The clear run that keeps the meta's room after the last line; empty outside an inline meta.
    private var reserved: Text {
        guard let reservation else { return Text(verbatim: "") }
        return Text(verbatim: reservation.text).font(.system(size: reservation.size)).foregroundColor(.clear)
    }

    @ViewBuilder
    private func textContent(_ segments: [Segment], colors: FlareColors, fontSize: CGFloat) -> some View {
        let linkColor = isSelf ? (bodyForeground ?? colors.messageOutgoingForeground) : colors.primary
        let inlineEmoji = flareHasInlineEmoji(text)
        if !segments.contains(where: { $0.mention != nil }) {
            Self.plainText(text, linkColor: linkColor, fontSize: fontSize) + reserved
        } else if Self.drawsRoundedHighlight(segments, outgoing: isSelf) {
            if #available(iOS 18.0, macOS 15.0, *) {
                (Self.highlightedText(segments, colors: colors, fontSize: fontSize, linkColor: linkColor) + reserved)
                    .textRenderer(FlareMentionHighlightRenderer(fill: colors.bgSelected))
            } else if inlineEmoji {
                Self.runsText(segments, outgoing: isSelf, colors: colors, fontSize: fontSize,
                              linkColor: linkColor, flatHighlight: true) + reserved
            } else {
                Text(Self.attributed(segments, outgoing: isSelf, colors: colors, fontSize: fontSize,
                                     linkColor: linkColor, flatHighlight: true)) + reserved
            }
        } else if inlineEmoji {
            Self.runsText(segments, outgoing: isSelf, colors: colors, fontSize: fontSize,
                          linkColor: linkColor, flatHighlight: false) + reserved
        } else {
            Text(Self.attributed(segments, outgoing: isSelf, colors: colors, fontSize: fontSize,
                                 linkColor: linkColor, flatHighlight: false)) + reserved
        }
    }

    /// One run of the body: plain text (linkified when drawn) or a mention.
    struct Segment: Equatable {
        let text: String
        let mention: FlareTextMentionSpan?
    }

    /// Splits `text` at the mention spans that fit it: inside the text's UTF-16 range, on
    /// Unicode-scalar boundaries, each starting at or after the end of the one kept before it.
    /// Any other span is ignored and its text stays plain.
    static func segments(_ text: String, mentions: [FlareTextMentionSpan]) -> [Segment] {
        let scalars = text.unicodeScalars
        let units = text.utf16.count
        var result: [Segment] = []
        var cursor = text.startIndex
        var cursorOffset = 0
        func piece(_ range: Range<String.Index>) -> String {
            String(String.UnicodeScalarView(scalars[range]))
        }
        for span in mentions.sorted(by: { $0.start < $1.start }) {
            guard span.start >= cursorOffset, span.length > 0, span.length <= units - span.start else { continue }
            let from = String.Index(utf16Offset: span.start, in: text)
            let to = String.Index(utf16Offset: span.start + span.length, in: text)
            guard from.samePosition(in: scalars) != nil, to.samePosition(in: scalars) != nil else { continue }
            if from > cursor { result.append(Segment(text: piece(cursor..<from), mention: nil)) }
            result.append(Segment(text: piece(from..<to), mention: span))
            cursor = to
            cursorOffset = span.start + span.length
        }
        if cursor < text.endIndex { result.append(Segment(text: piece(cursor..<text.endIndex), mention: nil)) }
        return result
    }

    /// Whether the body sets a mention on the selected ground: incoming bubbles, for a mention of the
    /// reader or of everyone.
    static func drawsRoundedHighlight(_ segments: [Segment], outgoing: Bool) -> Bool {
        !outgoing && segments.contains { $0.mention?.highlighted == true }
    }

    /// A mention run's look: weight 500 in the primary text colour (incoming), or weight 600 in the
    /// bubble's own foreground (outgoing: no colour of its own).
    static func mentionRun(_ text: String, outgoing: Bool, colors: FlareColors, fontSize: CGFloat,
                           highlighted: Bool = false) -> AttributedString {
        var run = AttributedString(text)
        run.font = .system(size: fontSize, weight: outgoing || highlighted ? .semibold : .medium)
        if !outgoing { run.foregroundColor = colors.primaryText }
        return run
    }

    /// The body as one attributed string; `flatHighlight` sets a highlighted incoming mention's ground
    /// as a run background (the form Text draws before iOS 18 and macOS 15).
    static func attributed(_ segments: [Segment], outgoing: Bool, colors: FlareColors, fontSize: CGFloat,
                           linkColor: Color, flatHighlight: Bool) -> AttributedString {
        segments.reduce(into: AttributedString()) { result, segment in
            guard let mention = segment.mention else {
                result += linkified(segment.text, linkColor: linkColor)
                return
            }
            var run = mentionRun(segment.text, outgoing: outgoing, colors: colors, fontSize: fontSize,
                                 highlighted: mention.highlighted)
            if flatHighlight && !outgoing && mention.highlighted { run.backgroundColor = colors.bgSelected }
            result += run
        }
    }

    /// The body as Text runs, the highlighted mentions marked for ``FlareMentionHighlightRenderer``.
    @available(iOS 18.0, macOS 15.0, *)
    static func highlightedText(_ segments: [Segment], colors: FlareColors, fontSize: CGFloat, linkColor: Color) -> Text {
        segments.reduce(Text(verbatim: "")) { text, segment in
            guard let mention = segment.mention else {
                return text + plainText(segment.text, linkColor: linkColor, fontSize: fontSize)
            }
            let run = Text(mentionRun(segment.text, outgoing: false, colors: colors, fontSize: fontSize,
                                      highlighted: mention.highlighted))
            return text + (mention.highlighted ? run.customAttribute(FlareMentionHighlight()) : run)
        }
    }

    /// The body as Text runs on a system that cannot mark runs for a renderer: the same look as
    /// ``attributed(_:outgoing:colors:fontSize:linkColor:flatHighlight:)``, built by concatenation so the
    /// plain runs can carry inline emoji images (an AttributedString cannot).
    static func runsText(_ segments: [Segment], outgoing: Bool, colors: FlareColors, fontSize: CGFloat,
                         linkColor: Color, flatHighlight: Bool) -> Text {
        segments.reduce(Text(verbatim: "")) { text, segment in
            guard let mention = segment.mention else {
                return text + plainText(segment.text, linkColor: linkColor, fontSize: fontSize)
            }
            var run = mentionRun(segment.text, outgoing: outgoing, colors: colors, fontSize: fontSize,
                                 highlighted: mention.highlighted)
            if flatHighlight && !outgoing && mention.highlighted { run.backgroundColor = colors.bgSelected }
            return text + Text(run)
        }
    }

    /// One plain run drawn: the emoji-pack tokens the catalog knows become inline images at text size,
    /// everything around them stays linkified text.
    static func plainText(_ text: String, linkColor: Color, fontSize: CGFloat) -> Text {
        let runs = flareInlineEmojiRuns(text)
        guard runs.contains(where: { if case .emoji = $0 { return true }; return false }) else {
            return Text(linkified(text, linkColor: linkColor))
        }
        return runs.reduce(Text(verbatim: "")) { result, run in
            switch run {
            case .text(let plain):
                return result + Text(linkified(plain, linkColor: linkColor))
            case .emoji(let key):
                guard let image = flareInlineEmojiImage(key: key, side: fontSize * 1.2) else {
                    return result + Text(verbatim: "[\(key)]")
                }
                return result + Text(Image(flarePlatformImage: image))
            }
        }
    }
}

/// Marks a Text run as a highlighted mention.
@available(iOS 18.0, macOS 15.0, *)
struct FlareMentionHighlight: TextAttribute {}

/// Draws the selected ground behind highlighted mention runs — the small radius, 2pt past the run
/// on each side — then the text over it.
@available(iOS 18.0, macOS 15.0, *)
struct FlareMentionHighlightRenderer: TextRenderer {
    /// How far the ground reaches past the run on each side.
    static let padding: CGFloat = 2
    let fill: Color

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let ground = RoundedRectangle(cornerRadius: FlareSizes.radiusSm, style: .continuous)
        for line in layout {
            for run in line where run[FlareMentionHighlight.self] != nil {
                let bounds = run.typographicBounds.rect.insetBy(dx: -Self.padding, dy: 0)
                context.fill(ground.path(in: bounds), with: .color(fill))
            }
        }
        for line in layout { context.draw(line) }
    }
}

/// location — the static map over title / address. Spec: Message/LocationMessage (`LocationMessageView`).
///
/// Without `snapshotUrl`, and while it loads or when it fails, the card draws a map ground with a centre pin, never a
/// blank. Under it the place's lines (``FlareLocationFormat/cardLines(title:address:latitude:longitude:place:)``,
/// `cardLines`): never a blank line — without a title the address moves up, the coordinate stands in for what is
/// missing, and without any of them the card reads `locationCardPlace`.
///
/// A tap goes to `onOpen`. Without it the card opens Apple Maps at the point (``FlareLocationFormat/appleLink``, the
/// `apple` column of `spec/location-vectors.json`); a card with no valid coordinate and no `onOpen` has no tap.
/// `provider` is the app's map service; the web kit opens its map, SwiftUI always opens Apple Maps. With osm the
/// static map carries OpenStreetMap's credit (`locationOsmAttribution`) in its bottom-right corner once it shows.
public struct LocationMessageView: View {
    private let title: String
    private let address: String
    private let latitude: Double?
    private let longitude: Double?
    private let snapshotUrl: String?
    private let provider: FlareLocationProvider
    private let onOpen: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    @Environment(\.flareStrings) private var strings
    @Environment(\.openURL) private var openURL
    @Environment(\.flareInMessageCardShell) private var inCardShell

    /// The card's width and its map's height (`cardMap`).
    static let width = CGFloat(FlareLocationFormat.cardMapWidth)
    static let mapHeight = CGFloat(FlareLocationFormat.cardMapHeight)

    public init(title: String, address: String = "", latitude: Double? = nil, longitude: Double? = nil,
                snapshotUrl: String? = nil, provider: FlareLocationProvider = .osm, onOpen: (() -> Void)? = nil) {
        self.title = title; self.address = address; self.latitude = latitude; self.longitude = longitude
        self.snapshotUrl = snapshotUrl; self.provider = provider; self.onOpen = onOpen
    }

    /// The link a tap opens when the host takes none: Apple Maps at the point, nil without a valid coordinate.
    static func defaultLink(latitude: Double?, longitude: Double?, title: String) -> URL? {
        guard let latitude, let longitude,
              let link = FlareLocationFormat.appleLink(latitude: latitude, longitude: longitude, title: title)
        else { return nil }
        return URL(string: link)
    }


    private var tap: (() -> Void)? {
        if let onOpen { return onOpen }
        guard let url = Self.defaultLink(latitude: latitude, longitude: longitude, title: title) else { return nil }
        return { openURL(url) }
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let lines = FlareLocationFormat.cardLines(title: title, address: address, latitude: latitude,
                                                  longitude: longitude, place: strings.locationCardPlace)
        let card = VStack(spacing: 0) {
            FlareMapSnapshot(url: snapshotUrl, attribution: FlareMapSnapshot.attribution(provider, strings))
                .frame(height: Self.mapHeight).frame(maxWidth: .infinity).clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                Text(lines.primary).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .medium))
                    .foregroundColor(bodyForeground ?? colors.textPrimary).lineLimit(2)
                if let secondary = lines.secondary {
                    Text(secondary).font(.system(size: FlareSizes.fontSizeXs * textScale))
                        .foregroundColor(bodyForeground ?? colors.textTertiary).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingSm)
        }
        // In the kit card shell the card takes the shell's width; on its own it keeps its width.
        .frame(width: inCardShell ? nil : Self.width)
        .frame(maxWidth: inCardShell ? .infinity : nil)
        .contentShape(Rectangle())
        if let tap {
            Button(action: tap) { card }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(lines.secondary.map { "\(lines.primary), \($0)" } ?? lines.primary)
                .accessibilityHint(strings.locationOpenInMaps)
        } else {
            card.accessibilityElement(children: .combine)
        }
    }
}

/// The map ground a location draws without a map image: a wash of the brand over the tertiary ground, a few streets
/// and, unless `pin` is off, the kit's location pin at the centre.
struct FlareMapPlaceholder: View {
    var pin: Bool = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        ZStack {
            colors.bgTertiary.overlay(colors.primary.opacity(0.08))
            FlareMapStreets().stroke(colors.borderPrimary, lineWidth: 1.5)
            if pin {
                FlareIconImage(name: "location", size: FlareSizes.iconSizeLg, weight: .semibold)
                    .foregroundColor(colors.primaryText)
                    // The pin's tip, not its middle, marks the point.
                    .offset(y: -FlareSizes.iconSizeLg / 2)
            }
        }
    }
}

/// A few streets across the map ground, laid out as fractions of the frame so every size draws the same plan.
struct FlareMapStreets: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
        for (from, to) in [((0.0, 0.32), (1.0, 0.22)), ((0.0, 0.74), (1.0, 0.82)), ((0.22, 0.0), (0.3, 1.0)),
                           ((0.7, 0.0), (0.62, 1.0)), ((0.0, 1.0), (0.46, 0.0))] {
            path.move(to: point(from.0, from.1))
            path.addLine(to: point(to.0, to.1))
        }
        return path
    }
}

/// A personal card can open its profile when it names a user. Group cards are read-only.
/// Pass only display-safe text in `subtitle`. The timeline uses the host's `sourceLabel`.
public struct ContactMessageView: View {
    private let card: FlareCardContent
    private let onOpen: (() -> Void)?

    public init(name: String, subtitle: String? = nil, avatarUrl: String? = nil, userId: String? = nil,
                kind: FlareCardContent.Kind = .personal, onOpen: ((String) -> Void)? = nil) {
        let card = FlareCardContent(title: name, subtitle: subtitle, imageURL: avatarUrl, sourceLabel: subtitle,
                                    userId: userId, kind: kind)
        self.init(card: card, onOpen: MessageContentView.cardOpener(card, onCardOpen: onOpen, onMediaAction: nil))
    }

    init(card: FlareCardContent, onOpen: (() -> Void)?) {
        self.card = card
        self.onOpen = onOpen
    }

    public var body: some View {
        ContactCardBody(card: card, interactive: onOpen != nil).flareMessageTap(onOpen)
    }
}

/// link card — thumbnail + title + optional description + domain; emits `onOpen`.
public struct LinkCardMessageView: View {
    private let title: String
    private let domain: String
    private let thumb: String?
    private let description: String?
    private let onOpen: (() -> Void)?
    private let icon: AnyView?
    private let descriptionMaxLines: Int?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    public init(title: String, domain: String = "", thumb: String? = nil,
                description: String? = nil, onOpen: (() -> Void)? = nil,
                icon: AnyView? = nil, descriptionMaxLines: Int? = 2) {
        self.title = title; self.domain = domain; self.thumb = thumb
        self.description = description; self.onOpen = onOpen
        self.icon = icon; self.descriptionMaxLines = descriptionMaxLines
    }
    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacing2sm) {
            if let icon { icon } else { NetImage(url: thumb) {
                colors.bgTertiary.overlay(
                    Image(systemName: "photo").font(.system(size: 22 * textScale)).foregroundColor(bodyForeground ?? colors.textTertiary))
            }
            .frame(width: 48, height: 48).clipped()
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous)) }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .medium)).foregroundColor(bodyForeground ?? colors.textPrimary).lineLimit(2)
                if let d = description, !d.isEmpty {
                    Text(d).font(.system(size: 12 * textScale)).foregroundColor(bodyForeground ?? colors.textSecondary).lineLimit(descriptionMaxLines)
                }
                if !domain.isEmpty { HStack(spacing: 3) {
                    Image(systemName: "link").font(.system(size: 12 * textScale)).foregroundColor(bodyForeground ?? colors.textTertiary)
                    Text(domain).font(.system(size: 11 * textScale)).foregroundColor(bodyForeground ?? colors.textTertiary).lineLimit(1)
                } }
            }
        }
        .padding(.horizontal, FlareSizes.spacing2sm).padding(.vertical, 8)
        .frame(maxWidth: 300, alignment: .leading)
        .flareMessageTap(onOpen)
    }
}

/// A vote option for ``VoteMessageView``.
public struct FlareVoteOption: Sendable {
    public let text: String
    public let pct: Int?
    public init(_ text: String, _ pct: Int? = nil) {
        self.text = text
        self.pct = pct
    }
}

/// vote — title over option rows with proportional bars; emits `onSelect`.
public struct VoteMessageView: View {
    private let title: String
    private let options: [FlareVoteOption]
    private let total: String?
    private let onSelect: ((FlareVoteOption, Int) -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    public init(title: String, options: [FlareVoteOption] = [], total: String? = nil,
                onSelect: ((FlareVoteOption, Int) -> Void)? = nil) {
        self.title = title; self.options = options; self.total = total; self.onSelect = onSelect
    }
    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "chart.bar").font(.system(size: 16 * textScale)).foregroundColor(bodyForeground ?? colors.textPrimary)
                Text(title).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold)).foregroundColor(bodyForeground ?? colors.textPrimary)
            }
            ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                ZStack(alignment: .leading) {
                    (bodyForeground ?? colors.textPrimary).opacity(0.08)
                    if let pct = o.pct { GeometryReader { geo in
                        colors.primary.opacity(0.16)
                            .frame(width: geo.size.width * CGFloat(min(max(pct, 0), 100)) / 100)
                    } }
                    HStack {
                        Text(o.text).font(.system(size: 13 * textScale)).foregroundColor(bodyForeground ?? colors.textPrimary)
                        Spacer()
                        if let pct = o.pct { Text("\(pct)%").font(.system(size: 12 * textScale)).foregroundColor(bodyForeground ?? colors.textSecondary) }
                    }.padding(.horizontal, FlareSizes.spacing2sm)
                }
                .frame(minHeight: FlareSizes.touchTarget)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .flareMessageTap(onSelect == nil ? nil : { onSelect?(o, i) })
            }
            if let t = total, !t.isEmpty {
                Text(t).font(.system(size: 11 * textScale)).foregroundColor(bodyForeground ?? colors.textTertiary)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, FlareSizes.spacing2sm)
        .frame(maxWidth: 300, alignment: .leading)
    }
}

/// task — checkbox + title (struck through when done) + meta; emits `onToggle`.
public struct TaskMessageView: View {
    private let title: String
    private let meta: String?
    private let done: Bool
    private let onToggle: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    public init(title: String, meta: String? = nil, done: Bool = false, onToggle: (() -> Void)? = nil) {
        self.title = title; self.meta = meta; self.done = done; self.onToggle = onToggle
    }
    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacing2sm) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(done ? colors.primary : Color.clear)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(done ? colors.primary : colors.borderPrimary, lineWidth: 1.5)
                if done { Image(systemName: "checkmark").font(.system(size: 11 * textScale, weight: .bold)).foregroundColor(.white) }
            }.frame(width: 20, height: 20).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .medium))
                    .foregroundColor(bodyForeground ?? (done ? colors.textTertiary : colors.textPrimary))
                    .strikethrough(done)
                if let m = meta, !m.isEmpty {
                    Text(m).font(.system(size: 11 * textScale)).foregroundColor(bodyForeground ?? colors.textTertiary)
                }
            }
        }
        .frame(maxWidth: 300, alignment: .leading)
        .flareMessageTap(onToggle)
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}

/// sticker — a bare, larger glyph (no bubble); emits `onTap`.
public struct StickerMessageView: View {
    private let emoji: String
    private let url: String?
    private let packageId: String?
    private let stickerId: String?
    private let width: Int?
    private let height: Int?
    private let onTap: (() -> Void)?
    public init(emoji: String = "🐱", url: String? = nil, packageId: String? = nil,
                stickerId: String? = nil, width: Int? = nil, height: Int? = nil,
                onTap: (() -> Void)? = nil) {
        self.emoji = emoji; self.url = url; self.packageId = packageId
        self.stickerId = stickerId; self.width = width; self.height = height; self.onTap = onTap
    }
    public var body: some View {
        Group {
            if !(url ?? "").isEmpty || !(stickerId ?? "").isEmpty {
                FlareStickerPackMessage(stickerId: stickerId ?? "", packageId: packageId,
                    url: url, width: width, height: height)
            } else {
                EmojiMessageView(emoji: emoji)
            }
        }.flareMessageTap(onTap)
    }
}

/// emoji — a bare, large emoji (no bubble); emits `onTap`.
public struct EmojiMessageView: View {
    private let emoji: String
    private let onTap: (() -> Void)?
    public init(emoji: String = "🎉", onTap: (() -> Void)? = nil) { self.emoji = emoji; self.onTap = onTap }
    public var body: some View { FlareEmojiPackMessage(emoji: emoji).flareMessageTap(onTap) }
}

/// notification / system — a centered pill.
/// A picture, a video or a voice message with no address to load (the host passes it as ``FlareGenericContent``
/// under its wire type): still that kind of message — its icon and the kit's words for why it is not there, on
/// the media's tertiary ground — never "unsupported". Nothing to tap, since there is nothing to retry from here;
/// VoiceOver reads the same line.
struct MediaUnavailableView: View {
    /// The words and the icon for `wireType`, or nil for a type that is not a picture, a video or a voice message.
    static func line(_ wireType: String, strings: FlareStrings) -> (icon: String, text: String)? {
        switch wireType {
        case "image": return ("image", strings.mediaUnavailableImage)
        case "video": return ("video", strings.mediaUnavailableVideo)
        case "audio", "voice": return ("mic", strings.mediaUnavailableAudio)
        default: return nil
        }
    }

    let icon: String
    let text: String
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacingXs) {
            IconView(icon, size: FlareSizes.iconSizeSm * textScale, color: colors.textTertiary)
            Text(text).font(.system(size: FlareSizes.fontSizeSm * textScale)).foregroundColor(colors.textTertiary)
        }
        .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingSm)
        .background(colors.bgTertiary)
        .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

public struct SystemMessageView: View {
    private let text: String
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareMessageBodyForeground) private var bodyForeground
    public init(text: String) { self.text = text }
    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let role = FlareTextRoles.caption
        Text(text).font(.system(size: role.fontSize * textScale))
            .foregroundColor(bodyForeground ?? colors.messageMetaForeground)
            .frame(minHeight: role.fontSize * role.lineHeight * textScale)
            .multilineTextAlignment(.center)
    }
}
