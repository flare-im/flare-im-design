import SwiftUI

public enum FlareServiceAction: Hashable, Sendable {
    case pin, unpin, moveUp, moveDown, hide, restore
}

/// A single list for all granted services. Only a new host projection changes membership and order.
public struct ServiceManagementView: View {
    private let services: FlareMeServices
    private let busy: Bool
    private let error: String?
    private let onAction: (FlareServiceAction, String) -> Void
    @Environment(\.flareAppStrings) private var strings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var limitID: String?
    @AccessibilityFocusState private var notice: Notice?

    private enum Notice: Hashable { case limit, error }

    public init(services: FlareMeServices, busy: Bool = false, error: String? = nil,
                onAction: @escaping (FlareServiceAction, String) -> Void) {
        self.services = services
        self.busy = busy
        self.error = error
        self.onAction = onAction
    }

    public var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                rows.frame(maxWidth: FlareSizes.readableWidth)
            }
            .onChange(of: limitID) { id in
                guard id != nil else { return }
                withAnimation(reduceMotion ? nil : FlareMotion.fastAnimation) { scroll.scrollTo(Notice.limit) }
            }
            .onChange(of: error) { message in
                if message != nil { scroll.scrollTo(Notice.error) }
            }
        }
    }

    private var rows: some View {
        let pins = services.items
        let order = pins.map(\.key)
        let others = services.catalog.filter { !order.contains($0.key) }
        return VStack(alignment: .leading, spacing: 0) {
            FlareSettingsNotice(strings.meServiceManageHint)
            if let error {
                FlareSettingsNotice(error)
                    .id(Notice.error)
                    .accessibilityFocused($notice, equals: .error)
                    .onAppear { notice = .error }
            }
            FlareSectionTitle(title: strings.meServicePinnedCount(count: pins.count))
                .accessibilityLabel(strings.meServicePinnedCountLabel(count: pins.count))
            VStack(spacing: 0) {
                ForEach(Array(pins.enumerated()), id: \.element.key) { index, item in
                    row(item, index: index)
                }
            }
            .animation(reduceMotion ? nil : FlareMotion.fastAnimation, value: order)
            FlareSectionBand()
            FlareSectionTitle(title: strings.meServiceOthers)
            ForEach(others) { item in
                row(item)
                if limitID == item.key && pins.count >= FlareMeServices.maxTiles {
                    FlareSettingsNotice(strings.meServicePinLimit)
                        .id(Notice.limit)
                        .accessibilityFocused($notice, equals: .limit)
                        .onAppear { notice = .limit }
                }
            }
            if !services.hidden.isEmpty {
                FlareSectionBand()
                FlareSectionTitle(title: strings.meServiceHidden)
                ForEach(services.hidden) { item in row(item, hidden: true) }
            }
        }
        .onChange(of: [order, others.map(\.key)]) { _ in limitID = nil }
    }

    private func row(_ item: FlareSettingsItem, index: Int? = nil, hidden: Bool = false) -> some View {
        ServiceManagementRow(item: item, category: services.group(for: item).label(strings),
                             index: index, count: services.items.count, hidden: hidden, busy: busy) { action in
            guard !busy else { return }
            if action == .pin && services.items.count >= FlareMeServices.maxTiles {
                limitID = item.key
                return
            }
            limitID = nil
            onAction(action, item.key)
        }
    }
}

struct ServiceManagementRow: View {
    let item: FlareSettingsItem
    let category: String
    let index: Int?
    let count: Int
    let hidden: Bool
    let busy: Bool
    let onAction: (FlareServiceAction) -> Void
    @Environment(\.flareAppStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .body) private var nameSize = FlareSizes.fontSizeXl
    @ScaledMetric(relativeTo: .caption) private var categorySize = FlareSizes.fontSizeMd
    @FocusState private var focused: FlareServiceAction?
    @AccessibilityFocusState private var accessible: FlareServiceAction?
    @State private var pending: FlareServiceAction?

    private var pinned: Bool { index != nil }

    var moves: [FlareServiceAction] {
        guard let index, count > 1 else { return [] }
        if index == 0 { return [.moveDown] }
        if index == count - 1 { return [.moveUp] }
        return [.moveUp, .moveDown]
    }

    func focus(after move: FlareServiceAction) -> FlareServiceAction? {
        moves.contains(move) ? move : moves.first
    }

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let name = item.label
        return HStack(spacing: 0) {
            if !hidden {
                let label = pinned ? strings.meServiceUnpin(name: name) : strings.meServicePin(name: name)
                IconButtonView(icon: "star", accessibilityLabel: label, disabled: busy, active: pinned,
                               background: .clear, customSize: FlareSizes.touchTargetMin) {
                    onAction(pinned ? .unpin : .pin)
                }
                .symbolVariant(pinned ? .fill : .none)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.system(size: nameSize)).foregroundColor(colors.textPrimary)
                Text(category).font(.system(size: categorySize)).foregroundColor(colors.textSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityActions {
                if !busy {
                    ForEach(moves, id: \.self) { direction in
                        Button(direction == .moveUp ? strings.meServiceMoveUp : strings.meServiceMoveDown) {
                            move(direction)
                        }
                    }
                }
            }
            ForEach(moves, id: \.self) { direction in arrow(direction) }
            ButtonView(label: hidden ? strings.meServiceRestore : strings.meServiceHide, variant: .text,
                       disabled: busy, appearance: .text, maintainTouchTarget: true) {
                onAction(hidden ? .restore : .hide)
            }
            .accessibilityLabel(hidden ? strings.meServiceRestoreLabel(name: name) : strings.meServiceHideLabel(name: name))
        }
        .padding(.leading, hidden ? FlareSizes.controlPadXMd : FlareSizes.spacingXs)
        .padding(.trailing, FlareSizes.spacingSm)
        .padding(.vertical, FlareSizes.spacingXs)
        .frame(minHeight: FlareSizes.componentListRowMinHeight)
        .onChange(of: busy ? nil : index) { position in
            guard position != nil, let pending else { return }
            // The triggering arrow disappears at an edge. Focus the remaining arrow on this row.
            let target = focus(after: pending)
            self.pending = nil
            focused = target
            accessible = target
        }
    }

    private func arrow(_ direction: FlareServiceAction) -> some View {
        let up = direction == .moveUp
        let label = up ? strings.meServiceMoveUpLabel(name: item.label) : strings.meServiceMoveDownLabel(name: item.label)
        return IconButtonView(icon: "arrow-down", accessibilityLabel: label, disabled: busy,
                              customSize: FlareSizes.touchTargetMin) { move(direction) }
            .rotationEffect(.degrees(up ? 180 : 0))
            .focused($focused, equals: direction)
            .accessibilityFocused($accessible, equals: direction)
    }

    private func move(_ direction: FlareServiceAction) {
        pending = direction
        onAction(direction)
    }
}
