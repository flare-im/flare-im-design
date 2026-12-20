import SwiftUI

/// One person ``ContactPickerView`` offers. `isSelf` marks the user themselves, whose name carries
/// `contactPickerSelfSuffix`.
public struct FlareContactPickerEntry: Identifiable, Sendable, Equatable {
    public let userId: String
    public let name: String
    public let avatarUrl: String?
    public let avatarLocalPath: String?
    public let subtitle: String?
    public let isSelf: Bool
    public var id: String { userId }
    public init(userId: String, name: String, avatarUrl: String? = nil, avatarLocalPath: String? = nil, subtitle: String? = nil, isSelf: Bool = false) {
        self.userId = userId; self.name = name; self.avatarUrl = avatarUrl; self.avatarLocalPath = avatarLocalPath; self.subtitle = subtitle; self.isSelf = isSelf
    }
}

/// One tab of ``ContactPickerView``. The ids ``friends`` and ``groupMembers`` take the kit's tab names when `label`
/// is nil; any other id needs its `label`.
public struct FlareContactPickerGroup: Identifiable, Sendable, Equatable {
    public static let friends = "friends"
    public static let groupMembers = "groupMembers"

    public let id: String
    public let label: String?
    public let entries: [FlareContactPickerEntry]
    public init(id: String, label: String? = nil, entries: [FlareContactPickerEntry]) {
        self.id = id; self.label = label; self.entries = entries
    }

    /// The tab's name: the host's label, else the kit's for a known id, else the id.
    public func resolvedLabel(_ strings: FlareStrings) -> String {
        if let label, !label.isEmpty { return label }
        switch id {
        case Self.friends: return strings.contactPickerFriends
        case Self.groupMembers: return strings.contactPickerGroupMembers
        default: return id
        }
    }
}

/// Contact picker — choose the person a contact card shares. Spec: Contacts/ContactPicker (`ContactPickerView`).
///
/// A title with a cancel key, search over names and subtitles, tabs for the groups when there is more than one
/// (friends, group members), and a lazily built list; a tab with no one, or a
/// search that matches no one, shows `contactPickerEmpty`. The user's own row reads "name（我）".
///
/// One person (`multiple` off): a tap on a row calls `onSelect` with that entry. Several: rows are checkboxes and
/// the confirm key calls `onSelect` with the entries in the order they were picked.
///
/// It draws its own header (Cancel, the title) and declares it (``SwiftUI/View/flareSheetOwnHeader(_:)``): present it
/// with `flareBottomSheet(…, fill: true)` and the sheet keeps its title as the accessible name only.
///
/// While the host sends the card (`sending`, the same meaning as ``LocationPickerView``'s), the tapped row — in multiple
/// mode the confirm key — spins and the rows take no taps; once it is cleared, single mode forgets that row and multiple
/// mode keeps its choice for a retry.
public struct ContactPickerView: View {
    private let groups: [FlareContactPickerGroup]
    private let searchable: Bool
    private let multiple: Bool
    /// When set, only selected rows remain tappable once the limit is reached.
    private let maxSelected: Int?
    private let title: String?
    /// The host is sending the card for the chosen person.
    private let sending: Bool
    private let loading: Bool
    private let error: String?
    private let onSearch: ((String) -> Void)?
    private let onRetry: (() -> Void)?
    private let onSelect: (([FlareContactPickerEntry]) -> Void)?
    private let onCancel: (() -> Void)?
    @State private var activeGroup: String
    @State private var query = ""
    @State private var picked: [String] = []
    @State private var selectedEntries: [String: FlareContactPickerEntry] = [:]
    /// The row a single-mode tap answered with: it spins while the host sends, and is forgotten once the send settles.
    @State private var pending: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    public init(groups: [FlareContactPickerGroup], searchable: Bool = true, multiple: Bool = false,
                maxSelected: Int? = nil, title: String? = nil, sending: Bool = false,
                loading: Bool = false, error: String? = nil,
                onSearch: ((String) -> Void)? = nil, onRetry: (() -> Void)? = nil,
                onSelect: (([FlareContactPickerEntry]) -> Void)? = nil, onCancel: (() -> Void)? = nil) {
        self.groups = groups; self.searchable = searchable; self.multiple = multiple; self.title = title
        self.maxSelected = maxSelected.map { max(0, $0) }
        self.sending = sending; self.loading = loading; self.error = error
        self.onSearch = onSearch; self.onRetry = onRetry
        self.onSelect = onSelect; self.onCancel = onCancel
        self._activeGroup = State(initialValue: groups.first?.id ?? "")
    }

    // MARK: Rules

    /// The name a row shows: the user's own carries `contactPickerSelfSuffix`.
    static func displayName(_ entry: FlareContactPickerEntry, _ strings: FlareStrings) -> String {
        entry.isSelf ? entry.name + strings.contactPickerSelfSuffix : entry.name
    }

    /// The entries matching `query` (case-insensitive, in the name or the subtitle); all of them for a blank query.
    static func filter(_ entries: [FlareContactPickerEntry], query: String) -> [FlareContactPickerEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return entries }
        return entries.filter {
            $0.name.lowercased().contains(needle) || ($0.subtitle?.lowercased().contains(needle) ?? false)
        }
    }

    /// The picked entries in the order they were picked, each once, found in whichever group holds them.
    static func pickedEntries(_ ids: [String], in groups: [FlareContactPickerGroup]) -> [FlareContactPickerEntry] {
        var byId: [String: FlareContactPickerEntry] = [:]
        for group in groups { for entry in group.entries where byId[entry.userId] == nil { byId[entry.userId] = entry } }
        return ids.compactMap { byId[$0] }
    }

    /// `ids` with `userId` added at the end, or taken out.
    static func toggled(_ ids: [String], _ userId: String) -> [String] {
        ids.contains(userId) ? ids.filter { $0 != userId } : ids + [userId]
    }

    /// Whether `userId`'s row spins: the host is sending and a single-mode tap answered with it.
    static func isPending(_ userId: String, pending: String?, sending: Bool, multiple: Bool) -> Bool {
        sending && !multiple && pending == userId
    }

    private var openGroup: FlareContactPickerGroup? {
        groups.first { $0.id == activeGroup } ?? groups.first
    }

    static func confirmLabel(_ base: String, count: Int, limit: Int?) -> String {
        guard count > 0 else { return base }
        let total = limit.map { "/\($0)" } ?? ""
        return "\(base) (\(count)\(total))"
    }

    private func reconcileSelection() {
        if let group = openGroup { activeGroup = group.id }
        if onSearch == nil {
            let available = Set(groups.flatMap(\.entries).map(\.userId))
            picked.removeAll { !available.contains($0) }
        }
        if let maxSelected { picked = Array(picked.prefix(maxSelected)) }
        selectedEntries = selectedEntries.filter { picked.contains($0.key) }
    }

    private func confirm() {
        guard !sending, !loading, error?.isEmpty != false else { return }
        let current = Dictionary(groups.flatMap(\.entries).map { ($0.userId, $0) }, uniquingKeysWith: { first, _ in first })
        let chosen = picked.prefix(maxSelected ?? picked.count).compactMap {
            current[$0] ?? (onSearch == nil ? nil : selectedEntries[$0])
        }
        if !chosen.isEmpty { onSelect?(chosen) }
    }

    // MARK: View

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let entries = onSearch == nil ? Self.filter(openGroup?.entries ?? [], query: searchable ? query : "") : (openGroup?.entries ?? [])
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ButtonView(label: strings.cancel, variant: .text, disabled: onCancel == nil, action: onCancel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(title ?? strings.contactPickerTitle)
                    .font(.system(size: FlareSizes.fontSize2xl, weight: .semibold)).foregroundColor(colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .lineLimit(1)
                Group {
                    if multiple {
                        ButtonView(label: Self.confirmLabel(strings.confirm, count: picked.count, limit: maxSelected),
                                   size: .sm, loading: sending,
                                   disabled: picked.isEmpty || loading || error?.isEmpty == false, action: confirm)
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: FlareSizes.controlHeightLg)
            .padding(.horizontal, FlareSizes.spacingMd)

            if searchable {
                SearchBarView(text: $query, placeholder: strings.contactPickerSearch)
                    .padding(.horizontal, FlareSizes.spacingMd).padding(.vertical, FlareSizes.spacingXs)
            }
            if groups.count > 1 {
                FilterTabsView(options: groups.map { FlareFilterTabOption(value: $0.id, label: $0.resolvedLabel(strings)) },
                               selection: $activeGroup, appearance: .quiet)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, FlareSizes.spacingMd)
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    if loading {
                        EmptyStateView(title: strings.loading, loading: true)
                    } else if let error, !error.isEmpty {
                        EmptyStateView(title: error, actionText: onRetry == nil ? nil : strings.retry,
                                       tone: .error, onAction: onRetry)
                    } else if entries.isEmpty {
                        EmptyStateView(title: strings.contactPickerEmpty,
                                       icon: query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "people" : "search")
                    } else {
                        ForEach(entries) { entry in row(entry) }
                    }
                }
            }
            .frame(maxHeight: .infinity)
            .id([activeGroup, query])
        }
        .frame(maxWidth: .infinity)
        .background(colors.bgPrimary)
        .flareSheetOwnHeader()
        .onChange(of: sending) { if !$0 { pending = nil } }
        .onChange(of: groups) { _ in reconcileSelection() }
        .onChange(of: maxSelected) { _ in reconcileSelection() }
        .onChange(of: query) { onSearch?($0) }
    }

    private func row(_ entry: FlareContactPickerEntry) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let contact = Contact(id: entry.userId, name: entry.name, avatarURL: entry.avatarUrl,
                              avatarLocalPath: entry.avatarLocalPath, signature: entry.subtitle)
        let atLimit = multiple && !picked.contains(entry.userId) && maxSelected.map { picked.count >= $0 } == true
        let spins = Self.isPending(entry.userId, pending: pending, sending: sending, multiple: multiple)
        return ContactItemView(
            item: contact, showPresence: false,
            selectable: multiple, selected: picked.contains(entry.userId),
            trailing: spins ? AnyView(ProgressView().controlSize(.small).tint(colors.primaryText)
                .padding(.trailing, FlareSizes.spacingLg)) : nil,
            onSelect: multiple ? nil : {
                guard !sending, !loading, error?.isEmpty != false else { return }
                pending = entry.userId
                onSelect?([entry])
            },
            onToggleSelect: multiple ? {
                guard !sending, !loading, !atLimit, error?.isEmpty != false else { return }
                picked = Self.toggled(picked, entry.userId)
                if picked.contains(entry.userId) { selectedEntries[entry.userId] = entry }
                else { selectedEntries.removeValue(forKey: entry.userId) }
            } : nil
        )
        .pickerRow(suffix: entry.isSelf ? strings.contactPickerSelfSuffix : "")
        .disabled(atLimit || sending || loading || error?.isEmpty == false)
        .accessibilityAddTraits(spins ? .isSelected : [])
        .background(spins || (multiple && picked.contains(entry.userId)) ? colors.bgSelected : Color.clear)
    }
}
