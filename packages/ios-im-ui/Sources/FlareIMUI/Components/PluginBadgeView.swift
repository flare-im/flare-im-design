import SwiftUI

/// The ground of a badge: a 6% tint of the tone over the primary surface; neutral is the tertiary background.
func pluginBadgeGround(_ tone: PluginTone, _ colors: FlareColors) -> Color {
    switch tone {
    case .neutral: return colors.bgTertiary
    case .info: return colors.info.opacity(0.06)
    case .success: return colors.success.opacity(0.06)
    case .warning: return colors.warning.opacity(0.06)
    case .danger: return colors.error.opacity(0.06)
    }
}

/// An entry's or a row's badge as the kit tag (spec rules.badge): the tone's ink on its faint tint over the primary
/// surface (neutral: secondary text on the tertiary background), caption size, one line by default, a hairline of the ink. It is
/// words, never a control: it reads as part of its item.
struct PluginBadgeView: View {
    let badge: PluginBadge
    var lineLimit: Int? = 1
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flarePluginScope) private var scope

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let draw = PluginExperienceRules.statusDraw(text: badge.text, tone: badge.tone, unmapped: badge.unmapped,
                                                    context: "\(scope)badge")
        let tone = draw.tone ?? .neutral
        let ink = pluginToneText(tone, colors)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusSm, style: .continuous)
        Text(draw.unknown ? strings.pluginViewUnknownStatus : draw.text)
            .font(.system(size: FlareTextRoles.caption.fontSize * textScale, weight: .medium))
            .foregroundColor(ink)
            .lineLimit(lineLimit)
            .padding(.horizontal, FlareSizes.spacing2xs)
            .padding(.vertical, FlareSizes.spacing3xs)
            .background(ZStack {
                shape.fill(colors.bgPrimary)
                shape.fill(pluginBadgeGround(tone, colors))
            })
            // Decoration only: the edge must not take a tap meant for the row around it.
            .overlay(shape.stroke(ink.opacity(0.18), lineWidth: 1).allowsHitTesting(false))
    }
}
