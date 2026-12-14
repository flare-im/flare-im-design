import SwiftUI

// MARK: - Skeleton

/// Skeleton placeholder — shimmering loading blocks for common layouts.
/// Spec: General/Skeleton (`SkeletonView`).
/// `card`, `list` and `form` are the plugin page skeletons (R8): an overview card over list rows, records rows, form
/// fields.
/// `tile` stands in for one composer panel tile (a square over a label bar) while plugin items load.
public enum SkeletonVariant: Sendable { case conversation, message, profile, text, card, list, form, tile }

public struct SkeletonView: View {
    private let variant: SkeletonVariant
    private let rows: Int
    private let still: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @State private var animating = false

    public init(variant: SkeletonVariant = .conversation, rows: Int = 4, still: Bool = false) {
        self.variant = variant; self.rows = rows; self.still = still
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Group {
            switch variant {
            case .conversation: conversation(colors)
            case .message: message(colors)
            case .profile: profile(colors)
            case .text: text(colors)
            case .card: card(colors)
            case .list: list(colors)
            case .form: form(colors)
            case .tile: tile(colors)
            }
        }
        .onAppear { if !still { animating = true } }
    }

    private func block(_ colors: FlareColors, width: CGFloat? = nil, height: CGFloat, radius: CGFloat = 6) -> some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(colors.bgSecondary)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .overlay(shimmer(radius: radius))
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }

    /// A line sized as a fraction of the available width (Android / Flutter
    /// parity — fixed pixel widths don't scale across screen sizes).
    private func line(_ colors: FlareColors, fraction: CGFloat, height: CGFloat, radius: CGFloat = 6) -> some View {
        GeometryReader { geo in
            block(colors, width: geo.size.width * fraction, height: height, radius: radius)
        }
        .frame(height: height)
    }

    @ViewBuilder
    private func shimmer(radius: CGFloat) -> some View {
        if still {
            EmptyView()
        } else {
            GeometryReader { geo in
                LinearGradient(colors: [.clear, Color.white.opacity(0.18), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.6)
                    .offset(x: animating ? geo.size.width : -geo.size.width * 0.6)
                    .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: false), value: animating)
            }
        }
    }

    private func circle(_ colors: FlareColors, _ size: CGFloat) -> some View {
        Circle().fill(colors.bgSecondary).frame(width: size, height: size)
            .overlay(shimmer(radius: size / 2)).clipShape(Circle())
    }

    @Environment(\.flareCompactOverlays) private var phone

    private func conversation(_ colors: FlareColors) -> some View {
        let titles: [CGFloat] = [0.44, 0.27, 0.32, 0.40]
        let previews: [CGFloat] = [0.64, 0.72, 0.47]
        let diameter = phone ? FlareSizes.componentConversationAvatarMobileSize : FlareSizes.avatarSize
        return VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { index in
                HStack(spacing: phone ? 14 : 11) {
                    Circle().fill(colors.bgTertiary).frame(width: diameter, height: diameter)
                        .overlay(shimmer(radius: diameter / 2)).clipShape(Circle())
                    GeometryReader { geo in
                        VStack(alignment: .leading, spacing: 11) {
                            RoundedRectangle(cornerRadius: 5).fill(colors.bgTertiary)
                                .frame(width: geo.size.width * titles[index % titles.count], height: 12)
                                .overlay(shimmer(radius: 5)).clipped()
                            RoundedRectangle(cornerRadius: 5).fill(colors.bgTertiary)
                                .frame(width: geo.size.width * previews[index % previews.count], height: 10)
                                .overlay(shimmer(radius: 5)).clipped()
                        }
                    }
                    .frame(height: 33)
                }
                .frame(height: phone ? FlareSizes.conversationRowMobileHeight : FlareSizes.conversationRowDesktopHeight)
            }
        }
        .padding(.horizontal, phone ? 16 : 14)
    }

    private func message(_ colors: FlareColors) -> some View {
        VStack(spacing: 16) {
            ForEach(0..<rows, id: \.self) { i in
                let isSelf = i % 2 == 1
                let fractions: [CGFloat] = [0.6, 0.45, 0.7, 0.5, 0.65]
                let fraction = fractions[i % fractions.count]
                GeometryReader { geo in
                    HStack(alignment: .bottom, spacing: FlareSizes.spacingSm) {
                        if isSelf { Spacer(minLength: 0) }
                        if !isSelf { circle(colors, 32) }
                        block(colors, width: geo.size.width * fraction, height: 40, radius: FlareSizes.radiusLg)
                        if !isSelf { Spacer(minLength: 0) }
                    }
                }
                .frame(height: 40)
            }
        }
        .padding(FlareSizes.spacingLg)
    }

    private func profile(_ colors: FlareColors) -> some View {
        VStack(spacing: 12) {
            circle(colors, 72)
            centeredLine(colors, fraction: 0.4, height: 15)
            centeredLine(colors, fraction: 0.6, height: 11)
        }
        .frame(maxWidth: .infinity)
        .padding(FlareSizes.spacingLg)
    }

    private func centeredLine(_ colors: FlareColors, fraction: CGFloat, height: CGFloat) -> some View {
        GeometryReader { geo in
            block(colors, width: geo.size.width * fraction, height: height)
                .frame(maxWidth: .infinity)
        }
        .frame(height: height)
    }

    /// An overview card 160 high, then `rows` list rows.
    private func card(_ colors: FlareColors) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingLg) {
            block(colors, height: FlareSizes.componentSkeletonCardHeight, radius: FlareSizes.radiusCard)
            list(colors).padding(-FlareSizes.spacingLg)
        }
        .padding(FlareSizes.spacingLg)
    }

    /// `rows` record rows: a 36 circle, two lines, an amount.
    private func list(_ colors: FlareColors) -> some View {
        VStack(spacing: FlareSizes.spacingLg) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: FlareSizes.spacingMd) {
                    circle(colors, 36)
                    VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                        line(colors, fraction: 0.5, height: 12)
                        line(colors, fraction: 0.3, height: 10)
                    }
                    block(colors, width: 56, height: 14)
                }
            }
        }
        .padding(FlareSizes.spacingLg)
    }

    /// `rows` fields: a label line over a control-high box.
    private func form(_ colors: FlareColors) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingLg) {
            ForEach(0..<rows, id: \.self) { _ in
                VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                    line(colors, fraction: 0.25, height: 11)
                    block(colors, height: FlareSizes.controlHeightLg, radius: FlareSizes.radiusLg)
                }
            }
        }
        .padding(FlareSizes.spacingLg)
    }

    /// One composer panel tile: the action square and a label bar under it.
    private func tile(_ colors: FlareColors) -> some View {
        VStack(spacing: FlareSizes.spacingXs) {
            block(colors, width: FlareSizes.componentComposerActionWidth, height: FlareSizes.componentComposerActionWidth,
                  radius: FlareSizes.radiusMd)
            block(colors, width: FlareSizes.componentComposerActionWidth * 0.7, height: FlareSizes.fontSizeXs)
        }
    }

    private func text(_ colors: FlareColors) -> some View {
        let fractions: [CGFloat] = [0.9, 0.75, 0.85, 0.6, 0.8]
        return VStack(alignment: .leading, spacing: FlareSizes.spacing2sm) {
            ForEach(0..<rows, id: \.self) { i in
                line(colors, fraction: fractions[i % fractions.count], height: 11)
            }
        }
        .padding(FlareSizes.spacingLg)
    }
}

/// Placeholders for the search entry and tabs during the first read.
public struct ConversationLoadingHeader: View {
    @Environment(\.flareCompactOverlays) private var phone
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init() {}
    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        VStack(spacing: 0) {
            if phone {
                RoundedRectangle(cornerRadius: 11).fill(colors.bgTertiary).frame(height: 40)
                    .padding(.horizontal, 16).padding(.top, 2)
            }
            HStack(spacing: 20) {
                ForEach(0..<3) { index in
                    RoundedRectangle(cornerRadius: 4).fill(colors.bgTertiary)
                        .frame(width: index == 1 ? 44 : 32, height: 11)
                }
            }
            .padding(.leading, 18)
            .frame(maxWidth: .infinity, minHeight: phone ? 48 : 59, alignment: .leading)
            Rectangle().fill(colors.borderPrimary).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}
