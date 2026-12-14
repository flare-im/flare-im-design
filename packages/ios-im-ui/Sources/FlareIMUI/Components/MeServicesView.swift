import SwiftUI

/// The profile's pins or a direct service row. Management survives hiding the last service.
public struct MeServicesView: View {
    private let services: FlareMeServices
    private let onSelect: (FlareSettingsItem) -> Void
    private let onAll: () -> Void
    private let onManage: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.flareAppStrings) private var strings
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .body) private var labelSize = FlareSizes.fontSizeLg

    public init(services: FlareMeServices, onSelect: @escaping (FlareSettingsItem) -> Void,
                onAll: @escaping () -> Void, onManage: @escaping () -> Void) {
        self.services = services
        self.onSelect = onSelect
        self.onAll = onAll
        self.onManage = onManage
    }

    static func stacks(_ size: DynamicTypeSize) -> Bool {
        size >= .xxxLarge
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        if services.heading {
            VStack(spacing: .zero) {
                heading(colors)
                if Self.stacks(typeSize) {
                    SettingsListView(sections: [.init(items: services.items)], onSelect: onSelect, scrollable: false)
                } else {
                    QuickTilesView(items: services.items, onSelect: onSelect)
                }
            }
        } else if services.all || services.catalog.isEmpty {
            let label = services.all ? strings.meAllServices : strings.meManageHiddenServices
            let item = FlareSettingsItem(key: "services", label: label, icon: "plugin")
            SettingsListView(sections: [.init(items: [item])], onSelect: { _ in
                (services.all ? onAll : onManage)()
            }, scrollable: false)
        } else {
            HStack(spacing: .zero) {
                SettingsListView(sections: [.init(items: services.catalog)], onSelect: onSelect, scrollable: false)
                IconButtonView(icon: "more", accessibilityLabel: strings.meManageServices,
                               tint: colors.textPrimary, customSize: FlareSizes.touchTargetMin, action: onManage)
            }
        }
    }

    private func heading(_ colors: FlareColors) -> some View {
        let layout = Self.stacks(typeSize)
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .zero))
            : AnyLayout(HStackLayout(spacing: FlareSizes.spacingSm))
        return layout {
            Text(strings.meServicesHeading)
                .font(FlareTextRoles.section.font)
                .foregroundColor(colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button(action: onAll) {
                HStack(spacing: .zero) {
                    Text(strings.meAllServices).font(.system(size: labelSize))
                    IconView("chevron-right", size: FlareSizes.iconSizeXs, color: colors.primaryText)
                        .accessibilityHidden(true)
                }
                .foregroundColor(colors.primaryText)
                .frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.touchTargetMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(strings.meAllServices)
        }
        .padding(.horizontal, FlareSizes.controlPadXMd)
        .frame(minHeight: 34)
    }

}

/// A partial row keeps the same column widths as a full row.
struct QuickTilesView: View {
    let items: [FlareSettingsItem]
    let onSelect: (FlareSettingsItem) -> Void
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .body) private var labelSize = FlareSizes.fontSizeLg

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let column = GridItem(.flexible(minimum: FlareSizes.touchTargetMin), spacing: 0, alignment: .top)
        LazyVGrid(columns: Array(repeating: column, count: FlareMeServices.maxTiles), spacing: 0) {
            ForEach(items) { item in shortcut(item, colors) }
        }
        .frame(maxWidth: FlareSizes.componentFormColumnWidth)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, FlareSizes.spacingSm)
    }

    private func shortcut(_ item: FlareSettingsItem, _ colors: FlareColors) -> some View {
        Button { onSelect(item) } label: {
            VStack(spacing: .zero) {
                FlareIconTile(item.icon ?? "plugin", tone: item.tile, size: .quick)
                    .padding(.bottom, FlareSizes.spacingSm)
                Text(item.label)
                    .font(.system(size: labelSize))
                    .foregroundColor(colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                if let tag = item.tag {
                    Text(tag).font(.system(size: FlareSizes.fontSizeXs))
                        .foregroundColor(colors.textTertiary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, FlareSizes.spacingXs)
            .padding(.vertical, FlareSizes.spacing2xs)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([item.label, item.tag].compactMap { $0 }.joined(separator: ", "))
    }
}
