import SwiftUI

/// One option in a `FilterTabsView`.
/// `badge` is drawn when it is above 0 or `badgeMore` says there are more than it (the server had more than it counted),
/// and reads 99+ above 99 or with `badgeMore` (`spec/count-badge-vectors.json`).
public struct FlareFilterTabOption: Identifiable, Sendable {
    public let value: String
    public let label: String
    public let badge: Int?
    public let badgeMore: Bool
    /// Semantic kit icon name (``flareIconNames``) before the label; nil draws none.
    public let icon: String?

    public var id: String { value }

    public init(value: String, label: String, badge: Int? = nil, badgeMore: Bool = false, icon: String? = nil) {
        self.value = value; self.label = label; self.badge = badge; self.badgeMore = badgeMore; self.icon = icon
    }
}

/// A scrollable list of pills or underlined tabs, with an optional fixed scope control.
public struct FilterTabsView: View {
    public enum Appearance: Sendable { case pill, quiet, search, palette }
    private let options: [FlareFilterTabOption]
    @Binding private var selection: String
    private let enabled: Bool
    private let onChange: ((String) -> Void)?
    private let appearance: Appearance
    private let trailing: AnyView?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareCompactOverlays) private var phone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var scale: CGFloat = 1

    public init(options: [FlareFilterTabOption], selection: Binding<String>, enabled: Bool = true,
                appearance: Appearance = .pill, trailing: AnyView? = nil, onChange: ((String) -> Void)? = nil) {
        self.options = options; self._selection = selection; self.enabled = enabled; self.onChange = onChange
        self.appearance = appearance; self.trailing = trailing
    }

    private var gap: CGFloat {
        switch appearance {
        case .quiet: return phone ? 20 : 21
        case .search: return 14
        case .palette: return 23
        case .pill: return 6
        }
    }

    private var fontSize: CGFloat {
        if appearance == .pill { return FlareSizes.fontSizeMd * scale }
        return (appearance == .quiet && !phone ? FlareSizes.fontSizeXl : FlareSizes.fontSizeLg) * scale
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let start: CGFloat = appearance == .palette ? 20 : 18
        let end: CGFloat = appearance == .palette ? 20 : appearance == .search ? 14 : 12
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: appearance == .pill ? gap : 0) {
                        ForEach(options) { option in tab(option, colors) }
                    }
                    .padding(.leading, appearance == .pill ? 2 : start - gap / 2)
                    .padding(.vertical, appearance == .pill ? 2 : 0)
                }
                trailing
            }
            .padding(.trailing, appearance == .pill ? 2 : end)
            .padding(.top, appearance == .quiet && phone ? 4 : 0)
            .padding(.bottom, appearance == .search ? 5 : 0)
            if appearance != .pill { Rectangle().fill(colors.borderPrimary).frame(height: 1) }
        }
        .opacity(enabled ? 1 : FlareOpacity.disabled)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: selection)
    }

    private func tab(_ option: FlareFilterTabOption, _ colors: FlareColors) -> some View {
        let active = selection == option.value
        let pill = appearance == .pill
        let header = appearance == .quiet && !phone
        let scope = appearance == .search || appearance == .palette
        return Button {
            selection = option.value
            onChange?(option.value)
        } label: {
            HStack(spacing: pill ? 6 : 3) {
                if let icon = option.icon { FlareIconImage(name: icon, size: fontSize) }
                Text(option.label).font(.system(size: fontSize, weight: active ? .semibold : scope ? .regular : .medium))
                if flareCountBadgeDrawn(count: option.badge, more: option.badgeMore) {
                    let count = flareCountBadgeText(count: option.badge, more: option.badgeMore)
                    if pill {
                        Text(count).font(.system(size: FlareSizes.fontSizeXs, weight: .semibold))
                            .foregroundColor(.white).padding(.horizontal, 5).frame(minWidth: 16, minHeight: 16)
                            .background(Capsule().fill(colors.error))
                    } else {
                        Text(count).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .medium))
                            .monospacedDigit().foregroundColor(colors.textSecondary)
                    }
                }
            }
            .foregroundColor(active ? colors.primaryText : colors.textSecondary)
            // The scope border belongs to the label, before the gap and the minimum hit area.
            .padding(.horizontal, scope ? 1 : 0)
            .frame(minHeight: scope ? FlareSizes.touchTargetMin : nil)
            .overlay(alignment: .bottom) {
                if scope && active {
                    Rectangle().fill(colors.primaryText)
                        .frame(height: 2)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, pill ? 14 : gap / 2)
            .padding(.vertical, pill ? 6 : 0)
            .background {
                if pill {
                    Capsule().fill(active ? colors.primary.opacity(0.12) : colors.bgSecondary)
                        .overlay(Capsule().stroke(active ? colors.primary.opacity(0.26) : .clear, lineWidth: 1))
                }
            }
            .frame(minWidth: FlareSizes.touchTargetMin, minHeight: header ? FlareSizes.headerHeight - 1 : FlareSizes.touchTargetMin)
            .overlay(alignment: .bottom) {
                if appearance == .quiet && active {
                    RoundedRectangle(cornerRadius: 2).fill(colors.primary)
                        .frame(width: header ? 24 : 22, height: 3)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .flareCompactLayout(height: appearance == .palette ? 43 : nil)
        .disabled(!enabled)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}
