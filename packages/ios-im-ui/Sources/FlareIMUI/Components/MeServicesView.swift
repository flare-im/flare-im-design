import SwiftUI

/// The service section of a profile. A sole service is an ordinary row.
/// The directory action and the visible shortcuts are determined by flareMePage.
public struct MeServicesView: View {
    private let services: FlareMeServices
    private let onSelect: (FlareSettingsItem) -> Void
    private let onAll: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.flareAppStrings) private var strings
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .body) private var labelSize = FlareSizes.fontSizeLg

    public init(services: FlareMeServices,
                onSelect: @escaping (FlareSettingsItem) -> Void, onAll: @escaping () -> Void) {
        self.services = services
        self.onSelect = onSelect
        self.onAll = onAll
    }

    static func stacks(_ size: DynamicTypeSize) -> Bool {
        size >= .xxxLarge
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        VStack(spacing: .zero) {
            if services.heading {
                heading(colors)
            }
            if !services.heading || Self.stacks(typeSize) {
                SettingsListView(sections: [.init(items: services.items)], onSelect: onSelect, scrollable: false)
            } else {
                HStack(alignment: .top, spacing: FlareSizes.spacingXs) {
                    ForEach(services.items) { item in
                        shortcut(item, colors)
                    }
                }
                .padding(FlareSizes.spacingSm)
                .flareGroupedCard(colors, dark: scheme == .dark)
                .padding(.horizontal, FlareSizes.spacingMd)
            }
        }
    }

    private func heading(_ colors: FlareColors) -> some View {
        let layout = Self.stacks(typeSize)
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .zero))
            : AnyLayout(HStackLayout(spacing: FlareSizes.spacingSm))
        return layout {
            Text(strings.meServicesHeading)
                .font(.system(size: labelSize, weight: .medium))
                .foregroundColor(colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if services.all {
                Button(action: onAll) {
                    HStack(spacing: FlareSizes.spacingXs) {
                        Text(strings.meAllServices).font(.system(size: labelSize))
                        IconView("chevron-right", size: FlareSizes.iconSizeSm, color: colors.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .foregroundColor(colors.textSecondary)
                    .frame(minHeight: FlareSizes.touchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.meAllServices)
            }
        }
        .padding(.horizontal, FlareSizes.spacingLg)
    }

    private func shortcut(_ item: FlareSettingsItem, _ colors: FlareColors) -> some View {
        Button { onSelect(item) } label: {
            VStack(spacing: FlareSizes.spacingXs) {
                IconView(item.icon ?? "plugin", size: FlareSizes.iconSizeLg, color: colors.primaryText)
                    .accessibilityHidden(true)
                Text(item.label)
                    .font(.system(size: labelSize, weight: .medium))
                    .foregroundColor(colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let tag = item.tag {
                    PluginBadgeView(badge: PluginBadge(text: tag, tone: .warning), lineLimit: nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTarget)
            .padding(.vertical, FlareSizes.spacingSm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
