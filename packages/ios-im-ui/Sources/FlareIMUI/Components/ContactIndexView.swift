import SwiftUI

/// Fit whole touch targets in the directory column. A short column shows a
/// sample including both ends, while sliding and VoiceOver keep every letter.
struct ContactIndexLayout {
    let letters: [String]
    let visible: [String]
    let extent: CGFloat

    static func extent(for fontSize: CGFloat) -> CGFloat {
        max(FlareSizes.touchTargetMin, fontSize * FlareSizes.lineHeightNormal)
    }

    init(letters: [String], height: CGFloat, extent: CGFloat) {
        self.letters = letters
        self.extent = extent
        guard height > 0, CGFloat(letters.count) * extent > height else {
            visible = letters
            return
        }
        let slots = max(1, Int(height / extent))
        visible = (0..<slots).map { slot in
            letters[Int((CGFloat(slot * (letters.count - 1)) / CGFloat(max(1, slots - 1))).rounded())]
        }
    }

    /// Map the centres of the first and last keys to the endpoints. Dragging
    /// past the edge stays at that endpoint.
    func letter(at y: CGFloat) -> String? {
        guard !letters.isEmpty else { return nil }
        let fraction = visible.count == 1
            ? y / extent
            : (y - extent / 2) / (CGFloat(visible.count - 1) * extent)
        return letters[Int((max(0, min(1, fraction)) * CGFloat(letters.count - 1)).rounded())]
    }
}

/// Precise clicks can distinguish a chevron from the letter beside it. Touch and
/// assistive activation use the full key. Only the stack of letters takes drags.
private struct ContactIndexTarget: Shape {
    let width: CGFloat

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, width)
        return Path(CGRect(x: rect.maxX - side, y: rect.minY, width: side, height: rect.height))
    }
}

/// Draw letters in the row's trailing inset while keeping each jump target at full size.
struct ContactIndexView: View {
    let letters: [String]
    let onJump: (String) -> Void
    @ScaledMetric(relativeTo: .caption2) private var fontSize = FlareSizes.fontSize2xs
    @GestureState private var sliding: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareAppStrings) private var copy

    private var extent: CGFloat { ContactIndexLayout.extent(for: fontSize) }
    private var hitWidth: CGFloat {
        #if os(macOS)
        return FlareSizes.controlPadXMd
        #else
        return extent
        #endif
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        GeometryReader { proxy in
            let layout = ContactIndexLayout(letters: letters, height: proxy.size.height, extent: extent)
            keys(layout.visible, colors: colors, hitWidth: hitWidth)
                .contentShape(ContactIndexTarget(width: hitWidth))
                .highPriorityGesture(DragGesture().updating($sliding) { drag, letter, _ in
                    letter = layout.letter(at: drag.location.y)
                })
                .onChange(of: sliding) { letter in
                    if let letter { onJump(letter) }
                }
                .overlay {
                    if let sliding {
                        Text(sliding)
                            .font(.system(size: fontSize, weight: .bold))
                            .foregroundColor(colors.textSecondary)
                            .fixedSize()
                            .frame(minWidth: extent, minHeight: extent)
                            .background(colors.bgSecondary, in: Circle())
                            .offset(x: -extent)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityRepresentation { keys(layout.letters, colors: colors, hitWidth: extent) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(strings.contactIndex)
                .frame(maxHeight: .infinity)
        }
        .frame(width: extent)
    }

    private func keys(_ labels: [String], colors: FlareColors, hitWidth: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(labels, id: \.self) { letter in
                Button { onJump(letter) } label: {
                    Text(letter)
                        .font(.system(size: fontSize, weight: .semibold))
                        .foregroundColor(colors.textSecondary)
                        .fixedSize()
                        .frame(width: FlareSizes.controlPadXMd)
                        .frame(minWidth: extent, minHeight: extent, alignment: .trailing)
                        .contentShape(ContactIndexTarget(width: hitWidth))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(copy.contactsIndexLetter(letter: letter))
            }
        }
    }
}
