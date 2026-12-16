import SwiftUI

/// image group — an album: square tiles laid out by the shared rule (`spec/image-group-layout-vectors.json`), the
/// last drawn tile covered with `+N` when the album holds more images than tiles, and the album's `description`
/// under them. A tile draws its thumbnail, a local copy first (``flarePictureSource(_:preferThumbnail:)``), decoded at
/// the tile's size, and the core's placeholder picture until it has loaded.
///
/// Presentational: a tile calls `onOpen` with its image's index — the covered tile opens its own image — and the
/// host decides what opens (one image, or the conversation's gallery). Every tile is a button named with its
/// position in the album; without `onOpen` the tiles are pictures only.
public struct ImageGroupMessageView: View {
    private let images: [FlareImageContent]
    private let description: String
    private let isSelf: Bool
    private let width: CGFloat
    private let onOpen: ((Int) -> Void)?
    @Environment(\.messageAlbumMenu) private var menu
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.displayScale) private var displayScale

    public init(images: [FlareImageContent], description: String = "", isSelf: Bool = false, width: CGFloat = 240,
                onOpen: ((Int) -> Void)? = nil) {
        self.images = images; self.description = description; self.isSelf = isSelf; self.width = width
        self.onOpen = onOpen
    }

    public var body: some View {
        let layout = FlareImageGroupLayout.forCount(images.count)
        if layout.visible > 0 {
            let colors = FlareColors.of(scheme, brand: flareBrandTheme)
            let gap = FlareSizes.spacingXs
            let side = (width - gap * CGFloat(layout.columns - 1)) / CGFloat(layout.columns)
            let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
            VStack(alignment: .leading, spacing: FlareSizes.spacing2xs) {
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(Array(stride(from: 0, to: layout.visible, by: layout.columns)), id: \.self) { start in
                        HStack(spacing: gap) {
                            ForEach(start..<min(start + layout.columns, layout.visible), id: \.self) { index in
                                tile(index, side: side, layout: layout, colors: colors)
                            }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: FlareSizes.radiusLg, style: .continuous))
                if !text.isEmpty {
                    Text(text)
                        .font(.system(size: FlareSizes.fontSizeMd))
                        .foregroundColor(isSelf ? colors.messageOutgoingForeground : colors.messageIncomingForeground)
                }
            }
            .frame(width: width, alignment: .leading)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(strings.messageImageGroupLabel(images.count))
        }
    }

    /// The name VoiceOver reads for the tile at `index`.
    static func label(_ index: Int, count: Int, layout: FlareImageGroupLayout, strings: FlareStrings) -> String {
        layout.covers(index)
            ? strings.messageImageGroupItemMore(index + 1, count, layout.more)
            : strings.messageImageGroupItem(index + 1, count)
    }

    @ViewBuilder
    private func tile(_ index: Int, side: CGFloat, layout: FlareImageGroupLayout, colors: FlareColors) -> some View {
        let source = flarePictureSource(images[index])
        let picture = ZStack {
            FlarePicture(url: flarePictureURL(source.src, local: source.local),
                         size: .cover(CGSize(width: side, height: side), scale: displayScale)) { phase in
                if case let .success(image) = phase {
                    return AnyView(Image(decorative: image, scale: 1).resizable().scaledToFill())
                }
                return AnyView(FlarePicturePlaceholder(dataUrl: images[index].placeholderDataUrl) {
                    colors.bgTertiary.overlay(IconView("image", color: colors.textTertiary))
                })
            }
            .frame(width: side, height: side)
            .clipped()
            if layout.covers(index) {
                Color.black.opacity(0.45)
                Text(verbatim: "+\(layout.more)")
                    .font(.system(size: FlareSizes.fontSize2xl, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) { if images[index].animated { AnimatedImageBadge() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AnimatedImageBadge.label(Self.label(index, count: images.count, layout: layout, strings: strings),
                                                     animated: images[index].animated, strings: strings))
        if let onOpen {
            Button { onOpen(index) } label: { picture }
                .buttonStyle(.plain)
                .modifier(AlbumTileMenu(index: index, label: strings.messageActionSheetLabel, open: menu))
        } else {
            picture
        }
    }
}

private struct AlbumTileMenu: ViewModifier {
    let index: Int
    let label: String
    let open: ((Int) -> Void)?

    func body(content: Content) -> some View {
        if let open {
            content
                .anchorPreference(key: MessageAlbumTiles.self, value: .bounds) { [index: $0] }
                .highPriorityGesture(LongPressGesture().onEnded { _ in open(index) })
                .accessibilityAction(named: Text(label)) { open(index) }
        } else {
            content
        }
    }
}
