import SwiftUI

/// The fixed label immediately before the first unread message.
public struct UnreadDividerView: View {
    @ScaledMetric(relativeTo: .footnote) private var labelSize: CGFloat = 13
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    public init() {}

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let rule = Rectangle().fill(colors.primary.opacity(0.4)).frame(width: 44, height: 1)
        HStack(spacing: 10) {
            rule
            Text(strings.unreadDivider).font(.system(size: labelSize)).foregroundColor(colors.primaryText)
            rule
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
    }
}
