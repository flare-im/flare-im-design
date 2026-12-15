import SwiftUI

/// The thumbnail carries its own accessible label. The visual tag is decorative.
struct AnimatedImageBadge: View {
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    static func label(_ label: String, animated: Bool, strings: FlareStrings) -> String {
        animated ? [label, strings.imageAnimated].filter { !$0.isEmpty }.joined(separator: "\n") : label
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        Text(strings.imageAnimated)
            .font(.system(size: FlareSizes.fontSizeXs))
            .foregroundColor(colors.mediaOnStage)
            .padding(.horizontal, FlareSizes.spacing2xs)
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusSm).fill(colors.mediaStage))
            .padding(FlareSizes.spacing2xs)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
