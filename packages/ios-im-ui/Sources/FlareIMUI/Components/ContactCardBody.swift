import SwiftUI

extension FlareCardContent.Kind {
    var cardWidth: CGFloat {
        switch self {
        case .personal, .group: return FlareSizes.componentPersonalCardWidth
        case .generic, .unknown: return FlareSizes.componentRichCardWidth
        }
    }

    func footer(_ strings: FlareStrings) -> String? {
        switch self {
        case .personal: return strings.cardPersonal
        case .group: return strings.cardGroupReadOnly
        case .generic, .unknown: return nil
        }
    }
}

/// The footer describes the card. Only its action, when present, gets a disclosure indicator.
struct ContactCardBody: View {
    let card: FlareCardContent
    let interactive: Bool
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareMessageBodyForeground) private var foreground
    @ScaledMetric(relativeTo: .body) private var nameSize = FlareSizes.fontSizeXl
    @ScaledMetric(relativeTo: .caption) private var detailSize = FlareSizes.fontSizeXs

    /// Message avatars must already be web URLs. Never infer a host from a relative path.
    private var avatarURL: String? {
        guard let raw = card.imageURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URLComponents(string: raw), let host = url.host, !host.isEmpty,
              let scheme = url.scheme?.lowercased(),
              flareSafeURLSchemes.contains(scheme) else { return nil }
        return url.url?.absoluteString
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let footer = card.kind.footer(strings)
        let detail = card.kind == .generic ? card.subtitle : card.sourceLabel
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            HStack(spacing: FlareSizes.spacingMd) {
                AvatarView(userId: card.userId ?? "", displayName: card.title, avatarURL: avatarURL,
                           size: footer == nil ? FlareSizes.avatarSize : FlareSizes.componentPersonalCardAvatarSize,
                           group: card.kind == .group)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                    Text(card.title)
                        .font(.system(size: nameSize, weight: .semibold))
                        .foregroundColor(foreground ?? colors.textPrimary)
                    if let detail, !detail.isEmpty {
                        Text(detail).font(.system(size: detailSize)).foregroundColor(foreground ?? colors.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if interactive && footer == nil { disclosure }
            }
            if let footer {
                Rectangle().fill(colors.borderSecondary).frame(height: 1).accessibilityHidden(true)
                HStack(spacing: FlareSizes.spacingSm) {
                    Text(footer).font(.system(size: detailSize))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if interactive { disclosure }
                }
            }
        }
        .foregroundColor(foreground ?? colors.textSecondary)
        .frame(maxWidth: card.kind.cardWidth, alignment: .leading)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var disclosure: some View {
        FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm)
            .accessibilityHidden(true)
    }
}
