import Foundation

/// Where a 我 page menu item comes from: one of the app's own pages, or a plugin's account entry.
public enum FlareMeMenuItemKind: String, Sendable, Codable {
    case builtin, plugin
}

/// One item of the IM SDK's `features.meMenu` result. Decoding reads the SDK JSON as given and ignores the
/// fields the kit does not draw (`target`, `summary`, `contributionId`); the host keeps the SDK value for dispatch.
public struct FlareMeMenuItem: Sendable, Equatable, Decodable {
    public let kind: FlareMeMenuItemKind
    public let id: String
    public let icon: String?
    public let title: String?
    public let order: Int
    /// The SDK's upgrade placeholder (`upgrade: {minBuild?}`): this build cannot open the plugin's page yet. The row
    /// keeps its place and label and carries the 「需更新」 tag; the host opens its upgrade notice. `minBuild` when known.
    public let upgrade: FlareMeMenuUpgrade?

    public init(kind: FlareMeMenuItemKind, id: String, icon: String? = nil, title: String? = nil, order: Int = 0,
                upgrade: FlareMeMenuUpgrade? = nil) {
        self.kind = kind; self.id = id; self.icon = icon; self.title = title; self.order = order
        self.upgrade = upgrade
    }

    private enum CodingKeys: String, CodingKey { case kind, id, icon, title, order, upgrade }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(FlareMeMenuItemKind.self, forKey: .kind)
        id = try c.decode(String.self, forKey: .id)
        icon = try c.decodeIfPresent(String.self, forKey: .icon)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        order = (try? c.decodeIfPresent(Int.self, forKey: .order)) ?? 0
        upgrade = try? c.decodeIfPresent(FlareMeMenuUpgrade.self, forKey: .upgrade)
    }
}

/// A 我 page item this build cannot open yet: the first build that can, when the catalog says.
public struct FlareMeMenuUpgrade: Sendable, Equatable, Decodable {
    public let minBuild: Int64?
    public init(minBuild: Int64? = nil) { self.minBuild = minBuild }
}

/// The IM SDK's `features.meMenu` result: the items in the SDK's order, and whether the list is complete
/// (`complete: false` while plugin entries could not all be read; the host decides when to read it again).
public struct FlareMeMenu: Sendable, Equatable, Decodable {
    public let items: [FlareMeMenuItem]
    public let complete: Bool

    public init(items: [FlareMeMenuItem], complete: Bool = true) {
        self.items = items; self.complete = complete
    }

    private enum CodingKeys: String, CodingKey { case items, complete }

    /// An item whose kind is neither `builtin` nor `plugin` (a kind from a newer SDK) is dropped, not an error.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let raw = try c.decodeIfPresent([Lossy].self, forKey: .items) ?? []
        items = raw.compactMap(\.item)
        complete = (try? c.decodeIfPresent(Bool.self, forKey: .complete)) ?? false
    }

    /// The SDK's JSON text; nil when it is not a menu.
    public static func parse(_ json: String) -> FlareMeMenu? {
        try? JSONDecoder().decode(FlareMeMenu.self, from: Data(json.utf8))
    }

    private struct Lossy: Decodable {
        let item: FlareMeMenuItem?
        init(from decoder: Decoder) throws { item = try? FlareMeMenuItem(from: decoder) }
    }
}

public enum FlareServiceGroup: String, Sendable {
    case assets, collaboration, activity, identity, other

    func label(_ strings: FlareAppStrings) -> String {
        switch self {
        case .assets: return strings.meServiceAssets
        case .collaboration: return strings.meServiceCollaboration
        case .activity: return strings.meServiceActivity
        case .identity: return strings.meServiceIdentity
        case .other: return strings.meServiceOther
        }
    }
}

/// The host's service projection. An empty pinnedIds list is intentional.
public struct FlareServiceLayout: Sendable, Equatable {
    public let pinnedIds: [String]
    public let visibleIds: [String]
    public let groups: [String: FlareServiceGroup]
    public let hiddenIds: [String]

    public init(pinnedIds: [String], visibleIds: [String], groups: [String: FlareServiceGroup], hiddenIds: [String]) {
        self.pinnedIds = pinnedIds
        self.visibleIds = visibleIds
        self.groups = groups
        self.hiddenIds = hiddenIds
    }
}

/// Shortcuts follow host order. Visible and hidden rows keep the original directory order.
public struct FlareMeServices: Sendable {
    static let maxTiles = 4

    public let items: [FlareSettingsItem]
    public let catalog: [FlareSettingsItem]
    public let hidden: [FlareSettingsItem]
    public let groups: [String: FlareServiceGroup]
    public var heading: Bool { !items.isEmpty && all }
    public var all: Bool { !catalog.isEmpty && catalog.count + hidden.count > 1 }

    fileprivate init?(_ directory: [FlareSettingsItem], layout: FlareServiceLayout?) {
        guard !directory.isEmpty else { return nil }
        groups = layout?.groups ?? [:]
        if let layout {
            var rows = Dictionary(uniqueKeysWithValues: directory.map { ($0.key, $0) })
            hidden = layout.hiddenIds.compactMap { rows.removeValue(forKey: $0) }
            catalog = layout.visibleIds.compactMap { rows.removeValue(forKey: $0) }
            guard !catalog.isEmpty || !hidden.isEmpty else { return nil }
            var visible = Dictionary(uniqueKeysWithValues: catalog.map { ($0.key, $0) })
            items = Array(layout.pinnedIds.compactMap { visible.removeValue(forKey: $0) }.prefix(Self.maxTiles))
        } else {
            catalog = directory
            hidden = []
            items = Array(catalog.prefix(Self.maxTiles))
        }
    }

    public func group(for item: FlareSettingsItem) -> FlareServiceGroup {
        groups[item.key] ?? .other
    }

    func matching(_ query: String) -> [FlareSettingsItem] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return catalog }
        return catalog.filter { $0.label.localizedCaseInsensitiveContains(term) }
    }
}

/// The Me page and its searchable directory share the same service rows and dispatch keys.
public struct FlareMePage: Sendable {
    public let services: FlareMeServices?
    public var allServices: [FlareSettingsItem] { services?.catalog ?? [] }
    public let records: [FlareSettingsItem]
    public let settings: FlareSettingsItem?

    /// Search only the visible service names, preserving the SDK order and upgrade tags.
    public func services(matching query: String) -> [FlareSettingsItem] {
        services?.matching(query) ?? []
    }
}

private func flareMeMenuBuiltinLabel(_ id: String, _ strings: FlareStrings, _ appStrings: FlareAppStrings) -> String? {
    switch id {
    case "moments": return appStrings.meMyMoments
    case "reports": return strings.meMenuReports
    case "invite": return strings.meMenuInvite
    case "settings": return strings.meMenuSettings
    default: return nil
    }
}

/// Projects the SDK menu in its original order (spec/me-page-vectors.json). Supply both copy tables
/// in the same locale. Host details apply only to personal records. Service summaries stay private.
public func flareMePage(_ menu: FlareMeMenu, layout: FlareServiceLayout? = nil, labels: [String: String] = [:],
                        summaries: [String: String] = [:], serviceSubtitles: [String: String] = [:], strings: FlareStrings = FlareStrings(),
                        appStrings: FlareAppStrings = .forEnglish(false)) -> FlareMePage {
    var seen = Set<String>()
    var services: [FlareSettingsItem] = []
    var records: [FlareSettingsItem] = []
    var settings: FlareSettingsItem?
    for item in menu.items where seen.insert(item.id).inserted {
        let icon = flareIconNameOrFallback(item.icon) ?? "plugin"
        switch item.kind {
        case .plugin:
            let title = item.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            services.append(FlareSettingsItem(key: item.id, label: title.isEmpty ? strings.meMenuPluginFallback : title,
                                              icon: icon, tag: item.upgrade == nil ? nil : strings.pluginUpgradeBadge,
                                              sub: item.upgrade == nil ? serviceSubtitles[item.id] : nil,
                                              tile: .forIcon(item.icon ?? icon)))
        case .builtin:
            guard let copy = flareMeMenuBuiltinLabel(item.id, strings, appStrings) else { continue }
            let label = labels[item.id] ?? copy
            if item.id == "settings" {
                settings = FlareSettingsItem(key: item.id, label: label, icon: icon)
            } else {
                let detail = summaries[item.id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                records.append(FlareSettingsItem(key: item.id, label: label, icon: icon,
                                                 detail: detail.isEmpty ? nil : detail))
            }
        }
    }
    return FlareMePage(services: FlareMeServices(services, layout: layout), records: records, settings: settings)
}
