import SwiftUI

/// The service section of a profile. A sole service is an ordinary row.
/// The directory action and the visible shortcuts are determined by flareMePage.
public struct MeServicesView: View {
    private let services: FlareMeServices
    private let onSelect: (FlareSettingsItem) -> Void
    private let onAll: (() -> Void)?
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

    /// In the service center the same shortcuts have a separate title and no directory link.
    public init(directory: FlareMeServices, onSelect: @escaping (FlareSettingsItem) -> Void) {
        services = directory
        self.onSelect = onSelect
        onAll = nil
    }

    static func stacks(_ size: DynamicTypeSize) -> Bool {
        size >= .xxxLarge
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        VStack(spacing: .zero) {
            if services.heading || onAll == nil {
                heading(colors)
            }
            if (!services.heading && onAll != nil) || Self.stacks(typeSize) {
                SettingsListView(sections: [.init(items: services.items)], onSelect: onSelect, scrollable: false)
            } else {
                HStack(alignment: .top, spacing: .zero) {
                    ForEach(services.items) { item in
                        shortcut(item, colors)
                    }
                    ForEach(services.items.count..<3, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity).frame(height: 0).accessibilityHidden(true)
                    }
                }
                .padding(.bottom, FlareSizes.spacingSm)
            }
        }
    }

    private func heading(_ colors: FlareColors) -> some View {
        let layout = Self.stacks(typeSize)
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: .zero))
            : AnyLayout(HStackLayout(spacing: FlareSizes.spacingSm))
        return layout {
            Text(onAll == nil ? strings.meFrequentServices : strings.meServicesHeading)
                .font(FlareTextRoles.section.font)
                .foregroundColor(colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if services.all, let onAll {
                Button(action: onAll) {
                    HStack(spacing: .zero) {
                        Text(strings.meAllServices).font(.system(size: labelSize))
                        IconView("chevron-right", size: FlareSizes.iconSizeXs, color: colors.primaryText)
                            .accessibilityHidden(true)
                    }
                    .foregroundColor(colors.primaryText)
                    .frame(minHeight: FlareSizes.touchTargetMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.meAllServices)
            }
        }
        .padding(.horizontal, FlareSizes.controlPadXMd)
        .frame(minHeight: 34)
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
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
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
        .accessibilityElement(children: .combine)
    }
}
