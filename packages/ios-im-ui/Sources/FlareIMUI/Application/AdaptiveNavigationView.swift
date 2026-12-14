import SwiftUI

public struct AdaptiveNavigationView: View {
    private let groups: [FlareApplicationNavigationGroup]
    private let activeID: String
    private let responsiveMode: FlareApplicationResponsiveMode
    private let presentation: FlareApplicationNavigationPresentation?
    private let header: AnyView?
    private let onNavigate: (String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    /// - Parameter header: Drawn above the items, with a divider under it, in the side forms only (the web rail's
    ///   identity, 新建 and 搜索 keys); the bottom bar has none.
    public init(groups: [FlareApplicationNavigationGroup], activeID: String,
                responsiveMode: FlareApplicationResponsiveMode,
                presentation: FlareApplicationNavigationPresentation? = nil,
                header: AnyView? = nil,
                onNavigate: @escaping (String) -> Void) {
        self.groups = groups; self.activeID = activeID; self.responsiveMode = responsiveMode
        self.presentation = presentation; self.header = header; self.onNavigate = onNavigate
    }

    public var body: some View {
        let resolved = presentation ?? resolveApplicationNavigationPresentation(responsiveMode)
        let items = groups.flatMap(\.items).filter(\.visible)
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if resolved == .bottom {
            VStack(spacing: 0) {
                Rectangle().fill(colors.borderPrimary).frame(height: 1)
                HStack(spacing: 0) {
                    ForEach(items) { item in navButton(item, .bottom, colors) }
                }
                .padding(.top, FlareSizes.spacing2xs)
                .padding(.horizontal, FlareSizes.spacingSm)
            }
            .background(colors.bgPrimary)
        } else {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        if let header {
                            header
                            Rectangle().fill(colors.borderPrimary)
                                .overlay(colors.textSecondary.opacity(0.12))
                                .frame(width: resolved == .rail ? FlareSizes.navigationRailDividerWidth : nil, height: 1)
                                .padding(.top, 10).padding(.bottom, 13)
                        }
                        VStack(spacing: 4) {
                            ForEach(items) { item in navButton(item, resolved, colors) }
                        }
                    }
                    .padding(.top, 14).padding(.horizontal, 4).padding(.bottom, 12)
                }
                .onPreferenceChange(NavigationRailMenuPresentedKey.self) { open in
                    if open { proxy.scrollTo(NavigationRailControl.new) }
                }
            }
            .frame(width: resolved == .rail ? FlareSizes.navigationRailWidth
                   : resolved == .expandedSidebar ? FlareSizes.primaryPaneDefaultWidth : FlareSizes.primaryPaneMinWidth)
            .background(colors.bgSecondary)
            .overlay(alignment: .trailing) { Rectangle().fill(colors.borderPrimary).frame(width: 1) }
        }
    }

    private func navButton(_ item: FlareApplicationNavigationItem, _ mode: FlareApplicationNavigationPresentation,
                           _ colors: FlareColors) -> some View {
        let bottom = mode == .bottom
        let selected = item.id == activeID
        let background = bottom ? colors.bgPrimary : selected ? colors.bgSelected : colors.bgSecondary
        return Button { onNavigate(item.id) } label: {
            Group {
                if mode == .sidebar || mode == .expandedSidebar {
                    HStack(spacing: FlareSizes.spacingSm) {
                        navIcon(item, background); Text(item.label); Spacer(minLength: 0)
                    }
                } else {
                    VStack(spacing: bottom ? FlareSizes.spacing3xs : 3) {
                        navIcon(item, background)
                        Text(item.label)
                            .font(.system(size: bottom ? FlareSizes.fontSizeXs : FlareSizes.fontSizeSm,
                                          weight: selected && !bottom ? .semibold : .medium))
                            .lineLimit(1)
                    }
                }
            }
            .foregroundColor(selected ? colors.primaryText : colors.textSecondary)
            .frame(maxWidth: .infinity, minHeight: bottom ? 52.8 : FlareSizes.headerHeight)
            .background(RoundedRectangle(cornerRadius: 11).fill(background))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!item.enabled)
        .opacity(item.enabled ? 1 : FlareOpacity.disabled)
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityValue(item.badge?.label ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func navIcon(_ item: FlareApplicationNavigationItem, _ background: Color) -> some View {
        FlareIconImage(name: item.icon, size: FlareSizes.iconSizeLg)
            .frame(width: 49, height: 29)
            .overlay(alignment: .topTrailing) {
                if let badge = item.badge {
                    NavigationBadgeView(badge: badge, surround: background)
                        .offset(x: 1, y: -5)
                        .accessibilityLabel(badge.label ?? item.accessibilityLabel)
                }
            }
    }
}
