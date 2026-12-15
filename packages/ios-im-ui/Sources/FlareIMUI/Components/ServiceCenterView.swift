import SwiftUI

/// Search spans the whole visible catalog. Category tabs follow first appearance in SDK order.
struct FlareServiceDirectory {
    let searching: Bool
    let options: [FlareFilterTabOption]
    let selected: String
    let sections: [FlareSettingsSection]

    static let batch = 20

    func page(limit: Int) -> (groups: [FlareSettingsSection], more: Bool) {
        var remaining = limit
        var groups: [FlareSettingsSection] = []
        var more = false
        for section in sections {
            let items = Array(section.items.prefix(remaining))
            remaining -= items.count
            if !items.isEmpty {
                groups.append(.init(title: section.title, items: items, separated: section.separated))
            }
            if items.count != section.items.count { more = true; break }
        }
        return (groups, more)
    }

    init(services: FlareMeServices, query: String, category: String, strings: FlareAppStrings) {
        searching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if searching {
            options = []
            selected = ""
            let matches = services.matching(query)
            sections = matches.isEmpty ? [] : [.init(items: matches)]
            return
        }
        var groups = Dictionary(grouping: services.catalog, by: services.group(for:))
        let selection = groups.count > 1 && groups.keys.contains { $0.rawValue == category } ? category : ""
        selected = selection
        var tabs = [FlareFilterTabOption(value: "", label: strings.meServiceAll)]
        var rows: [FlareSettingsSection] = []
        for item in services.catalog {
            let group = services.group(for: item)
            guard let items = groups.removeValue(forKey: group) else { continue }
            let label = group.label(strings)
            tabs.append(.init(value: group.rawValue, label: label))
            if selection.isEmpty || selection == group.rawValue {
                rows.append(.init(title: label, items: items, separated: false))
            }
        }
        options = tabs.count > 2 ? tabs : []
        sections = rows
    }
}

/// The host supplies the scroll view, screen title and management action.
public struct ServiceCenterView: View {
    private let services: FlareMeServices
    private let revision: Int
    private let onDisplay: ((String) -> Void)?
    private let onOpen: (FlareSettingsItem) -> Void
    private let onPermissions: (() -> Void)?
    private let recent: [FlareSettingsItem]
    private let recentFailed: Bool
    private let clearingRecent: Bool
    private let onClearRecent: (() -> Void)?
    private let onRetryRecent: (() -> Void)?
    @State private var limit = FlareServiceDirectory.batch
    @State private var query = ""
    @State private var category = ""
    @State private var showCategories = false
    @Environment(\.flareDestinationActive) private var active
    @Environment(\.flareAppStrings) private var strings
    @Environment(\.flareStrings) private var kit
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(services: FlareMeServices, onOpen: @escaping (FlareSettingsItem) -> Void,
                onPermissions: (() -> Void)? = nil, revision: Int = 0, onDisplay: ((String) -> Void)? = nil,
                recentIDs: [String] = [], recentFailed: Bool = false, clearingRecent: Bool = false,
                onClearRecent: (() -> Void)? = nil, onRetryRecent: (() -> Void)? = nil) {
        var visible = Dictionary(uniqueKeysWithValues: services.catalog.map { ($0.key, $0) })
        recent = recentIDs.compactMap { visible.removeValue(forKey: $0) }
        self.recentFailed = recentFailed
        self.clearingRecent = clearingRecent
        self.onClearRecent = onClearRecent
        self.onRetryRecent = onRetryRecent
        self.revision = revision
        self.onDisplay = onDisplay
        self.services = services
        self.onOpen = onOpen
        self.onPermissions = onPermissions
    }

    public var body: some View {
        let directory = FlareServiceDirectory(services: services, query: query, category: category, strings: strings)
        let page = directory.page(limit: limit)
        VStack(alignment: .leading, spacing: 0) {
            SearchBarView(text: $query, placeholder: strings.meSearchServices, dismissesKeyboardOnOutsideTap: true)
                .padding(.horizontal, FlareSizes.controlPadXMd)
                .padding(.top, FlareSizes.spacingMd)
                .padding(.bottom, FlareSizes.spacingSm)
            if !directory.searching && directory.selected.isEmpty && !services.items.isEmpty {
                FlareSectionTitle(title: strings.meFrequentServices)
                QuickTilesView(items: services.items, onSelect: onOpen)
            }
            if !directory.searching && directory.selected.isEmpty { recentSection }
            if !directory.options.isEmpty { tabs(directory) }
            if directory.sections.isEmpty {
                EmptyStateView(title: directory.searching ? strings.meServicesNoMatch : strings.meServicesEmpty,
                               description: strings.meServicesNoMatchHint, icon: "search")
            } else {
                SettingsListView(sections: page.groups, onSelect: onOpen, scrollable: false)
                if page.more {
                    ButtonView(label: kit.loadMore, variant: .text, block: true) { limit += FlareServiceDirectory.batch }
                }
            }
            if let onPermissions {
                FlareSectionBand()
                let item = FlareSettingsItem(key: "pluginConsents", label: strings.settingsServicePermissions,
                                             icon: "key", detail: strings.settingsServicePermissionsScope,
                                             tile: .forIcon("key"))
                SettingsListView(sections: [.init(items: [item])], onSelect: { _ in onPermissions() }, scrollable: false)
            }
        }
        .onChange(of: query) { _ in limit = FlareServiceDirectory.batch }
        .onChange(of: category) { _ in limit = FlareServiceDirectory.batch }
        .onChange(of: revision) { _ in
            guard active, let onDisplay else { return }
            page.groups.flatMap(\.items).forEach { onDisplay($0.key) }
        }
        .task(id: active ? page.groups.flatMap(\.items).map(\.key) : []) {
            guard active, let onDisplay else { return }
            for item in page.groups.flatMap(\.items) { onDisplay(item.key) }
        }
    }

    @ViewBuilder private var recentSection: some View {
        if !recent.isEmpty {
            HStack {
                FlareSectionTitle(title: strings.meRecentServices)
                if let onClearRecent {
                    ButtonView(label: kit.clear, variant: .text, disabled: clearingRecent) { onClearRecent() }
                }
            }
            SettingsListView(sections: [.init(items: recent, separated: false)], onSelect: onOpen, scrollable: false)
        }
        if recentFailed {
            HStack {
                FlareSectionTitle(title: strings.meRecentFailed)
                if let onRetryRecent {
                    ButtonView(label: kit.retry, variant: .text) { onRetryRecent() }
                }
            }
        }
    }

    private func tabs(_ directory: FlareServiceDirectory) -> some View {
        let shown = 4
        let overflow = directory.options.dropFirst(shown)
        let selection = Binding(get: { directory.selected }, set: { category = $0 })
        return HStack(spacing: 0) {
            FilterTabsView(options: Array(directory.options.prefix(shown)), selection: selection)
            if !overflow.isEmpty {
                let color = FlareColors.of(scheme, brand: brand).primaryText
                Button { showCategories = true } label: {
                    HStack(spacing: FlareSizes.spacingXs) {
                        Text(overflow.first { $0.value == directory.selected }?.label ?? kit.more)
                            .font(FlareTextRoles.listRow.font).lineLimit(1)
                        IconView("chevron-down", size: FlareSizes.iconSizeXs, color: color)
                    }
                    .foregroundColor(color)
                    .frame(minWidth: FlareSizes.touchTargetMin, minHeight: FlareSizes.touchTargetMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.meServiceAllCategories)
                .flareBottomSheet(isPresented: $showCategories, title: strings.meServiceCategories) {
                    let choices = directory.options.map { option in
                        let current = option.value == directory.selected
                        return FlareSettingsItem(key: option.value, label: option.label, kind: .select,
                                                 value: current, current: current)
                    }
                    SettingsListView(sections: [.init(items: choices)], onSelect: { item in
                        category = item.key
                        showCategories = false
                    }, scrollable: false)
                }
            }
        }
        .padding(.horizontal, FlareSizes.controlPadXMd)
    }
}
