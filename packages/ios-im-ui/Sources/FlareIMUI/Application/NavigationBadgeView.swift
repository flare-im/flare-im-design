import SwiftUI

/// A host-supplied badge. Its host owns positioning and decides when to show the badge.
public struct NavigationBadgeView: View {
    private let badge: FlareApplicationNavigationBadge
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(badge: FlareApplicationNavigationBadge) {
        self.badge = badge
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if badge.kind == .dot {
            Circle().fill(colors.error)
                .frame(width: FlareSizes.spacingSm, height: FlareSizes.spacingSm)
        } else {
            Text(badge.kind == .mention ? (badge.label ?? "@") : flareCountBadgeText(count: badge.count, more: badge.more))
                .font(.system(size: FlareSizes.fontSizeXs))
                .foregroundColor(.white)
                .padding(.horizontal, FlareSizes.spacingXs)
                .frame(minWidth: FlareSizes.spacingSm, minHeight: FlareSizes.spacingSm)
                .background(Capsule().fill(colors.error))
                .fixedSize()
        }
    }
}
