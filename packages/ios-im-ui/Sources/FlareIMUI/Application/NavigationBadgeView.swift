import SwiftUI

/// A host-supplied badge. Its host owns positioning and decides when to show the badge.
public struct NavigationBadgeView: View {
    private let badge: FlareApplicationNavigationBadge
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    private let surround: Color?

    public init(badge: FlareApplicationNavigationBadge, surround: Color? = nil) {
        self.surround = surround
        self.badge = badge
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if badge.kind == .dot {
            Circle().fill(colors.error)
                .frame(width: FlareSizes.spacingSm, height: FlareSizes.spacingSm)
        } else {
            Text(badge.kind == .mention ? (badge.label ?? "@") : flareCountBadgeText(count: badge.count, more: badge.more))
                .font(.system(size: surround == nil ? FlareSizes.fontSizeSm : FlareSizes.fontSizeXs, weight: .semibold))
                .monospacedDigit()
                .foregroundColor(.white)
                .padding(.horizontal, surround == nil ? 5 : 6)
                .frame(minWidth: surround == nil ? 18 : 20, minHeight: surround == nil ? 18 : 20)
                .background(Capsule().fill(colors.error))
                .overlay(Capsule().strokeBorder(surround ?? .clear, lineWidth: 2))
                .fixedSize()
        }
    }
}
