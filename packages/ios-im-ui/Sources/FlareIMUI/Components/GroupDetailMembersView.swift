import SwiftUI

/// A visible roster or search page. An empty cursor marks its last page.
public struct FlareMemberPage: Sendable {
    public private(set) var members: [Contact]
    public private(set) var nextCursor: String

    public init(members: [Contact] = [], nextCursor: String = "") {
        self.members = members
        self.nextCursor = nextCursor
    }

    mutating func append(_ page: Self) {
        var offsets = Dictionary(members.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { a, _ in a })
        for row in page.members {
            if let index = offsets[row.id] { members[index] = row }
            else {
                offsets[row.id] = members.count
                members.append(row)
            }
        }
        nextCursor = page.nextCursor == nextCursor ? "" : page.nextCursor
    }
}

@MainActor
final class GroupRosterViewModel: ObservableObject {
    @Published private(set) var roster: FlareMemberPage
    @Published private(set) var search = FlareMemberPage()
    @Published private(set) var loading = false
    @Published private(set) var failed = false
    @Published private(set) var keyword = ""
    @Published private(set) var revision = 0
    private var automatic = false

    init(_ initial: FlareMemberPage) { roster = initial }

    var cursor: String { keyword.isEmpty ? roster.nextCursor : search.nextCursor }

    func update(_ query: String, remote: Bool) {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard keyword != term else { return }
        keyword = term
        search = FlareMemberPage()
        failed = false
        automatic = remote && !term.isEmpty
        loading = automatic
        revision &+= 1
    }

    func more() {
        guard !loading, failed || !cursor.isEmpty else { return }
        failed = false
        automatic = false
        loading = true
        revision &+= 1
    }

    func fetch(_ load: (String, String) async throws -> FlareMemberPage) async {
        guard loading else { return }
        let request = revision
        do {
            if automatic { try await Task.sleep(for: .milliseconds(250)) }
            guard request == revision, !Task.isCancelled else { return }
            let page = try await load(keyword, cursor)
            guard request == revision, !Task.isCancelled else { return }
            if keyword.isEmpty { roster.append(page) } else { search.append(page) }
        } catch {
            guard request == revision, !Task.isCancelled else { return }
            failed = true
        }
        loading = false
    }
}

struct GroupDetailMembersView: View {
    @StateObject private var model: GroupRosterViewModel
    @State private var query = ""
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    let load: ((String, String) async throws -> FlareMemberPage)?
    let select: (Contact) -> Void

    init(initial: FlareMemberPage, load: ((String, String) async throws -> FlareMemberPage)?,
         select: @escaping (Contact) -> Void) {
        _model = StateObject(wrappedValue: GroupRosterViewModel(initial))
        self.load = load
        self.select = select
    }

    var body: some View {
        let rows = FlareGroupDetail.visibleMembers(model.roster.members, query: model.keyword,
                                                  searched: model.search.members, remoteEnabled: load != nil)
        VStack(spacing: 0) {
            SearchBarView(text: $query, placeholder: strings.groupDetailSearchMembers, loading: model.loading,
                          committedOnly: true)
                .padding(.horizontal, FlareSizes.spacingLg)
                .padding(.vertical, FlareSizes.spacingSm)
            if model.failed {
                StatusBannerView(text: strings.groupDetailMemberLoadFailed, tone: .warning, actionText: strings.retry,
                                 onAction: model.more)
            }
            if !rows.isEmpty {
                ContactListView(items: rows, indexed: false, onSelect: select)
            } else if !model.failed {
                EmptyStateView(title: model.loading ? strings.loading : strings.groupDetailNoMatchingMembers,
                               actionText: model.loading || model.keyword.isEmpty ? nil : strings.clearSearch,
                               icon: "search", loading: model.loading, onAction: { query = "" })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else { Spacer() }
            if load != nil && !model.cursor.isEmpty && !model.failed {
                ButtonView(label: strings.loadMore, variant: .quiet, disabled: model.loading, action: model.more)
            }
        }
        .background(FlareColors.of(scheme, brand: brand).bgPrimary.ignoresSafeArea())
        .onChange(of: query) { model.update($0, remote: load != nil) }
        .task(id: model.revision) {
            if let load { await model.fetch(load) }
        }
    }
}
