import SwiftUI

/// The six quick reactions, shared by touch and pointer. The row scrolls
/// horizontally only when equal slots would make a target too small.
struct MessageReactionStrip: View {
    let reactions: [String]
    let selectedReactions: Set<String>
    let onReact: (String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        GeometryReader { geometry in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: .zero) {
                    ForEach(reactions, id: \.self) { reaction in
                        button(reaction, colors: colors, width: slotWidth(available: geometry.size.width))
                    }
                }
            }
        }
        .frame(height: FlareSizes.componentMessageReactionHitHeight)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(strings.messageActionReactions)
    }

    func slotWidth(available: CGFloat) -> CGFloat {
        max(FlareSizes.touchTargetMin, available / CGFloat(max(1, reactions.count)))
    }

    private func button(_ reaction: String, colors: FlareColors, width: CGFloat) -> some View {
        let selected = selectedReactions.contains(reaction)
        return Button { onReact(reaction) } label: {
            Text(reaction)
                .font(.system(size: FlareSizes.componentMessageReactionSize))
                .frame(width: FlareSizes.touchTargetMin, height: FlareSizes.componentMessageReactionHitHeight)
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous)
                            .strokeBorder(colors.borderSelected, lineWidth: FlareSizes.componentFocusRingWidth)
                    }
                }
                .frame(width: width)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(reaction)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
