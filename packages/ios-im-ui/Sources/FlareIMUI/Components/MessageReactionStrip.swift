import SwiftUI

/// The six quick reactions, shared by touch and pointer. The row scrolls
/// horizontally only when equal slots would make a target too small.
struct MessageReactionStrip: View {
    enum Presentation { case sheet, pointer }
    let reactions: [String]
    let selectedReactions: Set<String>
    let onReact: (String) -> Void
    let presentation: Presentation
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings

    private var spacing: CGFloat { presentation == .sheet ? FlareSizes.spacing3xs : 0 }
    private var height: CGFloat {
        presentation == .sheet ? FlareSizes.touchTargetMin : FlareSizes.componentMessageReactionHitHeight
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        GeometryReader { geometry in
            let slot = self.slot(available: geometry.size.width)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing) {
                    ForEach(reactions, id: \.self) { reaction in
                        button(reaction, colors: colors, width: slot.buttonWidth)
                            .frame(width: slot.width)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(strings.messageActionReactions)
    }

    /// Distribute spare room evenly around the keys once they reach their maximum width.
    func slot(available: CGFloat) -> (width: CGFloat, buttonWidth: CGFloat) {
        let count = CGFloat(max(1, reactions.count))
        let width = max(FlareSizes.touchTargetMin, (available - (count - 1) * spacing) / count)
        return (width, min(58, width))
    }

    private func button(_ reaction: String, colors: FlareColors, width: CGFloat) -> some View {
        let selected = selectedReactions.contains(reaction)
        return Button { onReact(reaction) } label: {
            Text(reaction)
                .font(.system(size: FlareSizes.componentMessageReactionSize))
                .frame(width: width, height: height)
                .background {
                    if selected { RoundedRectangle(cornerRadius: FlareSizes.radiusXl).fill(colors.bgSelected) }
                }
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: FlareSizes.radiusXl, style: .continuous)
                            .strokeBorder(colors.borderSelected, lineWidth: FlareSizes.componentFocusRingWidth)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: FlareSizes.radiusXl))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(reaction)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
