import SwiftUI

/// Plugin card — the core SDK's resolved plugin view drawn as a kit business card. Spec: Message/PluginView
/// (`PluginView`). Render facts follow `spec/plugin-view-vectors.json`.
///
/// No plugin code, path or URL is executed: actions go out as opaque ids with the viewer's selection or form values
/// (`onAction(id, payload)`) and the host invokes them.
/// - Shell: card width ``FlareSizes/componentRichCardWidth`` (within the parent), radius lg, a hairline border and the
///   card shadow; the title row carries `icon` (a kit icon name). `embedded` drops the shell and the title row (the
///   detail sheet); `inset` ``PluginViewInset/sheet`` pads the view like ``PluginFormView`` (spacing md on top, lg at
///   the sides, xl at the bottom), so it goes straight into a kit bottom sheet, and ``PluginViewInset/sheetTop`` does
///   the same without the bottom inset for a view with more of the sheet under it (a preface above the form). The
///   inset pads every state: the embedded body, available or not, and a card shell kept in a sheet (around it).
///   `available` false shows only the title (embedded, which has no title row: as one line of secondary text).
/// - Actions: style danger → the danger key, primary → the primary key, else the secondary key. `confirm` asks in the
///   kit DangerConfirm first; `form` collects ``PluginFormView`` in a kit bottom sheet, whose submit emits
///   `onAction(id, {formValues})`.
/// - Choices: a single choice submits on tap; a multiple choice toggles a draft submitted by a key named after the
///   block's action. The submitted options show at once and revert when `error` turns non-empty; a new `view`
///   settles them. A multiple choice with `maxSelections` holds back every other option once the draft is full (the
///   ticked ones still untick), submits only a draft within the limit and leads its footer with "最多选 n 项".
/// - Badges: an entry or a row with a `badge` draws it as a kit tag in its tone (entries: after the name and the me
///   tag, before the text; rows: before the first cell).
/// - Rows (a plugin page's list): one item per key — the badge and the first cell, the other cells joined with
///   " · ", and the row's action keys, which run like the footer keys and carry the row (`onAction(id, {row})`).
/// - Settling: the host increments `settleToken` once per finished action, after setting that result's `error` and
///   `formErrors`. A clean result closes the submitted form and keeps an optimistic choice marked until the new
///   view; an error reverts the choice (an open form stays and shows it); form errors keep the form open with them
///   (a choice it carries reverts). `busyActionId` leaving the action settles the same way as a fallback; a host that
///   sets and clears it within one update settles only through the token.
/// - `busy` disables everything; `busyActionId` too, and spins that action's key. `error` shows at the card's foot.
/// - People and entries name users through `resolveUser`; without an answer the avatar draws initials and the name is
///   the id's last 4 characters. "See all" (entries with more) calls `onOpenDetail`; the host opens
///   ``PluginDetailSheetView``. A view with a detail that no entries block offers gets a full-width quiet "view
///   details" key under the action keys (not embedded, and only with `onOpenDetail`), disabled while busy.
/// - Time is formatted in the device zone (`pluginViewDateTimeFormat`); a countdown redraws every second under an hour
///   and every minute otherwise.
/// - Menu actions (`view.menuActions`, the plugin's `placement: "menu"`): the title row ends with a ⋯ key
///   (`pluginViewMore`) that opens the kit ``ActionMenuView`` with one item per action (danger in the error colour);
///   an item runs exactly like a key (confirm, then form, then `onAction(id, {})`); busy disables it. An embedded view
///   has no title row: its menu actions are keys after the footer actions.
/// - Grouped entries: a header row ("火锅 · 3 票 · 38%") before each entry that opens a group; an entry of the viewer
///   (`viewerId`) carries the "我" tag.
/// - Unavailable (`available` false): the title and one reason line, led by the envelope's `displayName`
///   ("投票 · 插件已停用"). A read-only copy (``PluginUnavailableReason/unboundCopy``) draws its content with nothing
///   that acts, and closes with "副本，仅供查看".
/// - The shell is the message's card surface: the timeline draws no bubble around it. A quoting card's quote sits
///   inside the shell, above the title row (``FlareMessageCardQuoteSlot``).
/// - Upgrade required (``PluginUnavailableReason/upgradeRequired``): the title and ``FlarePluginUpgradeNotice`` (card)
///   instead of the reason line — "更新应用后查看" and "去更新" when `upgradeStatus` says a build is offered and the host
///   passes `onUpdate`, else only the copy.
/// - Vocabulary 2 blocks (``PluginBlocksExtra``): a section's blocks under its collapsible label; stats; a chart; an
///   image the host resolves (`resolveImage`, never a URL in the view); a QR code whose refresh key hands the host the
///   query (`onQrRefresh`); a hero and a banner whose keys run like the footer keys; steps; a timeline. Fields, stats,
///   heroes and cells with a `count` or `duration` format draw compact counts and durations in the viewer's words.
/// Where a ``PluginView`` sits: the padding it gives itself, in every state.
public enum PluginViewInset: String, Sendable, CaseIterable {
    /// None: the host's surface pads it.
    case none
    /// The kit bottom sheet's insets — spacing md on top, lg at the sides, xl at the bottom (``PluginFormView``'s).
    case sheet
    /// The top of a sheet with more under it (a preface above ``PluginFormView``): md on top, lg at the sides and no
    /// bottom inset, so the next part's own top inset is the gap.
    case sheetTop
}

/// Visual arrangement only. Every arrangement uses the same guarded action/form runner. `page` is the plugin page's
/// archetype layout (R2 of docs/plugin-experience.md, ``PluginExperienceRules/places(_:embedded:inlineFormActionId:)``):
/// overview quick keys and list cards, a task's bar, a records page's header key and command row, the danger card.
public enum PluginViewActionLayout: Sendable { case inline, compact, list, page }

public struct PluginView: View {
    let view: PluginViewModel
    private let icon: String?
    private let displayName: String?
    private let viewerId: String?
    let busy: Bool
    let busyActionId: String?
    let error: String?
    private let embedded: Bool
    let inset: PluginViewInset
    private let actionLayout: PluginViewActionLayout
    private let showError: Bool
    private let labelRows: Bool
    private let inlineFormActionId: String?
    private let inlineFormTitle: String?
    private let inlineFormDescription: String?
    private let resolveUser: (@Sendable (String) async -> PluginUser?)?
    let members: [PluginMember]
    private let membersLoading: Bool
    private let membersRevision: Int
    private let membersError: String?
    private let onMemberSearch: ((String) -> Void)?
    private let onMembersRetry: (() -> Void)?
    let formErrors: [PluginFormError]
    let settleToken: Int
    private let fileStates: [String: PluginFileState]
    private let onFileAction: ((PluginFileAction) -> Void)?
    let onAction: ((String, PluginActionPayload) -> Void)?
    private let onOpenDetail: (() -> Void)?
    private let upgradeStatus: PluginUpgradeStatus?
    private let upgradeBusy: Bool
    private let onUpdate: (() -> Void)?
    private let resolveImage: (@Sendable (PluginImageSource) async -> URL?)?
    private let onQrRefresh: ((PluginQrRefresh) -> Void)?
    private var locationStates: [String: PluginLocationState] = [:]
    private var onLocationAction: ((PluginLocationAction) -> Void)?
    private var protectedMedia: [String: PluginProtectedMediaState] = [:]
    private var onProtectedMediaRead: ((PluginProtectedMediaRead) -> Void)?
    /// R8: offline keeps the view and disables every action.
    var offline = false
    /// R7: the result block's done key.
    var onDone: (() -> Void)?
    private let clock: PluginViewClock
    @State private var references = false
    /// A host drawing the task bar's keys itself (the account view's setup key) takes them on a pointer too.
    @Environment(\.flarePluginHoistsBar) var hoistsBar
    @State private var interaction = PluginChoicesInteraction()
    @State private var users: [String: PluginUser]
    @State private var confirming: PluginActionRun?
    @State private var formRun: PluginActionRun?
    /// A page action's native target handed to the form holding its `into` input.
    @State private var nativeRequest: PluginNativeIntoRequest?
    @State private var formSubmitted = false
    @State private var inlineForm = PluginInlineFormState()
    /// The row whose key last went out: `busyActionId` spins that row's key, not every row's.
    @State private var activeRow: String?
    /// The host's signals as last seen, so a change is compared whole.
    @State private var host: PluginHostSignal
    @ScaledMetric(relativeTo: .body) var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) var strings
    /// R3: the plugin and page a development warning names (set by ``FlarePluginPage``).
    @Environment(\.flarePluginScope) var scope

    /// - Parameters:
    ///   - displayName: The card envelope's `displayName` (the plugin's name): it leads the unavailable reason line.
    ///   - viewerId: The viewer's user id: entries of that user carry the "我" tag.
    ///   - showError: Hide only the outer banner; the original error still settles and validates an active form.
    ///   - inlineFormTitle: Optional heading immediately before an eligible inline form; also bounds it to the primary pane width.
    ///   - inlineFormDescription: Optional supporting text under that heading. Blank metadata keeps the existing form layout.
    ///   - upgradeStatus: `update.plugin_upgrade_status` for `view.minBuild`, on an upgrade-required view.
    ///   - onUpdate: Opens the update flow (``FlarePluginUpgradeNotice``).
    ///   - resolveImage: The address of an image block's picture (a package asset or a private upload); nil: none.
    ///   - onQrRefresh: A QR block's refresh key: the host runs the query and passes back a view with the fresh code.
    ///   - locationStates: Location inputs: the host's fix, a running locate or a failure, by input id.
    ///   - onLocationAction: A location input's locate or clear key: the host runs the page's locationOnce action into
    ///     the input and passes its fix back in `locationStates`; on clear it drops that input's state.
    ///   - protectedMedia: What the host has for each protected media item, by item id: the read's address (the
    ///     server's https grant address), a running read or a failure.
    ///   - onProtectedMediaRead: A protected media read (with its reason when the block asks one): the host runs and
    ///     audits it, then fills `protectedMedia` with ``FlarePluginProtectedMedia/url(result:urlPath:)``.
    public init(view: PluginViewModel, icon: String? = nil, displayName: String? = nil, viewerId: String? = nil,
                busy: Bool = false, busyActionId: String? = nil,
                error: String? = nil, embedded: Bool = false, inset: PluginViewInset = .none,
                actionLayout: PluginViewActionLayout = .inline,
                showError: Bool = true,
                labelRows: Bool = false,
                inlineFormActionId: String? = nil,
                inlineFormTitle: String? = nil,
                inlineFormDescription: String? = nil,
                resolveUser: (@Sendable (String) async -> PluginUser?)? = nil, members: [PluginMember] = [], membersLoading: Bool = false, membersRevision: Int = 0, membersError: String? = nil,
                onMemberSearch: ((String) -> Void)? = nil, onMembersRetry: (() -> Void)? = nil,
                formErrors: [PluginFormError] = [], settleToken: Int = 0,
                fileStates: [String: PluginFileState] = [:], onFileAction: ((PluginFileAction) -> Void)? = nil,
                onAction: ((String, PluginActionPayload) -> Void)? = nil, onOpenDetail: (() -> Void)? = nil,
                upgradeStatus: PluginUpgradeStatus? = nil, upgradeBusy: Bool = false, onUpdate: (() -> Void)? = nil,
                resolveImage: (@Sendable (PluginImageSource) async -> URL?)? = nil,
                onQrRefresh: ((PluginQrRefresh) -> Void)? = nil,
                locationStates: [String: PluginLocationState] = [:],
                onLocationAction: ((PluginLocationAction) -> Void)? = nil,
                protectedMedia: [String: PluginProtectedMediaState] = [:],
                onProtectedMediaRead: ((PluginProtectedMediaRead) -> Void)? = nil,
                offline: Bool = false, onDone: (() -> Void)? = nil) {
        self.init(view: view, icon: icon, displayName: displayName, viewerId: viewerId, busy: busy,
                  busyActionId: busyActionId, error: error, embedded: embedded,
                  inset: inset, actionLayout: actionLayout, showError: showError, labelRows: labelRows, inlineFormActionId: inlineFormActionId, inlineFormTitle: inlineFormTitle, inlineFormDescription: inlineFormDescription, resolveUser: resolveUser, members: members, membersLoading: membersLoading, membersRevision: membersRevision, membersError: membersError, onMemberSearch: onMemberSearch, onMembersRetry: onMembersRetry,  formErrors: formErrors,
                  settleToken: settleToken, fileStates: fileStates, onFileAction: onFileAction, onAction: onAction, onOpenDetail: onOpenDetail, clock: .system, users: [:],
                  upgradeStatus: upgradeStatus, upgradeBusy: upgradeBusy, onUpdate: onUpdate, resolveImage: resolveImage,
                  onQrRefresh: onQrRefresh)
        self.locationStates = locationStates; self.onLocationAction = onLocationAction
        self.protectedMedia = protectedMedia; self.onProtectedMediaRead = onProtectedMediaRead
        self.offline = offline; self.onDone = onDone
    }

    /// This view as a page's body (how ``FlarePluginPage`` passes its own on): offline and the result's done key.
    func pageState(offline: Bool, onDone: (() -> Void)?) -> PluginView {
        var copy = self
        copy.offline = offline; copy.onDone = onDone
        return copy
    }

    /// This view with the host's capability state: location inputs and protected media (how ``FlarePluginPage``
    /// passes its own on).
    func hostCapabilities(locationStates: [String: PluginLocationState],
                          onLocationAction: ((PluginLocationAction) -> Void)?,
                          protectedMedia: [String: PluginProtectedMediaState],
                          onProtectedMediaRead: ((PluginProtectedMediaRead) -> Void)?) -> PluginView {
        var copy = self
        copy.locationStates = locationStates; copy.onLocationAction = onLocationAction
        copy.protectedMedia = protectedMedia; copy.onProtectedMediaRead = onProtectedMediaRead
        return copy
    }

    /// The card at a fixed clock and with users already resolved — how the tests pin `now`, the zone and names.
    init(view: PluginViewModel, icon: String?, displayName: String? = nil, viewerId: String? = nil, busy: Bool,
         busyActionId: String?, error: String?, embedded: Bool,
         inset: PluginViewInset = .none, actionLayout: PluginViewActionLayout = .inline,
         showError: Bool = true,
         labelRows: Bool = false,
         inlineFormActionId: String? = nil,
         inlineFormTitle: String? = nil,
         inlineFormDescription: String? = nil,
         resolveUser: (@Sendable (String) async -> PluginUser?)?,
         members: [PluginMember], membersLoading: Bool = false, membersRevision: Int = 0, membersError: String? = nil,
                onMemberSearch: ((String) -> Void)? = nil, onMembersRetry: (() -> Void)? = nil, formErrors: [PluginFormError], settleToken: Int = 0,
         fileStates: [String: PluginFileState] = [:], onFileAction: ((PluginFileAction) -> Void)? = nil,
         onAction: ((String, PluginActionPayload) -> Void)?, onOpenDetail: (() -> Void)?, clock: PluginViewClock,
         users: [String: PluginUser], upgradeStatus: PluginUpgradeStatus? = nil, upgradeBusy: Bool = false,
         onUpdate: (() -> Void)? = nil, resolveImage: (@Sendable (PluginImageSource) async -> URL?)? = nil,
         onQrRefresh: ((PluginQrRefresh) -> Void)? = nil) {
        self.upgradeStatus = upgradeStatus; self.upgradeBusy = upgradeBusy; self.onUpdate = onUpdate
        self.resolveImage = resolveImage; self.onQrRefresh = onQrRefresh
        self.view = view; self.icon = icon; self.displayName = displayName; self.viewerId = viewerId
        self.busy = busy; self.busyActionId = busyActionId; self.error = error
        self.embedded = embedded; self.inset = inset; self.resolveUser = resolveUser; self.members = members
        self.membersLoading = membersLoading; self.membersRevision = membersRevision; self.membersError = membersError
        self.onMemberSearch = onMemberSearch; self.onMembersRetry = onMembersRetry
        self.actionLayout = actionLayout
        self.showError = showError
        self.labelRows = labelRows
        self.inlineFormActionId = inlineFormActionId
        self.inlineFormTitle = inlineFormTitle
        self.inlineFormDescription = inlineFormDescription
        self.formErrors = formErrors; self.settleToken = settleToken
        self.fileStates = fileStates; self.onFileAction = onFileAction
        self.onAction = onAction; self.onOpenDetail = onOpenDetail; self.clock = clock
        self._users = State(initialValue: users)
        self._host = State(initialValue: PluginHostSignal(busy: busy, busyActionId: busyActionId, error: error,
                                                          formErrors: formErrors, settleToken: settleToken))
    }

    /// The padding of `inset` (spec rules.inset): sheet is the bottom sheet's (``PluginFormView``'s), sheetTop the same
    /// without the bottom one, none nothing. It goes around whatever the view draws, the card shell included.
    static func insetPadding(_ inset: PluginViewInset) -> EdgeInsets {
        switch inset {
        case .none: return EdgeInsets()
        case .sheet:
            return EdgeInsets(top: FlareSizes.spacingMd, leading: FlareSizes.spacingLg, bottom: FlareSizes.spacingXl,
                              trailing: FlareSizes.spacingLg)
        case .sheetTop:
            return EdgeInsets(top: FlareSizes.spacingMd, leading: FlareSizes.spacingLg, bottom: 0,
                              trailing: FlareSizes.spacingLg)
        }
    }

    /// What the host reports now, compared whole on every change.
    private var hostSignal: PluginHostSignal {
        PluginHostSignal(busy: busy, busyActionId: busyActionId, error: error, formErrors: formErrors,
                         settleToken: settleToken)
    }

    /// Every action, choice and submit waits while the card or one of its actions is busy; a read-only copy never acts.
    private var processing: Bool { busy || busyActionId != nil || inlineForm.pending }
    var locked: Bool { processing || view.readOnly || offline }

    /// An action whose form can show in place: every input it draws (block-bound ones left out, R6.1) is known and
    /// none is a password.
    static func inlineAction(_ view: PluginViewModel, id: String?, hasAction: Bool) -> PluginViewAction? {
        guard view.available, !view.readOnly, hasAction, let id,
              let action = view.actions.first(where: { $0.id == id }), action.confirm?.isEmpty != false,
              let form = action.form, !form.isEmpty else { return nil }
        let bound = PluginExperienceRules.boundInputs(view)
        let drawn = form.filter { !bound.contains($0) }
        let inputs = PluginExperienceRules.drawnInputs(view, action)
        return !drawn.isEmpty && inputs.count == drawn.count && !inputs.contains(where: { $0.kind == .password })
            ? action : nil
    }
    private var inlineAction: PluginViewAction? { Self.inlineAction(view, id: inlineFormActionId, hasAction: onAction != nil) }

    static func inlineHeading(_ value: String?) -> String? {
        value.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The keys of the action row: the footer actions, and on an embedded view (no title row) the menu actions.
    static func actionRow(_ view: PluginViewModel, embedded: Bool) -> [PluginViewAction] {
        guard !view.readOnly else { return [] }
        return view.actions + (embedded ? view.menuActions : [])
    }

    /// The ⋯ key is on the title row: a card (not embedded) with menu actions, or more than three footer actions
    /// (R2.4: the fourth on go to the menu after the menu actions).
    static func showsMenuKey(_ view: PluginViewModel, embedded: Bool) -> Bool {
        !embedded && view.available && !view.readOnly
            && !PluginExperienceRules.places(view, embedded: false, inlineFormActionId: nil).menu.isEmpty
    }

    /// Where this view's actions draw (R2); a status card's key leaves its other places.
    var places: PluginActionPlaces {
        let places = PluginExperienceRules.places(view, embedded: embedded, inlineFormActionId: inlineAction?.id)
        var drawn = statusCardKey.map { key in places.removing(key.id) } ?? places
        // The page's own form submits through its own key (pinned on touch), never a second launcher.
        if pageLayout, let inline = inlineAction { drawn = drawn.removing(inline.id) }
        return drawn
    }

    var pageLayout: Bool { embedded && actionLayout == .page && view.available && !view.readOnly }

    /// The status card's primary key (6.1), on a page that draws one.
    var statusCardKey: PluginViewAction? {
        guard embedded, actionLayout == .page, PluginExperienceRules.statusCard(view) else { return nil }
        return PluginExperienceRules.topLevelActions(view, embedded: true)
            .first { PluginExperienceRules.role($0) == .primary }
    }

    private var formPending: Bool {
        guard let formRun else { return false }
        return busy || busyActionId == formRun.action.id
    }

    private var failure: String? { error.flatMap { $0.isEmpty ? nil : $0 } }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let reason = PluginViewFormat.reasonLine(view, displayName: displayName, strings)
        let places = self.places
        // A card's footer holds its first three actions (R2.4); a page draws its places; the account view keeps its
        // own arrangement.
        // An unbound copy draws no keys at all.
        let keys = view.readOnly ? [] : !embedded ? places.footer
            : pageLayout ? [] : Self.actionRow(view, embedded: embedded).filter { $0.id != inlineAction?.id }
        let special = flareHasResolvedPresentation(view)
        let formTitle = Self.inlineHeading(inlineFormTitle)
        let formDescription = Self.inlineHeading(inlineFormDescription)
        // R1: a page's blocks are 16 apart (a card keeps its tighter rhythm).
        let content = VStack(alignment: .leading, spacing: special ? 0 : embedded ? FlareSizes.spacingLg : FlareSizes.spacingMd) {
            if !embedded && !special {
                header(colors)
            } else if !view.available, !view.title.isEmpty {
                // No title row: an unavailable view still says what it was.
                Text(view.title)
                    .font(.system(size: FlareSizes.fontSizeMd * textScale))
                    .foregroundColor(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if view.upgradeRequired {
                FlarePluginUpgradeNotice(variant: .card, status: upgradeStatus, busy: upgradeBusy, onUpdate: onUpdate)
            } else if !view.available, let reason {
                Text(reason)
                    .font(.system(size: FlareSizes.fontSizeMd * textScale))
                    .foregroundColor(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if special {
                ResolvedPresentationView(view: view, busy: processing, disabled: offline,
                    onRequest: { id in if let action = view.actions.first(where: { $0.id == id }) { run(action, PluginActionPayload()) } })
                if view.readOnly, let reason { copyCaption(reason, colors) }
            } else if view.available, pageLayout, let result = PluginExperienceRules.resultBlock(view) {
                resultView(result)
            } else if view.available {
                let card = pageLayout && PluginExperienceRules.statusCard(view)
                if card { statusCardView(colors) }
                let fields = card ? Self.statusCardRest(view).fields : view.fields
                if !fields.isEmpty { PluginFieldRows(fields: fields) }
                let skipped = (card ? Self.statusCardRest(view).skipped : [])
                let quickAt = pageLayout ? Self.quickIndex(view) : nil
                ForEach(Array(view.blocks.enumerated()), id: \.offset) { index, block in
                    if index == quickAt {
                        // R2.1: the overview card — the hero or stats with the quick keys at its foot.
                        VStack(alignment: .leading, spacing: FlareSizes.spacingLg) {
                            blockView(block, at: index)
                            if !places.quick.isEmpty { quickRow(places.quick, colors) }
                        }
                        .padding(FlareSizes.spacingLg)
                        .flarePluginCard(colors)
                    } else if !skipped.contains(index) {
                        blockView(block, at: index)
                    }
                }
                if let action = inlineAction {
                    VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                        if let title = formTitle {
                            Text(title).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold))
                                .foregroundColor(colors.textPrimary).fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                        }
                        if let description = formDescription {
                            Text(description).font(.system(size: FlareSizes.fontSizeMd * textScale))
                                .foregroundColor(colors.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                    // R2.5: the key spins only while this form's own action runs; offline, another action or a
                    // read-only view only disable it.
                    let running = busy || busyActionId == action.id || inlineForm.pending
                    PluginFormView(inputs: PluginExperienceRules.drawnInputs(view, action), errors: inlineForm.submitted ? formErrors : [],
                                   submitLabel: action.label, busy: running, disabled: locked && !running, error: failure, members: members, membersLoading: membersLoading, membersRevision: membersRevision, membersError: membersError, onMemberSearch: onMemberSearch, onMembersRetry: onMembersRetry,  embedded: true,
                                   fileStates: fileStates, onFileAction: onFileAction,
                                   locationStates: locationStates, onLocationAction: onLocationAction,
                                   nativeRequest: nativeRequest,
                                   pinSubmit: pageLayout && !FlarePluginPage.refreshKeyInHeader, onSubmit: { values in
                        guard !locked, Self.inlineAction(view, id: action.id, hasAction: onAction != nil) != nil,
                              inlineForm.begin(action.id) else { return }
                        emit(PluginActionRun(action: action, payload: .empty, block: nil), formValues: values)
                    }).id("\(action.id)/\(inlineForm.revision)")
                    // R6: the form column is at most 560, at the leading side.
                    }.frame(maxWidth: FlareSizes.componentFormColumnWidth, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if pageLayout {
                    pagePlaces(places, colors)
                } else if !keys.isEmpty {
                    VStack(spacing: FlareSizes.spacing2xs) {
                        if !embedded { Rectangle().fill(colors.borderSecondary).frame(height: 1) }
                        if actionLayout == .list {
                            VStack(spacing: 0) {
                                ForEach(Array(keys.enumerated()), id: \.element.id) { index, action in
                                    if index > 0 { Divider() }
                                    listAction(action, colors)
                                }
                                if let onOpenDetail, PluginViewFormat.showsDetailKey(view, embedded: embedded) { detailKey(onOpenDetail) }
                            }
                        } else {
                        FlareFlowLayout(spacing: actionLayout == .compact ? FlareSizes.spacingSm : FlareSizes.spacingMd, lineSpacing: FlareSizes.spacingSm,
                                        trailingLast: onOpenDetail != nil && PluginViewFormat.showsDetailKey(view, embedded: embedded),
                                        constrainSubviews: true) {
                            actionKeys(keys)
                            if let onOpenDetail, PluginViewFormat.showsDetailKey(view, embedded: embedded) {
                                detailKey(onOpenDetail)
                            }
                        }
                        }
                    }
                }
                // R2.5: why a footer key is off, under the keys.
                ForEach(keys.filter { $0.disabledReason != nil }) { action in
                    PluginCaption(text: action.disabledReason ?? "")
                }
                if view.readOnly, let reason { copyCaption(reason, colors) }
            }
            if showError, inlineAction == nil, let failure {
                StatusBannerView(text: failure, tone: .danger)
            }
        }
        // A resolved presentation in the timeline (a red packet card) keeps its own width, so the message row can put an
        // own card at the trailing edge (as Compose, Vue); everything else fills its place.
        .frame(maxWidth: actionLayout == .compact || (special && !embedded) ? nil : .infinity, alignment: .leading)
        Group {
            if embedded || special {
                content
            } else {
                let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg, style: .continuous)
                VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
                    // A quoting card's quote, inside the shell above the title row.
                    FlareMessageCardQuoteSlot()
                    content
                }
                .padding(FlareSizes.spacingMd)
                .frame(maxWidth: FlareSizes.componentRichCardWidth, alignment: .leading)
                .background(shape.fill(colors.bgPrimary))
                // Decoration only: the hairline must not take the taps meant for the card's keys.
                .overlay(shape.stroke(colors.borderSecondary.opacity(0.6), lineWidth: 1).allowsHitTesting(false))
            }
        }
        // Every state takes the inset; a card shell kept in a sheet takes it around the shell.
        .padding(Self.insetPadding(inset))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(view.title)
        .flareBottomSheet(item: $confirming, title: confirming?.action.label, titleHidden: true) { request in
            DangerConfirmView(title: request.action.label, description: request.action.confirm ?? "", target: "",
                              confirmText: request.action.label,
                              onConfirm: { confirming = nil; proceed(request) }, onCancel: { confirming = nil })
        }
        // R6: up to four plain fields in a sheet; a longer form (or files, documents, members) as a page.
        .flareBottomSheet(item: formRunBinding(.sheet), title: formRun?.action.label, dismissible: !formPending) { request in
            actionForm(request, page: false)
        }
        .flareFullScreen(item: formRunBinding(.page), label: formRun?.action.label, dismissible: !formPending) { request in
            PluginPageFormLayer(title: request.action.label, onClose: { if !formPending { formRun = nil; formSubmitted = false } }) {
                actionForm(request, page: true)
            }
        }
        // R8: an open action form shows that action's failure itself; the page keeps no second banner behind it (as Vue).
        .preference(key: PluginFormOpenKey.self, value: formRun != nil)
        // A custom presentation or a result draws its own keys: nothing goes to the page's header or bar.
        .preference(key: PluginPageChromeKey.self,
                    value: !pageLayout || special ? nil
                        : PluginExperienceRules.resultBlock(view) != nil ? resultChrome : pageChrome(places))
        .onChange(of: view) { _ in interaction.viewChanged() }
        .onChange(of: inlineAction?.id) { _ in inlineForm = PluginInlineFormState() }
        // A native request belongs to the form it was handed to: a later form starts without it.
        .onChange(of: formRun == nil) { closed in if closed { nativeRequest = nil } }
        // Every host signal arrives in one value (`next`), so an error set in the same update as the settle is read.
        .onChange(of: hostSignal) { next in hostChanged(to: next) }
        .task(id: PluginViewFormat.userIds(in: view)) { await resolve(PluginViewFormat.userIds(in: view)) }
    }

    // MARK: Parts

    private func copyCaption(_ reason: String, _ colors: FlareColors) -> some View {
        Text(reason)
            .font(.system(size: FlareSizes.fontSizeSm * textScale))
            .foregroundColor(colors.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func header(_ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacingXs) {
            if let icon, flareIconNames.contains(icon) {
                FlareIconImage(name: icon, size: FlareSizes.iconSizeSm * textScale, weight: .semibold)
                    .foregroundColor(colors.primaryText)
                    .accessibilityHidden(true)
            }
            // R5 (spec cardHeader): icon, the title taking the rest of the row on one line, then details and ⋯.
            Text(view.title)
                .font(.system(size: FlareSizes.fontSizeSm * textScale, weight: .medium))
                .foregroundColor(colors.textSecondary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let onOpenDetail, places.footer.isEmpty,
               PluginViewFormat.showsDetailKey(view, embedded: embedded) {
                headDetailKey(onOpenDetail, colors)
                    .padding(.leading, FlareSizes.spacingXs)
            }
            if Self.showsMenuKey(view, embedded: embedded) {
                menuKey(colors)
            }
        }
    }

    /// R5: the head's details key — 13 secondary text and a 16 chevron, a 44 target.
    private func headDetailKey(_ open: @escaping () -> Void, _ colors: FlareColors) -> some View {
        Button(action: open) {
            HStack(spacing: FlareSizes.spacing3xs) {
                Text(strings.pluginViewDetail).font(.system(size: FlareSizes.fontSizeMd * textScale))
                FlareIconImage(name: "chevron-right", size: FlareSizes.iconSizeSm, weight: .semibold)
                    .accessibilityHidden(true)
            }
            .foregroundColor(colors.textSecondary)
            .flareTouchTarget()
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .fixedSize()
    }

    /// The menu actions as kit menu items, in order; style danger in the error colour.
    static func menuItems(_ view: PluginViewModel) -> [FlareActionItem] {
        view.menuActions.map { FlareActionItem(id: $0.id, label: $0.label, danger: $0.style == .danger) }
    }

    /// The ⋯ key at the end of the title row (R5: IconButton sm, 30 with a 16 glyph): the kit action menu of the menu
    /// actions.
    private func menuKey(_ colors: FlareColors) -> some View {
        let side = FlareControlSize.sm.square
        let menu = places.menu
        return ActionMenuView(items: menu.map { FlareActionItem(id: $0.id, label: $0.label, danger: $0.style == .danger) },
                              accessibilityLabel: strings.pluginViewMore,
                              onSelect: { id in
                                  guard let action = menu.first(where: { $0.id == id }) else { return }
                                  run(action, .empty)
                              }) {
            FlareIconImage(name: "more", size: FlareControlSize.sm.glyph * textScale, weight: .medium)
                .foregroundColor(colors.textSecondary)
                .frame(width: side, height: side)
                .flareTouchTarget()
        }
        .disabled(locked || onAction == nil)
        .opacity(locked || onAction == nil ? FlareOpacity.disabled : 1)
        // The title row keeps the glyph's size; the 44pt around it takes the tap.
        .flareCompactLayout(width: side, height: side)
    }

    @ViewBuilder private func blockView(_ block: PluginBlock, at index: Int) -> some View {
        switch block {
        case .text(let text): PluginTextBlockView(block: text)
        case .fields(let fields): PluginFieldRows(fields: fields.fields)
        case .choices(let choices):
            PluginChoicesBlockView(
                block: choices,
                shown: interaction.shown(choices, at: index),
                capped: Set(choices.options.map(\.index).filter { interaction.capped(choices, at: index, option: $0) }),
                interactive: onAction != nil && !view.readOnly && interaction.isInteractive(choices, at: index, locked: locked),
                submitEnabled: interaction.submitEnabled(choices, at: index),
                submitLoading: choices.action.map { $0.id == busyActionId } ?? false,
                onPick: { pick(choices, at: index, option: $0) },
                onSubmit: { submitDraft(choices, at: index) }
            )
        case .entries(let entries):
            PluginEntriesBlockView(block: entries, users: users, viewerId: viewerId,
                                   onSeeAll: view.readOnly ? nil : onOpenDetail)
        case .people(let people): PluginPeopleBlockView(block: people, users: users)
        case .status(let status): PluginStatusBlockView(block: status)
        case .progress(let progress): PluginProgressBlockView(block: progress)
        case .time(let time): PluginTimeBlockView(block: time, clock: clock)
        case .divider: PluginDivider()
        case .note(let note): PluginNoteBlockView(block: note)
        case .rows(let rows):
            PluginRowsBlockView(block: rows, clock: clock, busyActionId: busyActionId, activeRow: activeRow,
                                enabled: onAction != nil && !view.readOnly && !locked, labelRows: labelRows,
                                pageRows: embedded && actionLayout == .page, users: users,
                                emptyAction: emptyCreate.map { action in AnyView(placeKey(action, variant: .primary)) }) { key, row in
                run(key.action, PluginActionPayload(row: PluginRowRef(key: row.key, input: key.input)))
            }
        case .section(let section):
            // A child's position keys its choices state apart from the top-level blocks'.
            PluginSectionBlockView(block: section) { child, block in
                AnyView(blockView(block, at: Self.sectionChildIndex(section: index, child: child)))
            }
            // R1: on a page a group starts 24 after what comes before it (16 + 8).
            .padding(.top, embedded && index > 0 ? FlareSizes.spacing2xl - FlareSizes.spacingLg : 0)
        case .stats(let stats): PluginStatsBlockView(block: stats)
        case .chart(let chart): PluginChartBlockView(block: chart)
        case .image(let image): PluginImageBlockView(block: image, resolveImage: resolveImage)
        case .qr(let qr):
            PluginQrBlockView(block: qr, clock: clock, onRefresh: view.readOnly ? nil : onQrRefresh, disabled: locked)
        case .hero(let hero):
            PluginHeroBlockView(block: hero, busyActionId: busyActionId, disabled: locked,
                                onAction: onAction == nil || view.readOnly ? nil : { run($0, .empty) })
        case .steps(let steps): PluginStepsBlockView(block: steps)
        case .banner(let banner):
            PluginBannerBlockView(block: banner, disabled: locked,
                                  onAction: onAction == nil || view.readOnly ? nil : { run($0, .empty) })
        case .timeline(let timeline): PluginTimelineBlockView(block: timeline, clock: clock)
        case .protectedMedia(let media):
            PluginProtectedMediaBlockView(block: media, states: protectedMedia, busy: locked,
                                          onRead: view.readOnly ? nil : onProtectedMediaRead)
        case .result(let result):
            // A card or the account view: the outcome as its tag; a page draws FlareResultView instead.
            PluginStatusBlockView(block: PluginStatusBlock(text: result.title, tone: result.tone, unmapped: result.unmapped))
        }
    }

    /// The position a section's child keys its local state by: apart from every top-level position.
    static func sectionChildIndex(section: Int, child: Int) -> Int { 1000 + section * 10 + child }

    private func detailKey(_ open: @escaping () -> Void) -> some View {
        ButtonView(label: strings.pluginViewDetail, variant: .quiet, size: .sm, disabled: locked,
                   appearance: .text, action: open)
    }

    private func actionKeys(_ actions: [PluginViewAction]) -> some View {
        ForEach(actions) { action in
            ButtonView(label: action.label, variant: PluginViewFormat.variant(action),
                       size: .sm, loading: busyActionId == action.id,
                       disabled: (locked && busyActionId != action.id) || onAction == nil || action.disabledReason != nil,
                       block: actionLayout == .list,
                       // A card's footer keys are buttons (R2.4, R2.6); only the account view keeps text keys.
                       appearance: embedded && actionLayout == .inline ? .text : .standard,
                       maintainTouchTarget: true) { run(action, .empty) }
        }
    }
    /// R2.1: an action as a kit settings row — the primary text whatever its role, its icon in the leading slot, a
    /// chevron only on a destination. A danger row is centred in the error colour without a chevron (§12.3, as the
    /// page's danger card, Vue `is-danger`, Compose `PluginDangerCard`) and always asks first.
    @ViewBuilder
    private func listAction(_ action: PluginViewAction, _ colors: FlareColors) -> some View {
        let spinning = busyActionId == action.id
        let off = !spinning && (locked || onAction == nil || action.disabledReason != nil)
        if action.style == .danger {
            Button { run(action.confirm == nil ? Self.confirming(action) : action, .empty) } label: {
                Text(action.label)
                    .font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .medium))
                    .foregroundColor(colors.errorText)
                    .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTarget)
                    .overlay(alignment: .trailing) { if spinning { ProgressView().controlSize(.small) } }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(off || spinning)
            .opacity(off ? FlareOpacity.disabled : 1)
        } else {
            FlareSettingsRow(item: FlareSettingsItem(
                key: action.id, label: action.label,
                icon: action.icon.flatMap { flareIconNames.contains($0) ? $0 : nil },
                kind: !spinning && PluginExperienceRules.role(action) == .destination ? .navigation : .action,
                disabled: off),
                onSelect: { _ in run(action, .empty) })
                .overlay(alignment: .trailing) { if spinning { ProgressView().controlSize(.small) } }
        }
    }

    /// Opens a form run in the place R6 gives it: the presenter of the other place sees nothing.
    private func formRunBinding(_ placement: PluginFormPlacement) -> Binding<PluginActionRun?> {
        Binding(get: { formRun.flatMap { Self.formPlacement(view, $0.action) == placement ? $0 : nil } },
                set: { if $0 == nil { formRun = nil } })
    }

    /// An action's form: in a sheet with cancel and submit, or as a page whose submit is pinned on touch.
    private func actionForm(_ request: PluginActionRun, page: Bool) -> some View {
        PluginFormView(inputs: PluginExperienceRules.drawnInputs(view, request.action), errors: formSubmitted ? formErrors : [],
                       submitLabel: request.action.label,
                       busy: formPending, error: formSubmitted ? failure : nil, members: members, membersLoading: membersLoading, membersRevision: membersRevision, membersError: membersError, onMemberSearch: onMemberSearch, onMembersRetry: onMembersRetry,
                       embedded: page,
                       fileStates: fileStates, onFileAction: onFileAction,
                       locationStates: locationStates, onLocationAction: onLocationAction,
                       nativeRequest: nativeRequest, pinSubmit: page && !FlarePluginPage.refreshKeyInHeader,
                       onSubmit: { values in formSubmitted = true; emit(request, formValues: values) },
                       onCancel: { if !formPending { formRun = nil; formSubmitted = false } })
            .pageForm()
    }

    // MARK: Behaviour

    /// The host reported: settle the optimistic choice, and close or keep a submitted form.
    private func hostChanged(to next: PluginHostSignal) {
        let old = host
        host = next
        interaction.hostChanged(from: old, to: next)
        if let action = inlineAction { inlineForm.settle(from: old, to: next, actionId: action.id) }
        guard let formRun, formSubmitted else { return }
        if PluginSettleRules.form(from: old, to: next, actionId: formRun.action.id) == .close {
            self.formRun = nil
            formSubmitted = false
        }
    }

    private func pick(_ block: PluginChoicesBlock, at index: Int, option: Int) {
        guard let action = block.action else { return }
        guard let selection = interaction.tap(block, at: index, option: option, locked: locked) else { return }
        run(action, PluginActionPayload(selection: selection), block: index)
    }

    private func submitDraft(_ block: PluginChoicesBlock, at index: Int) {
        guard let action = block.action,
              let selection = interaction.submission(block, at: index, locked: locked) else { return }
        run(action, PluginActionPayload(selection: selection), block: index)
    }

    /// Confirm, then collect the form, then hand the action over.
    func run(_ action: PluginViewAction, _ payload: PluginActionPayload, block: Int? = nil) {
        // R2.5: a disabled action runs nothing — no confirm, no form.
        guard !locked, onAction != nil, action.disabledReason == nil else { return }
        // A native target writing `into` an input of a form on this view runs through that input's own key, so
        // the host's answer is written into the form's current scope (no earlier touch of the input needed).
        if payload.row == nil, let target = action.target {
            if takesNativeInto(target) {
                nativeRequest = PluginNativeIntoRequest(target: target)
                return
            }
            // The input belongs to another action's form that is not open (a page's capture keys beside its
            // submit): open that form and run the target through the input's key there.
            if formRun == nil, let holder = nativeIntoHolder(target, excluding: action.id) {
                nativeRequest = PluginNativeIntoRequest(target: target)
                let request = PluginActionRun(action: holder, payload: .empty, block: block)
                if case .confirm = PluginActionFlow.start(holder) { confirming = request } else { proceed(request) }
                return
            }
        }
        let request = PluginActionRun(action: action, payload: payload, block: block)
        if case .confirm = PluginActionFlow.start(action) { confirming = request } else { proceed(request) }
    }

    /// Whether a form on this view (the inline form, or the open form sheet) holds the input `target` writes
    /// into, with the host listening for that input's key.
    private func takesNativeInto(_ target: PluginActionTarget) -> Bool {
        var forms: [PluginViewAction] = []
        if let inline = inlineAction { forms.append(inline) }
        if let open = formRun?.action { forms.append(open) }
        return forms.contains { form in
            view.formInputs(for: form).contains { input in
                switch PluginFormRules.nativeIntoKey(target, input) {
                case "file": return onFileAction != nil
                case "location": return onLocationAction != nil
                default: return false
                }
            }
        }
    }

    /// Another action of this view whose form holds the input `target` writes into.
    private func nativeIntoHolder(_ target: PluginActionTarget, excluding id: String) -> PluginViewAction? {
        view.actions.first { other in
            other.id != id && view.formInputs(for: other).contains { input in
                switch PluginFormRules.nativeIntoKey(target, input) {
                case "file": return onFileAction != nil
                case "location": return onLocationAction != nil
                default: return false
                }
            }
        }
    }

    private func proceed(_ request: PluginActionRun) {
        if case .form = PluginActionFlow.confirmed(request.action) {
            formSubmitted = false
            formRun = request
            return
        }
        emit(request, formValues: nil)
    }

    private func emit(_ request: PluginActionRun, formValues: [String: PluginJSONValue]?) {
        let payload = PluginActionFlow.payload(request.payload, formValues: formValues)
        if let block = request.block, let selection = payload.selection {
            interaction.submitted(block: block, actionId: request.action.id, selection: selection)
        }
        activeRow = payload.row?.key
        onAction?(request.action.id, payload)
    }

    private func resolve(_ ids: [String]) async {
        guard let resolveUser else { return }
        let found = await Self.resolved(ids, known: users, resolveUser: resolveUser)
        if !found.isEmpty { users.merge(found) { _, new in new } }
    }

    /// The host's answers for the ids not known yet; an id it cannot answer keeps the fallback.
    static func resolved(_ ids: [String], known: [String: PluginUser],
                         resolveUser: @Sendable (String) async -> PluginUser?) async -> [String: PluginUser] {
        var found: [String: PluginUser] = [:]
        for id in ids where known[id] == nil && found[id] == nil {
            if let user = await resolveUser(id) { found[id] = user }
        }
        return found
    }
}
