import SwiftUI

public struct FlareSearchCriteria: Equatable, Sendable {
    public let query: String
    public let filterId: String
    public let fromTime: Int64?
    public let toTime: Int64?
    public init(query: String, filterId: String, fromTime: Int64? = nil, toTime: Int64? = nil) {
        self.query = query; self.filterId = filterId; self.fromTime = fromTime; self.toTime = toTime
    }
}
public struct FlareSearchRangeOption: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let fromTime: Int64?
    public let toTime: Int64?
    public init(id: String, label: String, fromTime: Int64? = nil, toTime: Int64? = nil) {
        self.id = id; self.label = label; self.fromTime = fromTime; self.toTime = toTime
    }
    public var isValid: Bool {
        let valid = { (value: Int64?) in value.map { $0 >= 0 && $0 <= 9007199254740991 } ?? true }
        return valid(fromTime) && valid(toTime) && (fromTime == nil || toTime == nil || fromTime! <= toTime!)
    }
}
public enum FlareSearchState: Sendable { case idle, loading, success, failure }
public struct FlareSearchSnapshot {
    public let criteria: FlareSearchCriteria
    public let state: FlareSearchState
    public let groups: [SearchResultGroup]
    public let error: String?
    public let warning: String?
    public init(criteria: FlareSearchCriteria, state: FlareSearchState, groups: [SearchResultGroup] = [],
                error: String? = nil, warning: String? = nil) {
        self.criteria = criteria; self.state = state; self.groups = groups; self.error = error; self.warning = warning
    }
}

/// Composes input, filters and recovery. Hosts own queries and latest-request arbitration.
///
/// The Vue kit's `FlareSearchPanel`: the field, then ONE row — the types as ``FilterTabsView`` tabs (scrolling, never
/// wrapping) and the time range as a trailing capsule that opens an ``ActionMenuView`` — then the results. Typing
/// searches after a 300 ms pause; Return, clearing, a type or a time range at once. Nothing typed, the first type and
/// no time range is idle: the idle line and no search. `layout: .page` is the panel as a whole screen: the field and
/// the row stay put over a hairline and only the results scroll.
public struct SearchPanelView: View {
    public enum Layout: Sendable { case inline, page }
    private let snapshot: FlareSearchSnapshot
    private let filters: [String: String]
    private let onSearch: (FlareSearchCriteria) -> Void
    private let onOpen: ((SearchResultItem) -> Void)?
    private let onViewAll: ((SearchResultKind) -> Void)?
    private let searchTextValue: String?
    private let idleTextValue: String?
    private let timeRanges: [FlareSearchRangeOption]
    private let timeRangeTextValue: String?
    /// The filters' order; without it they are sorted by id.
    private let filterOrder: [String]?
    private let layout: Layout
    /// Puts the caret in the field when the panel opens.
    private let autofocus: Bool
    private let requireQuery: Bool
    private let showsCancel: Bool
    private let onCancel: (() -> Void)?
    private let global: FlareGlobalSearchPage?
    @Environment(\.flareAppStrings) private var appStrings
    @State private var selection: SearchRow?
    @State private var composing = false
    @State private var retainsResults = true
    @State private var editing = false
    @State private var fromTime: Int64?
    @State private var toTime: Int64?
    @State private var query: String
    @State private var filter: String
    @State private var submitted: FlareSearchCriteria
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    /// A page with its own back button can hide Cancel and keep its Escape action.
    public init(snapshot: FlareSearchSnapshot, filters: [String: String],
                onSearch: @escaping (FlareSearchCriteria) -> Void,
                onOpen: ((SearchResultItem) -> Void)? = nil,
                onViewAll: ((SearchResultKind) -> Void)? = nil,
                searchText: String? = nil, idleText: String? = nil,
                timeRanges: [FlareSearchRangeOption] = [], timeRangeText: String? = nil,
                filterOrder: [String]? = nil, layout: Layout = .inline, autofocus: Bool = false,
                requireQuery: Bool = false, global: FlareGlobalSearchPage? = nil,
                showsCancel: Bool = true, onCancel: (() -> Void)? = nil) {
        self.showsCancel = showsCancel
        self.global = global
        _selection = State(initialValue: global?.position.selection)
        self.timeRanges = timeRanges; self.timeRangeTextValue = timeRangeText; self.filterOrder = filterOrder
        self.layout = layout; self.autofocus = autofocus
        self.requireQuery = requireQuery; self.onCancel = onCancel
        _fromTime = State(initialValue: snapshot.criteria.fromTime); _toTime = State(initialValue: snapshot.criteria.toTime)
        self.snapshot = snapshot; self.filters = filters; self.onSearch = onSearch
        self.onOpen = onOpen; self.onViewAll = onViewAll
        self.searchTextValue = searchText; self.idleTextValue = idleText
        _query = State(initialValue: snapshot.criteria.query)
        _filter = State(initialValue: snapshot.criteria.filterId)
        _submitted = State(initialValue: snapshot.criteria)
    }
    private var searchText: String { searchTextValue ?? strings.search }
    private var idleText: String { idleTextValue ?? strings.searchIdleHint }
    private var timeRangeText: String { timeRangeTextValue ?? strings.timeRange }
    private var filterIds: [String] { filterOrder?.filter { filters[$0] != nil } ?? filters.keys.sorted() }
    private var ranges: [FlareSearchRangeOption] { timeRanges.filter(\.isValid) }

    private var draft: FlareSearchCriteria {
        FlareSearchCriteria(query: query.trimmingCharacters(in: .whitespacesAndNewlines), filterId: filter,
                            fromTime: fromTime, toTime: toTime)
    }
    private func isIdle(_ criteria: FlareSearchCriteria) -> Bool {
        criteria.query.isEmpty && (global != nil || requireQuery
            || ((criteria.filterId.isEmpty || criteria.filterId == filterIds.first)
                && criteria.fromTime == nil && criteria.toTime == nil))
    }
    private var waiting: Bool { !isIdle(submitted) && (snapshot.criteria != submitted || snapshot.state == .loading) }

    private var recent: [String] {
        guard isIdle(submitted), let layout = global?.layout else { return [] }
        return layout.sections.first(where: { $0.kind == .recent })?.ids ?? []
    }

    private var rows: [SearchRow] {
        guard global != nil, !composing, !editing, draft == submitted, !waiting else { return [] }
        if isIdle(submitted) { return SearchRow.rows(recent: recent, groups: [], lookup: false) }
        return SearchRow.rows(recent: [], groups: snapshot.groups, lookup: global?.layout.lookup == true)
    }

    private var input: Binding<String> {
        Binding(get: { query }, set: { value in
            guard value != query else { return }
            query = value
            if let global {
                selection = nil
                editing = true
                global.onEdit()
            }
        })
    }

    private var keyboard: FlareSearchKeyboard {
        let move: (Int) -> Void = { direction in
            selection = SearchRow.move(direction, from: selection, in: rows)
        }
        return FlareSearchKeyboard(autofocus: autofocus, onMove: global == nil ? nil : move,
                                   onEscape: onCancel, onCompositionChange: { active in
            composing = active
            if active, let global {
                selection = nil
                editing = true
                global.onEdit()
            }
        })
    }

    private func pickRecent(_ term: String) {
        query = term
        submit()
    }

    private func enter() {
        guard !composing else { return }
        guard global != nil, draft == submitted, !editing else { submit(); return }
        switch SearchRow.target(selection, in: rows) {
        case .recent(let term): pickRecent(term)
        case .hit(let kind, let id):
            if let item = snapshot.groups.first(where: { $0.kind == kind })?.items.first(where: { $0.id == id }) {
                onOpen?(item)
            }
        case .lookup: global?.onLookup(submitted.query)
        case nil: submit()
        }
    }

    private func submit() {
        guard !composing else { return }
        let next = draft
        if next == submitted && !editing && !isIdle(next) && snapshot.state != .failure { return }
        submitted = next
        if isIdle(next) { retainsResults = false }
        global?.position.reset()
        selection = nil
        editing = false
        if !isIdle(next) || global != nil { onSearch(next) }
    }
    private func chooseRange(_ id: String) {
        guard let range = ranges.first(where: { $0.id == id }) else { return }
        fromTime = range.fromTime; toTime = range.toTime
        submit()
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        Group {
            if layout == .page {
                VStack(spacing: 0) {
                    head(colors)
                        .padding(.horizontal, FlareSizes.spacingLg)
                        .padding(.vertical, FlareSizes.spacingSm)
                    Rectangle().fill(colors.borderSecondary).frame(height: 1)
                    if let global {
                        globalResults(global.position, colors: colors)
                    } else {
                        ScrollView { content(colors, gutter: FlareSizes.spacingLg).padding(.vertical, FlareSizes.spacingSm) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                    head(colors)
                    content(colors, gutter: 0)
                }
            }
        }
        .environment(\.searchSelection, selection)
        .onChange(of: waiting) { loading in
            if !loading, !isIdle(submitted), snapshot.state == .success { retainsResults = true }
        }
        .flareLayerDismissDisabled(composing)
        // IME preedit text never enters the query. Cancel the debounce during composition.
        .task(id: composing ? nil : query) {
            guard !composing, editing || draft != submitted else { return }
            if !draft.query.isEmpty { try? await Task.sleep(nanoseconds: 300_000_000) }
            guard !Task.isCancelled, !composing, editing || draft != submitted else { return }
            submit()
        }
    }

    private func globalResults(_ position: FlareSearchPosition, colors: FlareColors) -> some View {
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView {
                    content(colors, gutter: FlareSizes.spacingLg)
                        .padding(.vertical, FlareSizes.spacingSm)
                        .background {
                            GeometryReader { stack in
                                let y = stack.frame(in: .named(position.space)).minY
                                Color.clear
                                    .onAppear {
                                        guard position.offset > .zero, !waiting, !editing else { return }
                                        let anchor = position.anchor(content: stack.size.height, viewport: viewport.size.height)
                                        proxy.scrollTo(position.space, anchor: anchor)
                                    }
                                    .onChange(of: y) { top in
                                        if !waiting && !editing { position.offset = max(.zero, -top) }
                                    }
                            }
                        }
                        .id(position.space)
                }
                .coordinateSpace(name: position.space)
                .onChange(of: selection) { target in
                    position.selection = target
                    if let target { proxy.scrollTo(target) }
                }
            }
        }
    }

    private func head(_ colors: FlareColors) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            HStack(spacing: FlareSizes.spacingSm) {
                SearchBarView(text: input, placeholder: searchText, loading: waiting,
                              committedOnly: true, keyboard: keyboard, onSubmit: enter)
                if showsCancel, let onCancel {
                    ButtonView(label: strings.cancel, variant: .text, size: .sm, appearance: .text,
                               maintainTouchTarget: true, action: onCancel)
                }
            }
            if filterIds.count > 1 || !ranges.isEmpty {
                HStack(spacing: FlareSizes.spacingSm) {
                    if filterIds.count > 1 {
                        FilterTabsView(options: filterIds.map { FlareFilterTabOption(value: $0, label: filters[$0] ?? $0) },
                                       selection: $filter, enabled: !composing, onChange: { _ in submit() })
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Spacer(minLength: 0)
                    }
                    if !ranges.isEmpty { rangeMenu(colors).disabled(composing) }
                }
            }
        }
    }

    /// The time range capsule: it names the chosen range, or — none chosen, or the first (不限) — the filter itself,
    /// and takes the brand tint while a range narrows the search.
    private func rangeMenu(_ colors: FlareColors) -> some View {
        let chosen = ranges.first { $0.fromTime == fromTime && $0.toTime == toTime }
            .flatMap { $0.id == ranges.first?.id ? nil : $0.label }
        let narrowed = chosen != nil
        return ActionMenuView(items: ranges.map { FlareActionItem(id: $0.id, label: $0.label) },
                              accessibilityLabel: timeRangeText, onSelect: chooseRange) {
            HStack(spacing: FlareSizes.spacingXs) {
                Text(chosen ?? timeRangeText)
                    .font(.system(size: FlareSizes.fontSizeSm, weight: narrowed ? .semibold : .medium))
                    .lineLimit(1)
                Image(systemName: flareIconSymbol("chevron-down")).font(.system(size: FlareSizes.fontSizeXs, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundColor(narrowed ? colors.primaryText : colors.textSecondary)
            .padding(.horizontal, FlareSizes.spacingSm)
            .frame(minHeight: 30)
            .background(Capsule().fill(narrowed ? colors.primary.opacity(0.12) : colors.bgSecondary))
            .overlay(Capsule().stroke(narrowed ? colors.primary.opacity(0.26) : Color.clear, lineWidth: 1))
            .flareTouchTarget()
        }
        .fixedSize()
        .accessibilityValue(chosen ?? timeRangeText)
    }

    @ViewBuilder
    private func content(_ colors: FlareColors, gutter: CGFloat) -> some View {
        if editing {
            status(strings.searchSearching, colors, gutter: gutter)
        } else if isIdle(submitted) {
            if let global, !recent.isEmpty {
                RecentSearchesView(items: recent, gutter: gutter, onPick: pickRecent, onClear: {
                    selection = nil
                    global.onClearRecent()
                })
                .disabled(composing)
            } else {
                status(idleText, colors, gutter: gutter)
            }
        } else if global == nil, waiting, retainsResults, snapshot.groups.contains(where: { !$0.items.isEmpty }) {
            // A scoped panel can keep the previous hits usable while the field shows progress.
            SearchResultsView(groups: snapshot.groups, query: snapshot.criteria.query, onOpen: onOpen, onViewAll: onViewAll)
                .opacity(FlareOpacity.muted)
                .disabled(composing)
        } else if snapshot.criteria != submitted || snapshot.state == .loading {
            status(strings.searchSearching, colors, gutter: gutter)
        } else if snapshot.state == .failure {
            StatusBannerView(text: snapshot.error ?? idleText, tone: .danger, actionText: strings.retry,
                             onAction: { onSearch(submitted) })
                .padding(.horizontal, gutter)
        } else if snapshot.state == .success {
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                if let warning = snapshot.warning {
                    StatusBannerView(text: warning, tone: .warning, actionText: strings.retry,
                                     onAction: { onSearch(submitted) })
                        .padding(.horizontal, gutter)
                }
                if global?.layout.localEmpty == true {
                    status(appStrings.searchLocalOnly, colors, gutter: gutter)
                } else {
                    SearchResultsView(groups: snapshot.groups, query: submitted.query, onOpen: { item in
                        if global != nil { selection = .hit(item.kind, item.id) }
                        onOpen?(item)
                    }, onViewAll: onViewAll)
                    .disabled(composing)
                }
                if let global, global.layout.lookup {
                    ButtonView(label: appStrings.searchLookupRemote, variant: .quiet, block: true, icon: "search",
                               maintainTouchTarget: true) {
                        selection = .lookup
                        global.position.selection = .lookup
                        global.onLookup(submitted.query)
                    }
                    .searchRow(.lookup, selection: selection, colors: colors)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, gutter)
                    .disabled(composing)
                }
            }
        } else {
            status(idleText, colors, gutter: gutter)
        }
    }

    private func status(_ text: String, _ colors: FlareColors, gutter: CGFloat) -> some View {
        Text(text)
            .font(.system(size: FlareSizes.fontSizeMd))
            .foregroundColor(colors.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, FlareSizes.spacingLg)
            .padding(.horizontal, gutter)
    }
}
