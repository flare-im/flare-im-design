import SwiftUI

/// Account overview and ledger over resolved page fields/rows. Amount strings and action input are opaque.
public struct FlareAccountView: View {
    public static let revealBalanceAction = FlareAccountPresentation.revealBalanceAction
    private let masked: PluginViewModel
    private let onRevealBalance: (@MainActor (PluginViewModel) async -> PluginViewModel?)?
    public var view: PluginViewModel { disclosure.document ?? masked }
    public var busyActionId: String?
    public var error: String?
    public var formErrors: [PluginFormError]
    public var members: [PluginMember]
    public var membersLoading: Bool
    public var membersRevision: Int
    public var membersError: String?
    public var onMemberSearch: ((String) -> Void)?
    public var onMembersRetry: (() -> Void)?
    public var settleToken: Int
    public var fileStates: [String: PluginFileState]
    public var onFileAction: ((PluginFileAction) -> Void)?
    /// R8: the page shows what was read last; every action waits (drawn, not hidden) until the host is online.
    public var offline: Bool
    public var onAction: ((String, PluginActionPayload) -> Void)?
    /// People in the page's blocks are named through the host (as on ``PluginView``); entries of `viewerId` carry "我".
    public var resolveUser: (@Sendable (String) async -> PluginUser?)?
    public var viewerId: String?
    private var contentMaxWidth: CGFloat? = FlareSizes.directoryContentMaxWidth
    /// R8: the page around it shows the action failure (a dismissible banner at its top), so this view does not.
    private var showsErrorBanner = true
    private var phoneForm: Bool?
    @Environment(\.scenePhase) private var phase
    @Environment(\.flareDestinationActive) private var visible
    @State private var disclosure = FlareAccountDisclosure()
    private var hidden: Bool { disclosure.document == nil }
    private var mayReveal: Bool { visible && phase == .active && !offline && onRevealBalance != nil }
    @State private var information = false
    private struct SelectedEntry: Identifiable { let id: String }
    @State private var selected: SelectedEntry?
    @State private var hoveredWallet: String?
    /// The guarded main keys' runner, read from their ``PluginView`` (``primaryKeys(_:)``).
    @State private var keysChrome: PluginPageChrome?
    @FocusState private var focusedWallet: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.flareStrings) private var strings
    @Environment(\.locale) private var locale
    @Environment(\.flarePluginClearFilters) private var clearFilters
    /// R3: the plugin and page a development warning names.
    @Environment(\.flarePluginScope) private var scope
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    #endif

    public init(view: PluginViewModel, busyActionId: String? = nil, error: String? = nil,
                formErrors: [PluginFormError] = [], members: [PluginMember] = [], membersLoading: Bool = false, membersRevision: Int = 0, membersError: String? = nil,
                onMemberSearch: ((String) -> Void)? = nil, onMembersRetry: (() -> Void)? = nil, settleToken: Int = 0,
                fileStates: [String: PluginFileState] = [:], onFileAction: ((PluginFileAction) -> Void)? = nil,
                offline: Bool = false,
                resolveUser: (@Sendable (String) async -> PluginUser?)? = nil, viewerId: String? = nil,
                onRevealBalance: (@MainActor (PluginViewModel) async -> PluginViewModel?)? = nil,
                onAction: ((String, PluginActionPayload) -> Void)? = nil) {
        self.fileStates = fileStates; self.onFileAction = onFileAction
        self.masked = flareAccountDocument(view); self.busyActionId = busyActionId; self.error = error
        self.onRevealBalance = onRevealBalance
        self.membersLoading = membersLoading; self.membersRevision = membersRevision; self.membersError = membersError
        self.onMemberSearch = onMemberSearch; self.onMembersRetry = onMembersRetry
        self.formErrors = formErrors; self.members = members; self.settleToken = settleToken; self.onAction = onAction
        self.offline = offline; self.resolveUser = resolveUser; self.viewerId = viewerId
    }
    func accountContentWidth(_ width: CGFloat?) -> Self {
        var result = self
        result.contentMaxWidth = flareContentMaxWidth(width)
        return result
    }
    /// The phone form whatever the size class says (the size class is iOS only: a Mac host's tests ask for it here).
    func accountPhoneForm(_ phone: Bool) -> Self {
        var result = self
        result.phoneForm = phone
        return result
    }
    /// The page shows the action failure above this view (R8).
    func accountErrorShownAbove() -> Self {
        var result = self
        result.showsErrorBanner = false
        return result
    }
    private var colors: FlareColors { FlareColors.of(scheme, brand: brand) }
    private var entries: [FlareAccountEntry] { FlareAccountEntry.entries(view) }
    private var presentation: FlareAccountPresentation { FlareAccountPresentation(view) }
    /// 0.2: the phone form (a compact width) draws the overview card with its keys and the other wallets as rows;
    /// shortcut: the size class stands for the window width, so macOS always takes the desktop form; read the width
    /// (breakpoints.sm) when a narrow desktop window needs the phone form.
    private var phone: Bool {
        if let phoneForm { return phoneForm }
        #if os(iOS)
        return sizeClass == .compact
        #else
        return false
        #endif
    }
    /// R2.5 / R8: the account view's own keys wait while an action runs, offline, or with no host to run them.
    private var keysLocked: Bool { busyActionId != nil || offline || onAction == nil }
    private var flowInlineId: String? {
        guard presentation.layout == .flow, presentation.primary.count == 1 else { return nil }
        return PluginView.inlineAction(view, id: presentation.primary.first?.id, hasAction: onAction != nil)?.id
    }
    private var urgent: [PluginBlock] { flareAccountUrgentBlocks(view) }
    private var otherBlocks: [PluginBlock] { view.blocks.filter { if case .rows = $0 { return false }; return !urgent.contains($0) } }
    private var informationTitle: String { view.presentation?.props["informationTitle"]?.stringValue ?? strings.accountInformation }
    /// What the information panel lists: a wallet's fields (masked with the balance; a status keeps its Tag) — none
    /// before there is an account (5.2) — and the blocks the page drew nowhere else.
    private var informationFields: [PluginViewField] {
        guard presentation.layout == .wallet, !entries.isEmpty else { return [] }
        return view.fields.map { field in
            if field.unmapped { return PluginViewField(label: field.label, value: strings.pluginViewUnknownStatus, tone: .neutral) }
            return hidden && field.tone == nil ? PluginViewField(label: field.label, value: "••••") : field
        }
    }
    private func projection(fields: [PluginViewField] = [], actions: [PluginViewAction] = [], blocks: [PluginBlock] = []) -> PluginViewModel {
        PluginViewModel(available: view.available, title: view.title, fields: fields, actions: actions, blocks: blocks,
                        inputs: view.inputs, unavailableReason: view.unavailableReason)
    }
    private func actions(_ projected: PluginViewModel, entry: FlareAccountEntry? = nil,
                         layout: PluginViewActionLayout = .inline, showError: Bool = false, inlineId: String? = nil) -> some View {
        PluginView(view: projected, viewerId: viewerId, busyActionId: busyActionId, error: error, embedded: true, actionLayout: layout, showError: showError && (showsErrorBanner || entry != nil), labelRows: presentation.layout == .flow, inlineFormActionId: inlineId,
                   inlineFormTitle: inlineId == nil ? nil : view.presentation?.props["formTitle"]?.stringValue,
                   inlineFormDescription: inlineId == nil ? nil : view.presentation?.props["formDescription"]?.stringValue,
                   resolveUser: resolveUser, members: members, membersLoading: membersLoading, membersRevision: membersRevision, membersError: membersError, onMemberSearch: onMemberSearch, onMembersRetry: onMembersRetry, formErrors: formErrors, settleToken: settleToken,
                   fileStates: fileStates, onFileAction: onFileAction,
                   onAction: onAction.map { emit in { id, payload in
                       var result = payload
                       if let entry, let binding = entry.row.actions.first(where: { $0.id == id }) {
                           result.row = PluginRowRef(key: entry.row.key, input: binding.input)
                           // A simple detail action hands navigation back to its page; do not leave a sheet over it.
                           // Form actions retain their sheet so validation/settling can still update the form.
                           if entry.block.actions.first(where: { $0.id == id })?.form?.isEmpty != false { selected = nil }
                       }
                       emit(id, result)
                   } }, offline: offline)
    }
    private func dayKey(_ entry: FlareAccountEntry) -> String {
        guard let ms = entry.timeMs else { return "unknown" }
        let day = Calendar.current.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(ms) / 1000))
        return "\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }
    private func dayLabel(_ entry: FlareAccountEntry) -> String {
        guard let ms = entry.timeMs else { return strings.accountOtherEntries }
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        if Calendar.current.isDateInToday(date) { return strings.accountToday }
        if Calendar.current.isDateInYesterday(date) { return strings.accountYesterday }
        return PluginViewFormat.render(Calendar.current.component(.year, from: date) == Calendar.current.component(.year, from: Date()) ? strings.accountDayFormat : strings.accountDayYearFormat,
                                       PluginViewFormat.wallClock(ms, utcOffsetMinutes: nil))
    }
    /// 5.8: the rows by day, in order; a day the list returns to later starts a group of its own.
    private var days: [(label: String, entries: [FlareAccountEntry])] {
        var groups: [(key: String, label: String, entries: [FlareAccountEntry])] = []
        for entry in entries {
            let key = dayKey(entry)
            if groups.last?.key == key { groups[groups.count - 1].entries.append(entry) }
            else { groups.append((key, dayLabel(entry), [entry])) }
        }
        return groups.map { (label: $0.label, entries: $0.entries) }
    }
    private func time(_ entry: FlareAccountEntry) -> String {
        guard let ms = entry.timeMs else { return "" }
        let formatter = DateFormatter(); formatter.locale = locale; formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }
    private func open(_ entry: FlareAccountEntry) {
        guard busyActionId == nil, !offline else { return }
        if let action = Self.entryAction(view, entry: entry, busy: false, handled: onAction != nil) {
            onAction?(action.action.id, PluginActionPayload(row: PluginRowRef(key: entry.row.key, input: action.input)))
        } else { selected = SelectedEntry(id: entry.id) }
    }
    private func run(_ action: PluginViewAction) {
        guard !keysLocked, action.disabledReason == nil else { return }
        onAction?(action.id, .empty)
    }
    /// R3: a value with a tone, or outside its declared values, as its Tag (the unknown status for the latter, never the
    /// raw value); nil for plain text.
    private func tag(_ text: String, tone: PluginTone?, unmapped: Bool, context: String) -> PluginBadgeView? {
        let drawn = PluginExperienceRules.statusDraw(text: text, tone: tone, unmapped: unmapped, context: scope + context)
        guard drawn.tag else { return nil }
        return PluginBadgeView(badge: PluginBadge(text: drawn.unknown ? strings.pluginViewUnknownStatus : drawn.text, tone: drawn.tone ?? .neutral))
    }
    public var body: some View {
        Group {
            if !view.available { actions(view, showError: true) }
            else if presentation.layout == .wallet {
                VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                    if entries.isEmpty { walletSetup } else { walletOverview }
                    if !presentation.shortcuts.isEmpty {
                        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                            if let title = view.presentation?.props["shortcutsTitle"]?.stringValue, !title.isEmpty { groupHeading(title) }
                            actions(projection(actions: presentation.shortcuts), layout: .compact)
                        }
                    }
                    actionCards(walletList, information: !informationFields.isEmpty || !otherBlocks.isEmpty)
                }
            }
            else if presentation.layout == .flow {
                VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                    flowIntroduction
                    if let result = FlareAccountFlowResult(view) { StatusBannerView(text: result.text, tone: result.tone) }
                    VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                        if let title = view.presentation?.props["sectionTitle"]?.stringValue { groupHeading(title) }
                        actions(projection(fields: view.fields, actions: presentation.primary, blocks: view.blocks),
                                layout: .compact, showError: presentation.services.isEmpty, inlineId: flowInlineId)
                        if offline, !presentation.primary.isEmpty { offlineCaption }
                    }
                        .padding(FlareSizes.spacingLg).frame(maxWidth: .infinity, alignment: .leading)
                        .flarePluginCard(colors)
                    serviceSection
                }
            }
            else {
                // 5.8: day headings stick while their rows scroll under them (the page body is a scroll view).
                LazyVStack(alignment: .leading, spacing: FlareSizes.spacingMd, pinnedViews: [.sectionHeaders]) {
                    if view.presentation?.props["layout"]?.stringValue == "ledger" { ledgerIntroduction }
                    else { legacyIntroduction }
                    if view.presentation?.props["layout"]?.stringValue == "ledger" {
                        if !urgent.isEmpty { actions(projection(blocks: urgent)) }
                        if showsErrorBanner, let error, !error.isEmpty { StatusBannerView(text: error, tone: .danger) }
                    }
                    if let first = view.fields.first { overview(first) }
                    if view.presentation?.props["layout"]?.stringValue != "ledger" {
                        if !urgent.isEmpty { actions(projection(blocks: urgent)) }
                        if showsErrorBanner, let error, !error.isEmpty { StatusBannerView(text: error, tone: .danger) }
                    }
                    if !view.fields.isEmpty || view.presentation?.props["sectionTitle"] != nil { groupHeading(view.presentation?.props["sectionTitle"]?.stringValue ?? strings.accountTransactions) }
                    if entries.isEmpty, let clearFilters {
                        // 5.8: nothing under the filter: say so and offer to clear it.
                        EmptyStateView(title: strings.pluginViewFilterEmpty, icon: "clock",
                                       actions: AnyView(ButtonView(label: strings.pluginViewClearFilter, variant: .secondary,
                                                                   size: .sm, action: clearFilters)),
                                       compact: true)
                            .frame(maxWidth: .infinity)
                    } else if entries.isEmpty {
                        // R8 / 5.8: the compact records empty state.
                        EmptyStateView(title: view.presentation?.props["emptyTitle"]?.stringValue ?? strings.accountEmpty, description: view.presentation?.props["emptyDescription"]?.stringValue ?? strings.accountEmptyDescription, icon: "clock", compact: true)
                            .frame(maxWidth: .infinity)
                    }
                    if presentation.groupByDate {
                        ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                            Section { ForEach(day.entries) { entry in entryRow(entry) } } header: { dayHeading(day.label) }
                        }
                    } else {
                        ForEach(entries) { entry in entryRow(entry) }
                    }
                    // R2.1: the services as list cards (grouped when declared) and the danger card; the information row
                    // closes the last list card.
                    actionCards(allActions, information: !otherBlocks.isEmpty)
                }
            }
        }
        .frame(maxWidth: contentMaxWidth ?? .infinity, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .center)
        .onDisappear { disclosure.mask() }
        .onChange(of: viewerId) { _ in disclosure.mask() }
        .onChange(of: masked) { _ in disclosure.mask() }
        .onChange(of: mayReveal) { if !$0 { disclosure.mask() } }
        .flareBottomSheet(item: $selected, title: (view.presentation?.props["detailTitle"]?.stringValue ?? view.presentation?.props["sectionTitle"]?.stringValue ?? strings.accountEntryDetails), titleHidden: true,
                          dismissible: busyActionId == nil) { chosen in
            if let entry = entries.first(where: { $0.id == chosen.id }) { detail(entry) }
            else { Text(strings.accountEmpty).padding(FlareSizes.spacingLg) }
        }
        // 5.1: account information is a panel the list row opens (W-06), not a fold on the page.
        .flareBottomSheet(isPresented: $information, title: informationTitle, titleHidden: true) {
            ScrollView {
                VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                    HStack {
                        Text(informationTitle).font(.system(size: FlareSizes.fontSizeLg * scale, weight: .semibold)).accessibilityAddTraits(.isHeader)
                        Spacer()
                        IconButtonView(icon: "close", accessibilityLabel: strings.close) { information = false }
                    }
                    // 5.1 (W-06): the account's facts as a description list, label left, value right.
                    if !informationFields.isEmpty { PluginDescriptionRows(fields: informationFields) }
                    if !otherBlocks.isEmpty { actions(projection(blocks: otherBlocks)) }
                }.padding(FlareSizes.spacingLg)
            }
        }
    }
    private func sectionHeading(_ title: String) -> some View {
        Text(title).font(.system(size: FlareSizes.fontSizeXl * scale, weight: .semibold))
            .foregroundColor(colors.textPrimary).accessibilityAddTraits(.isHeader)
    }
    /// R1: a group's title (我的钱包 / 账户与安全 / 账单明细 / a flow's section) — one quiet label over its group, as the
    /// Vue kit's: the host's bar already carries the page title.
    private func groupHeading(_ title: String) -> some View {
        Text(title).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .medium))
            .foregroundColor(colors.textSecondary).accessibilityAddTraits(.isHeader)
    }
    private func dayHeading(_ label: String) -> some View {
        Text(label).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .semibold)).foregroundColor(colors.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, FlareSizes.spacingXs)
            .background(colors.bgPrimary).accessibilityAddTraits(.isHeader)
    }
    private var offlineCaption: some View {
        Text(strings.pluginViewAvailableOnline).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
    private var eyeKey: some View {
        IconButtonView(icon: hidden ? "eye-off" : "eye",
                       accessibilityLabel: hidden ? strings.accountShowBalance : strings.accountHideBalance,
                       disabled: hidden && (!mayReveal || busyActionId != nil || disclosure.verifying)) {
            guard hidden else { disclosure.mask(); return }
            guard mayReveal, busyActionId == nil, let onRevealBalance, let id = disclosure.begin() else { return }
            Task {
                let result = await onRevealBalance(masked)
                disclosure.finish(id, result: result)
            }
        }
        .accessibilityAddTraits(hidden ? .isSelected : [])
    }
    @ViewBuilder private var serviceSection: some View {
        if !presentation.services.isEmpty {
            actionCards(presentation.services, information: false)
            // A flow without its own inline form shows the action failure under its services (R8).
            if showsErrorBanner, flowInlineId == nil, let error, !error.isEmpty { StatusBannerView(text: error, tone: .danger) }
        }
    }
    private func listCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }.frame(maxWidth: .infinity).flarePluginCard(colors)
    }
    /// R2.1: the list cards of `list` without its danger actions, then those in a card of their own at the foot —
    /// centred, in the error colour, always asking first (``PluginView``'s danger card).
    @ViewBuilder private func actionCards(_ list: [PluginViewAction], information: Bool) -> some View {
        let danger = list.filter { PluginExperienceRules.role($0) == .danger }
        listCards(list.filter { PluginExperienceRules.role($0) != .danger }, information: information)
        if !danger.isEmpty {
            actions(projection(actions: danger), layout: .page)
                // Its page chrome is empty: keep it from the page's own header and bar.
                .transformPreference(PluginPageChromeKey.self) { $0 = nil }
        }
    }
    private var listDivider: some View { Divider().overlay(colors.borderSecondary) }
    /// R2.1: the list cards — common, then records and settings when the actions declare groups, else one card under
    /// the services title — the account information row (W-06) first in the first ungrouped card, else in a card of its
    /// own before them, as the Vue and Flutter kits.
    @ViewBuilder private func listCards(_ list: [PluginViewAction], information: Bool) -> some View {
        let groups = PluginExperienceRules.listGroups(list)
        let leadsFirst = information && groups.first.map { $0.group == nil } == true
        if information, !leadsFirst { listCard { informationRow } }
        ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
            VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                if let title = group.group.map({ $0 == "records" ? strings.pluginViewGroupRecords : strings.pluginViewGroupCommon })
                    ?? view.presentation?.props["servicesTitle"]?.stringValue {
                    groupHeading(title)
                }
                listCard {
                    if leadsFirst, index == 0 { informationRow }
                    ForEach(Array(group.actions.enumerated()), id: \.element.id) { row, action in
                        if row > 0 || (leadsFirst && index == 0) { listDivider }
                        listRow(action)
                    }
                }
            }
        }
    }
    /// The kit settings row (the action's icon in the leading slot, chevron on a destination); an action with a
    /// confirmation or a form stays a ``PluginView`` row so its guards run.
    @ViewBuilder private func listRow(_ action: PluginViewAction) -> some View {
        if Self.direct(action) {
            VStack(alignment: .leading, spacing: 0) {
                FlareSettingsRow(item: FlareSettingsItem(key: action.id, label: action.label, icon: action.icon,
                                                         kind: PluginExperienceRules.role(action) == .destination ? .navigation : .action,
                                                         disabled: keysLocked || action.disabledReason != nil,
                                                         danger: action.style == .danger),
                                 onSelect: { _ in run(action) })
                // R2.5: why the row is off, under its label.
                if let reason = action.disabledReason {
                    PluginCaption(text: reason)
                        .padding(.leading, action.icon == nil ? 0 : FlareSizes.iconSizeMd + FlareSizes.spacingMd)
                        .padding(.bottom, FlareSizes.spacingSm)
                }
            }
            .padding(.horizontal, FlareSizes.spacingLg)
            .accessibilityElement(children: .combine)
        } else {
            actions(projection(actions: [action]), layout: .list).padding(.horizontal, FlareSizes.spacingLg)
        }
    }
    private var informationRow: some View {
        FlareSettingsRow(item: FlareSettingsItem(key: "account-information", label: informationTitle, icon: "info"),
                         onSelect: { _ in information = true })
            .padding(.horizontal, FlareSizes.spacingLg)
    }
    /// One of the account's keys: 48 high and full width on a phone, at least 120 wide elsewhere.
    /// `width`: the key's width off a phone (the setup key's `component.accountSetupActionWidth`).
    private func key(_ action: PluginViewAction, variant: FlareButtonVariant, busy: Bool, disabled: Bool,
                     width: CGFloat? = nil, perform: @escaping () -> Void) -> some View {
        ButtonView(label: action.label, variant: variant, size: phone ? .lg : .md, loading: busy, disabled: disabled,
                   block: true, action: perform)
            .frame(minWidth: phone || width != nil ? nil : FlareSizes.componentActionMinWidth)
            .frame(width: phone ? nil : width)
            .fixedSize(horizontal: !phone && width == nil, vertical: false)
    }
    /// The account's main keys (R2.1 quick row: equal widths) with the offline caption under them (R8). Keys with a
    /// confirmation or a form run through ``PluginView``'s own runner (confirm, form, settle): its page places draw them
    /// on a pointer; on touch its task bar (``PluginPageChrome``) is read here and drawn in this row, not pinned to the page.
    @ViewBuilder private func primaryKeys(_ keys: [PluginViewAction], width: CGFloat? = nil) -> some View {
        // A sized key (setup) is centred off a phone; the overview's keys start at the leading side (5.1).
        let centred = !phone && width != nil
        VStack(alignment: centred ? .center : .leading, spacing: FlareSizes.spacingXs) {
            if keys.allSatisfy(Self.direct) {
                HStack(spacing: FlareSizes.spacingSm) {
                    ForEach(keys) { action in
                        key(action, variant: PluginViewFormat.variant(action), busy: busyActionId == action.id,
                            disabled: keysLocked && busyActionId != action.id, width: width) { run(action) }
                    }
                }
                if offline { offlineCaption }
            } else {
                actions(projection(actions: keys), layout: .page)
                    // A sized key (setup) is drawn here on every device, so its width holds on a pointer too.
                    .environment(\.flarePluginHoistsBar, width != nil)
                    .onPreferenceChange(PluginPageChromeKey.self) { keysChrome = $0 }
                    .transformPreference(PluginPageChromeKey.self) { $0 = nil }
                if let chrome = keysChrome, !(chrome.bar + chrome.barSecondary).isEmpty {
                    HStack(spacing: FlareSizes.spacingSm) {
                        ForEach(chrome.bar + chrome.barSecondary) { action in
                            key(action, variant: PluginViewFormat.variant(action), busy: chrome.busyActionId == action.id,
                                disabled: (chrome.locked && chrome.busyActionId != action.id) || action.disabledReason != nil,
                                width: width) { chrome.run(action) }
                        }
                    }
                    if chrome.offline { offlineCaption }
                }
            }
        }.frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
    }
    /// 5.1: the overview's notices — the page's banners (the unconfirmed operation, with its own review key) and
    /// warnings, then the failure.
    @ViewBuilder private var walletNotices: some View {
        if !urgent.isEmpty { actions(projection(blocks: urgent)) }
        if showsErrorBanner, let error, !error.isEmpty { StatusBannerView(text: error, tone: .danger) }
    }
    /// The page's actions in declaration order.
    private var allActions: [PluginViewAction] { FlareAccountPresentation.actions(in: view) }
    /// 5.1 / 5.2: the list's actions — the services (with no account, less the opening key and its progress key) and,
    /// on a phone, the main slots' destinations (the overview card keeps the others).
    private var walletList: [PluginViewAction] {
        if entries.isEmpty {
            let create = Self.setupAction(allActions)
            let taken = [create?.id, create.flatMap { Self.setupProgress(allActions, create: $0) }?.id]
            return presentation.services.filter { !taken.contains($0.id) }
        }
        let moved = phone ? presentation.primary.filter { PluginExperienceRules.role($0) == .destination } : []
        return moved + presentation.services
    }
    /// 5.2: no account yet — no balance and no top-up or withdrawal (W-01): the setup state, the opening key and the
    /// opening requests' key under it.
    @ViewBuilder private var walletSetup: some View {
        walletNotices
        VStack(spacing: FlareSizes.spacingMd) {
            FlareIconImage(name: "wallet", size: FlareSizes.iconSizeLg).foregroundColor(colors.primaryText)
                .padding(FlareSizes.spacingMd).background(Circle().fill(colors.bgSelected)).accessibilityHidden(true)
            Text(strings.walletSetupTitle).font(.system(size: FlareSizes.fontSize4xl * scale, weight: .bold))
                .foregroundColor(colors.textPrimary).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(strings.walletSetupBody).font(.system(size: FlareSizes.fontSizeMd * scale)).foregroundColor(colors.textSecondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if let create = Self.setupAction(allActions) {
                // 5.2: 48 high full width on a phone, `component.accountSetupActionWidth` elsewhere.
                primaryKeys([create], width: FlareSizes.componentAccountSetupActionWidth)
                if let progress = Self.setupProgress(allActions, create: create) {
                    key(progress, variant: .secondary, busy: busyActionId == progress.id,
                        disabled: keysLocked && busyActionId != progress.id) { run(progress) }
                        .frame(maxWidth: .infinity, alignment: phone ? .leading : .center)
                }
            }
        }
        .padding(.vertical, FlareSizes.spacing2xl).frame(maxWidth: .infinity)
    }
    private var walletOverview: some View {
        let title = view.presentation?.props["sectionTitle"]?.stringValue ?? view.presentation?.props["summaryTitle"]?.stringValue ?? view.title
        return VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            if phone {
                FlareAccountHeaderLayout {
                    groupHeading(title)
                    eyeKey
                }
            }
            walletNotices
            if phone, let lead = entries.first {
                // 5.1: the default wallet is the overview card with its keys; any other wallet is a row under it.
                walletCard(lead, quick: presentation.primary.filter { PluginExperienceRules.role($0) != .destination })
                let others = Array(entries.dropFirst())
                if !others.isEmpty {
                    groupHeading(view.presentation?.props["otherWalletsTitle"]?.stringValue ?? strings.accountOtherWallets)
                    listCard {
                        ForEach(Array(others.enumerated()), id: \.element.id) { index, entry in
                            if index > 0 { listDivider }
                            walletRow(entry)
                        }
                    }
                }
            } else {
                // §12.23: no title row on a pointer (the page header names the page; the section keeps the title for
                // the reader): the cards in two equal columns, then the quick keys with the eye at the row's end.
                VStack(alignment: .leading, spacing: FlareSizes.spacingLg) {
                    FlareAccountWalletGrid {
                        ForEach(entries) { entry in walletCard(entry, pc: true) }
                    }
                    // R2.1 on a pointer: the main keys start the row — 40 high, at least 120 wide.
                    HStack(alignment: .top, spacing: FlareSizes.spacingSm) {
                        if presentation.primary.isEmpty { Spacer(minLength: 0) } else { primaryKeys(presentation.primary) }
                        eyeKey.frame(height: FlareSizes.controlHeightMd)
                    }
                    .accessibilityIdentifier("flare-account-quick-row")
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(title))
            }
        }
    }
    /// A wallet card (5.1). `pc` (§12.23): the wallet and its name, the balance and one foot line「状态 Tag · 查看明细 ›」—
    /// no balance label and no plain details.
    private func walletCard(_ entry: FlareAccountEntry, quick: [PluginViewAction] = [], pc: Bool = false) -> some View {
        let direct = Self.entryAction(view, entry: entry, busy: offline, handled: onAction != nil)
        let statuses = !pc ? [] : entry.walletFields.compactMap { tag($0.value, tone: $0.tone, unmapped: $0.unmapped, context: "account:\($0.label)") }
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusCard, style: .continuous)
        return VStack(alignment: .leading, spacing: FlareSizes.spacingLg) {
            Button { open(entry) } label: {
                VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
                    HStack {
                        FlareIconImage(name: "wallet", size: FlareSizes.iconSizeMd).foregroundColor(colors.primaryText).accessibilityHidden(true)
                        Text(entry.walletTitle).font(.system(size: FlareSizes.fontSize4xl * scale, weight: .semibold))
                        Spacer(minLength: FlareSizes.spacingSm)
                        if direct == nil { FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm).foregroundColor(colors.textSecondary).accessibilityHidden(true) }
                    }
                    if !pc { Text(entry.walletCaption).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary) }
                    // R10: the overview amount is 32/700 in the primary text colour, tabular; never the brand colour (G-04).
                    Text(hidden ? "••••" : entry.amount).font(.system(size: FlareSizes.componentAmountHeroFontSize * scale, weight: .bold)).monospacedDigit()
                        .foregroundColor(colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(hidden ? strings.accountBalanceHidden : entry.amount)
                    if pc, !statuses.isEmpty || direct != nil {
                        let dot = Text("·").foregroundColor(colors.textTertiary)
                        HStack(spacing: FlareSizes.spacingXs) {
                            ForEach(Array(statuses.enumerated()), id: \.offset) { index, status in
                                if index > 0 { dot }
                                status
                            }
                            if let direct {
                                if !statuses.isEmpty { dot }
                                HStack(spacing: FlareSizes.spacing3xs) {
                                    Text(direct.action.label).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .medium))
                                    FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm).accessibilityHidden(true)
                                }.foregroundColor(colors.primaryText)
                            }
                        }
                        .accessibilityIdentifier("account-entry-foot:\(entry.id)")
                    }
                    if !pc { LazyVGrid(columns: (0..<min(2, max(1, entry.walletFields.count))).map { _ in GridItem(.flexible(), spacing: FlareSizes.spacingMd, alignment: .leading) }, alignment: .leading, spacing: FlareSizes.spacingSm) {
                        ForEach(Array(entry.walletFields.enumerated()), id: \.offset) { _, field in
                            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                                Text(field.label).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary)
                                // W-04: a status reads as its Tag; figures hide with the balance.
                                if let tag = tag(field.value, tone: field.tone, unmapped: field.unmapped, context: "account:\(field.label)") { tag }
                                else { Text(hidden ? "••••" : field.value).font(.system(size: FlareSizes.fontSizeLg * scale, weight: .medium)) }
                            }.fixedSize(horizontal: false, vertical: true)
                        }
                    } }
                    if !pc, let direct {
                        Divider().overlay(colors.borderSecondary)
                        HStack {
                            Text(direct.action.label).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .semibold))
                            Spacer(minLength: FlareSizes.spacingSm)
                            FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm).accessibilityHidden(true)
                        }.foregroundColor(colors.primaryText).padding(.top, FlareSizes.spacingXs)
                    }
                }.foregroundColor(colors.textPrimary).frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(busyActionId != nil || offline)
                .focused($focusedWallet, equals: entry.id)
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text(direct?.action.label ?? strings.accountEntryDetails))
            if !quick.isEmpty { primaryKeys(quick) }
        }.padding(FlareSizes.spacingLg).frame(maxWidth: .infinity, alignment: .leading)
            // §5.1: the overview card is radius.card on bg.primary.
            .flarePluginCard(colors)
            .onHover { hoveredWallet = $0 ? entry.id : nil }
            .overlay(shape.stroke(hoveredWallet == entry.id && busyActionId == nil ? colors.borderHover : .clear, lineWidth: 1).allowsHitTesting(false))
            .flareFocusRing(focusedWallet == entry.id, cornerRadius: FlareSizes.radiusCard, color: colors.borderSelected)
    }
    /// 5.1: another wallet under the phone's overview card — its name and currency, the balance, a chevron.
    private func walletRow(_ entry: FlareAccountEntry) -> some View {
        let caption = entry.walletFields.first { $0.tone == nil && !$0.unmapped }?.value ?? entry.walletCaption
        return Button { open(entry) } label: {
            HStack(spacing: FlareSizes.spacingMd) {
                VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                    Text(entry.walletTitle).font(.system(size: FlareSizes.fontSizeXl * scale)).foregroundColor(colors.textPrimary).lineLimit(1)
                    Text(hidden ? "••••" : caption).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Text(hidden ? "••••" : entry.amount).font(.system(size: FlareSizes.fontSize2xl * scale, weight: .semibold)).monospacedDigit()
                    .foregroundColor(colors.textPrimary)
                    .accessibilityLabel(hidden ? strings.accountBalanceHidden : entry.amount)
                FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm).foregroundColor(colors.textTertiary).accessibilityHidden(true)
            }.padding(.horizontal, FlareSizes.spacingLg).padding(.vertical, FlareSizes.spacingSm)
                .frame(minHeight: FlareSizes.touchTarget).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(busyActionId != nil || offline)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(Self.entryAction(view, entry: entry, busy: offline, handled: onAction != nil)?.action.label ?? strings.accountEntryDetails))
    }
    private var flowIntroduction: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if let step = view.presentation?.props["stepLabel"]?.stringValue, !step.isEmpty {
                Text(step).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .medium)).foregroundColor(colors.textSecondary)
            }
            if let title = view.presentation?.props["summaryTitle"]?.stringValue, !title.isEmpty { sectionHeading(title) }
            if let description = view.presentation?.props["description"]?.stringValue, !description.isEmpty {
                Text(description).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    private var ledgerIntroduction: some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if let context = view.presentation?.props["contextLabel"]?.stringValue, !context.isEmpty {
                Text(context).font(.system(size: FlareSizes.fontSizeMd * scale, weight: .medium)).foregroundColor(colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let description = view.presentation?.props["description"]?.stringValue, !description.isEmpty {
                Text(description).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    @ViewBuilder private var legacyIntroduction: some View {
        if let step = view.presentation?.props["stepLabel"]?.stringValue, !step.isEmpty {
            Text(step).font(.system(size: FlareSizes.fontSizeSm * scale, weight: .medium)).foregroundColor(colors.textSecondary)
        }
        if let title = view.presentation?.props["summaryTitle"]?.stringValue, !title.isEmpty { sectionHeading(title) }
        if let description = view.presentation?.props["description"]?.stringValue, !description.isEmpty {
            Text(description).font(.system(size: FlareSizes.fontSizeMd * scale)).foregroundColor(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let context = view.presentation?.props["contextLabel"]?.stringValue, !context.isEmpty {
            Text(context).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    private func overview(_ first: PluginViewField) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            HStack {
                Text(first.label).foregroundColor(colors.textSecondary)
                Spacer()
                eyeKey
            }
            let amount = PluginFormatRules.text(first.value, first.format, strings)
            Text(hidden ? "••••" : amount)
                .font(.system(size: FlareSizes.componentAmountHeroFontSize * scale, weight: .bold)).monospacedDigit()
                .foregroundColor(colors.textPrimary)
                .accessibilityLabel(hidden ? strings.accountBalanceHidden : amount)
                .minimumScaleFactor(0.6)
            FlareFlowLayout(spacing: FlareSizes.spacingXl, lineSpacing: FlareSizes.spacingMd) {
                ForEach(Array(view.fields.dropFirst().enumerated()), id: \.offset) { _, field in
                    VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                        Text(field.label).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary)
                        if let tag = tag(field.value, tone: field.tone, unmapped: field.unmapped, context: "account:\(field.label)") { tag }
                        else { Text(hidden ? "••••" : PluginFormatRules.text(field.value, field.format, strings)).font(.system(size: FlareSizes.fontSizeLg * scale, weight: .semibold)).foregroundColor(colors.textPrimary) }
                    }
                }
            }
        }
        .font(.system(size: FlareSizes.fontSizeMd * scale))
        .padding(FlareSizes.spacingLg).frame(maxWidth: .infinity, alignment: .leading)
        .flarePluginCard(colors)
    }
    /// 5.8: a 36 round icon by what the sign tells (money in: arrow-down on the success ground; money out: send);
    /// any other row takes the internal move's refresh, as the rows block does — recharge and withdrawal are not
    /// guessed from words.
    private func ledgerIcon(_ kind: FlareLedgerKind) -> some View {
        FlareIconImage(name: kind == .income ? "arrow-down" : kind == .spend ? "send" : "refresh", size: FlareSizes.iconSizeMd)
            .foregroundColor(kind == .income ? colors.successText : colors.textSecondary)
            .frame(width: FlareSizes.componentRecordIconSize, height: FlareSizes.componentRecordIconSize)
            .background(Circle().fill(pluginBadgeGround(kind == .income ? .success : .neutral, colors)))
            .accessibilityHidden(true)
    }
    private func entryRow(_ entry: FlareAccountEntry) -> some View {
        let kind = Self.ledgerKind(entry.amount)
        let masked = hidden && view.presentation?.props["maskRowAmounts"]?.boolValue == true
        let subtitle = [time(entry), entry.subtitle].filter { !$0.isEmpty }.joined(separator: " · ")
        return Button { open(entry) } label: {
            HStack(spacing: FlareSizes.spacingMd) {
                ledgerIcon(kind)
                VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                    Text(entry.titleUnmapped ? strings.pluginViewUnknownStatus : entry.title).font(.system(size: FlareSizes.fontSizeXl * scale)).foregroundColor(colors.textPrimary)
                    if !subtitle.isEmpty { Text(subtitle).font(.system(size: FlareSizes.fontSizeSm * scale)).foregroundColor(colors.textSecondary).lineLimit(2) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: FlareSizes.spacingXs) {
                    // R10: money in in the success ink with "+", money out in the primary ink with "−".
                    Text(masked ? "••••" : Self.signedAmount(entry.amount)).font(.system(size: FlareSizes.fontSize2xl * scale, weight: .semibold)).monospacedDigit()
                        .foregroundColor(kind == .income ? colors.successText : colors.textPrimary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(masked ? strings.accountBalanceHidden : Self.signedAmount(entry.amount))
                    ForEach(Array(entry.statuses.enumerated()), id: \.offset) { _, status in
                        tag(status.text, tone: status.tone, unmapped: status.unmapped, context: "account:\(entry.block.columns.first?.label ?? "")")
                    }
                }.frame(maxWidth: .infinity, alignment: .trailing)
            // 5.8: a record row is 64 high, without a chevron (the row itself opens it).
            }.padding(.vertical, FlareSizes.spacingSm).frame(minHeight: FlareSizes.componentRecordRowHeight)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(busyActionId != nil || offline)
    }
    private func detailLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: FlareSizes.spacingMd) {
            Text(label).foregroundColor(colors.textSecondary)
            Spacer(minLength: FlareSizes.spacingMd)
            Text(value).foregroundColor(colors.textPrimary).multilineTextAlignment(.trailing).textSelection(.enabled)
        }.font(.system(size: FlareSizes.fontSizeMd * scale)).padding(.vertical, FlareSizes.spacingSm)
    }
    private func detailTag(_ label: String, _ tag: PluginBadgeView) -> some View {
        HStack { Text(label).foregroundColor(colors.textSecondary); Spacer(); tag }
            .font(.system(size: FlareSizes.fontSizeMd * scale)).padding(.vertical, FlareSizes.spacingSm)
    }
    private func detail(_ entry: FlareAccountEntry) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                HStack {
                    Text((view.presentation?.props["detailTitle"]?.stringValue ?? view.presentation?.props["sectionTitle"]?.stringValue ?? strings.accountEntryDetails)).font(.system(size: FlareSizes.fontSizeLg * scale, weight: .semibold))
                    Spacer()
                    IconButtonView(icon: "close", accessibilityLabel: strings.close, disabled: busyActionId != nil) { selected = nil }
                }
                if let label = entry.block.columns.first?.label, !label.isEmpty { Text(label).foregroundColor(colors.textSecondary).frame(maxWidth: .infinity) }
                // 5.9: the amount reads like a result's, 32/700 and tabular.
                Text(hidden && view.presentation?.props["maskRowAmounts"]?.boolValue == true ? "••••" : entry.amount)
                    .font(.system(size: FlareSizes.componentAmountHeroFontSize * scale, weight: .bold)).monospacedDigit()
                    .foregroundColor(Self.ledgerKind(entry.amount) == .income ? colors.successText : colors.textPrimary)
                    .frame(maxWidth: .infinity).padding(.vertical, FlareSizes.spacingMd)
                if let badge = entry.row.badge,
                   let tag = tag(badge.text, tone: badge.tone, unmapped: badge.unmapped, context: "account:\(entry.block.columns.first?.label ?? "")") {
                    detailTag(view.presentation?.props["rowBadgeLabel"]?.stringValue ?? strings.accountType, tag)
                }
                ForEach(Array(entry.row.cells.enumerated().dropFirst()), id: \.offset) { index, cell in
                    let column = entry.block.columns.indices.contains(index) ? entry.block.columns[index] : nil
                    if let tag = tag(cell.text, tone: cell.tone, unmapped: cell.unmapped, context: "account:\(column?.label ?? "")") {
                        detailTag(column?.label ?? "", tag)
                    } else {
                        detailLine(column?.label ?? "", column?.format == .time && cell.timeMs != nil
                                   ? PluginViewFormat.dateTime(cell.timeMs!, nowMs: PluginViewClock.system.now(), strings, utcOffsetMinutes: nil) : cell.text)
                    }
                }
                detailLine(view.presentation?.props["rowKeyLabel"]?.stringValue ?? strings.accountEntryId, entry.row.key)
                actions(projection(actions: entry.block.actions.filter { action in entry.row.actions.contains { $0.id == action.id } }), entry: entry, showError: true)
            }.padding(FlareSizes.spacingLg)
        }
    }
}
