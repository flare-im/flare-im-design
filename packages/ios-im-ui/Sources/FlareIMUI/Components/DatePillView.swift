import SwiftUI

// MARK: - DatePill

/// Centered date label. Only the floating label requires its own surface over content.
public struct DatePillView: View {
    private let label: String
    private let floating: Bool
    /// The pill's words follow Dynamic Type.
    @ScaledMetric(relativeTo: .caption) private var textSize: CGFloat = 12
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(label: String, floating: Bool = false) {
        self.label = label; self.floating = floating
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Text(label)
            .font(.system(size: textSize))
            .foregroundColor(colors.textSecondary)
            .frame(minHeight: 18)
            .padding(.horizontal, FlareSizes.spacing2sm)
            .background {
                if floating {
                    Capsule().fill(colors.bgPrimary.opacity(0.9))
                        .overlay(Capsule().stroke(colors.borderPrimary, lineWidth: 1))
                }
            }
            .frame(maxWidth: .infinity)
    }
}
