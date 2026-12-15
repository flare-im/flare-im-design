import SwiftUI

/// The options of a choices block, their results and the draft controls. Options the limit holds back (`capped`)
/// stay listed, dimmed and not tappable.
struct PluginChoicesBlockView: View {
    let block: PluginChoicesBlock
    var summarize = false
    @State private var expanded = false
    let shown: [Int]
    var capped: Set<Int> = []
    let interactive: Bool
    let offline: Bool
    let submitEnabled: Bool
    let submitLoading: Bool
    let onPick: (Int) -> Void
    let onCancel: (() -> Void)?
    let onSubmit: () -> Void
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.locale) private var locale

    static func preview(_ options: [PluginChoice], shown: [Int]) -> [PluginChoice] {
        var indices = Set(shown.prefix(3))
        for option in options.prefix(3) where indices.count < 3 { indices.insert(option.index) }
        return options.filter { indices.contains($0.index) }
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let chosen = Set(shown)
        let collapsed = summarize && !expanded && block.options.count > 3
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            ForEach(collapsed ? Self.preview(block.options, shown: shown) : block.options) { option in
                row(option, selected: chosen.contains(option.index), colors)
            }
            if collapsed {
                let label = chosen.count > 3
                    ? strings.pluginViewSeeAllSelected.replacingOccurrences(of: "{count}", with: String(block.options.count))
                        .replacingOccurrences(of: "{selected}", with: String(chosen.count))
                    : PluginViewFormat.seeAll(block.options.count, strings)
                ButtonView(label: label, variant: .text, block: true) { expanded = true }
            }
            if let action = block.action, !block.closed, showsControls {
                HStack(spacing: FlareSizes.spacingSm) {
                    if !block.multiple {
                        ButtonView(label: strings.cancel, variant: .secondary, disabled: onCancel == nil,
                                   block: true, action: { onCancel?() })
                    }
                    ButtonView(label: block.multiple ? action.label : strings.confirmAction,
                               variant: action.style == .danger ? .danger : .primary,
                               loading: submitLoading, disabled: !(interactive && submitEnabled), block: true,
                               action: onSubmit)
                }
            }
            if let footer = PluginViewFormat.choicesFooter(block, strings) {
                Text(footer).font(.system(size: FlareSizes.fontSizeSm * textScale)).foregroundColor(colors.textTertiary)
            }
        }
    }

    private var disconnected: Bool { offline && block.action != nil && !block.closed }
    private var boxes: Bool { block.multiple && (interactive || disconnected) }
    private var showsControls: Bool {
        block.multiple ? boxes : block.action?.id != "rsvp" && (submitEnabled || submitLoading)
    }

    private func row(_ option: PluginChoice, selected: Bool, _ colors: FlareColors) -> some View {
        let percent = PluginViewFormat.percentText(option, showResults: block.showResults)
        let votes = PluginViewFormat.votesText(option, showResults: block.showResults, strings, locale: locale)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusMd, style: .continuous)
        let held = interactive && capped.contains(option.index)
        return Button { onPick(option.index) } label: {
            HStack(spacing: FlareSizes.spacingSm) {
                if boxes {
                    PluginCheckBox(on: selected)
                }
                Text(option.label)
                    .font(.system(size: FlareSizes.fontSizeLg * textScale, weight: selected ? .medium : .regular))
                    .foregroundColor(colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if selected && !boxes {
                    FlareIconImage(name: "check", size: FlareSizes.iconSizeSm * textScale, weight: .semibold)
                        .foregroundColor(colors.primaryText)
                }
                if let percent {
                    Text(percent).font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .semibold).monospacedDigit())
                        .foregroundColor(selected ? colors.primaryText : colors.textSecondary)
                }
                if let votes {
                    Text(votes).font(.system(size: FlareSizes.fontSizeSm * textScale).monospacedDigit())
                        .foregroundColor(colors.textTertiary)
                }
            }
            .padding(.horizontal, FlareSizes.spacingMd)
            .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTargetMin, alignment: .leading)
            .background(alignment: .leading) {
                if block.showResults {
                    GeometryReader { geo in
                        Rectangle().fill(colors.primary.opacity(selected ? 0.16 : 0.08))
                            .frame(width: geo.size.width * CGFloat(min(max(option.percent ?? 0, 0), 100)) / 100)
                    }
                }
            }
            .background(shape.fill(colors.bgSecondary))
            .clipShape(shape)
            .overlay(shape.stroke(selected ? colors.borderSelected : colors.borderPrimary, lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(!interactive || held)
        .opacity(held || disconnected ? FlareOpacity.disabled : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel([option.label, percent, votes].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The square a multiple choice draws while it can still be changed.
struct PluginCheckBox: View {
    let on: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusXs, style: .continuous)
        ZStack {
            shape.fill(on ? colors.primary : colors.bgPrimary)
            shape.stroke(on ? colors.primary : colors.borderHover, lineWidth: 1.5)
            if on {
                FlareIconImage(name: "check", size: 11, weight: .bold).foregroundColor(.white)
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}
