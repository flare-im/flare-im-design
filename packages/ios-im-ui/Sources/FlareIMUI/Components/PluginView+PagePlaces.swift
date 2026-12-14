import SwiftUI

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

// MARK: - Page places (R2, R5, R7, R8, 6.1)

extension PluginView {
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

    /// The menu actions as kit menu items, in order; style danger in the error colour.
    static func menuItems(_ view: PluginViewModel) -> [FlareActionItem] {
        view.menuActions.map { FlareActionItem(id: $0.id, label: $0.label, danger: $0.style == .danger) }
    }

    /// Where an action form opens (R6): a sheet for ≤ 4 drawn fields without files or members, else a page form (a
    /// large sheet here).
    static func formPlacement(_ view: PluginViewModel, _ action: PluginViewAction) -> PluginFormPlacement {
        PluginExperienceRules.formPlacement(PluginExperienceRules.drawnInputs(view, action).map(\.kind), inline: false)
    }

    /// The top-level block the overview card's quick keys follow: the first hero or stats, or a section holding one.
    static func quickIndex(_ view: PluginViewModel) -> Int? {
        view.blocks.firstIndex { block in
            switch block {
            case .hero, .stats: return true
            case .section(let section):
                return section.blocks.contains { if case .hero = $0 { return true }; if case .stats = $0 { return true }; return false }
            default: return false
            }
        }
    }

    /// What a status card (6.1) takes from the view: the status field, the description, the steps; the blocks it
    /// replaces (the steps, the first text or note, banners) and the fields left to draw.
    static func statusCardRest(_ view: PluginViewModel)
        -> (status: PluginViewField?, description: String?, steps: PluginStepsBlock?, fields: [PluginViewField], skipped: Set<Int>) {
        let status = view.fields.first { $0.tone != nil || $0.unmapped } ?? view.fields.first
        var description: String?, steps: PluginStepsBlock?, skipped = Set<Int>()
        for (index, block) in view.blocks.enumerated() {
            switch block {
            case .steps(let s) where steps == nil: steps = s; skipped.insert(index)
            case .text(let t) where description == nil: description = t.text; skipped.insert(index)
            case .note(let n) where description == nil: description = n.text; skipped.insert(index)
            case .banner: skipped.insert(index)
            default: break
            }
        }
        var fields = view.fields
        if let status, let at = fields.firstIndex(of: status) { fields.remove(at: at) }
        return (status, description, steps, fields, skipped)
    }

    /// The create action an empty rows block offers on this page.
    var emptyCreate: PluginViewAction? {
        guard pageLayout else { return nil }
        return PluginExperienceRules.emptyCreateAction(view, places: places)
    }

    /// R7 on touch: the result's done key pinned to the page's bottom bar.
    var resultChrome: PluginPageChrome? {
        guard !FlarePluginPage.refreshKeyInHeader, let onDone else { return nil }
        return PluginPageChrome(header: [], bar: [PluginViewAction(id: "flare.result.done", label: strings.pluginViewDone,
                                                                    style: .primary)],
                                barSecondary: [], busyActionId: nil, locked: busy || busyActionId != nil, offline: false,
                                run: { _ in onDone() })
    }

    /// The page chrome this view hands up: the header key, and on touch the pinned bar (R2.2, R2.3).
    func pageChrome(_ places: PluginActionPlaces) -> PluginPageChrome {
        let empty = emptyCreate?.id
        let touch = !FlarePluginPage.refreshKeyInHeader || hoistsBar
        return PluginPageChrome(header: places.header.filter { $0.id != empty },
                                bar: touch ? places.bar : [], barSecondary: touch ? places.barSecondary : [],
                                busyActionId: busyActionId, locked: locked || onAction == nil, offline: offline,
                                run: { action in run(action, .empty) })
    }

    /// One action key of a page place; the busy action spins, the rest wait (R2.5).
    func placeKey(_ action: PluginViewAction, variant: FlareButtonVariant, size: FlareControlSize = .md,
                  block: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            ButtonView(label: action.label, variant: action.style == .danger ? .danger : variant, size: size,
                       loading: busyActionId == action.id,
                       disabled: (locked && busyActionId != action.id) || onAction == nil || action.disabledReason != nil,
                       block: block) { run(action, .empty) }
                .frame(minWidth: block ? nil : FlareSizes.componentActionMinWidth)
            if let reason = action.disabledReason {
                PluginCaption(text: reason)
            }
        }
    }

    /// R2.1: the overview card's quick keys — phone equal widths 48 high, pointer natural widths 40 high.
    func quickRow(_ actions: [PluginViewAction], _ colors: FlareColors) -> some View {
        let touch = !FlarePluginPage.refreshKeyInHeader
        return VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
            HStack(spacing: FlareSizes.spacingSm) {
                ForEach(actions) { action in
                    placeKey(action, variant: PluginExperienceRules.role(action) == .primary ? .primary : .secondary,
                             size: touch ? .lg : .md, block: touch)
                }
                if !touch { Spacer(minLength: 0) }
            }
            if offline { PluginCaption(text: strings.pluginViewAvailableOnline) }
        }
    }

    /// The places after the body: a pointer's task row, the command row, the list cards, more, danger.
    @ViewBuilder func pagePlaces(_ places: PluginActionPlaces, _ colors: FlareColors) -> some View {
        let touch = !FlarePluginPage.refreshKeyInHeader || hoistsBar
        if !touch, !(places.bar + places.barSecondary).isEmpty {
            VStack(alignment: .leading, spacing: FlareSizes.spacingXs) {
                HStack(spacing: FlareSizes.spacingSm) {
                    ForEach(places.bar) { placeKey($0, variant: .primary) }
                    ForEach(places.barSecondary) { placeKey($0, variant: .secondary) }
                }
                if offline { PluginCaption(text: strings.pluginViewAvailableOnline) }
            }
            .padding(.top, FlareSizes.spacingMd)
        }
        if !places.commands.isEmpty {
            FlareFlowLayout(spacing: FlareSizes.spacingSm, lineSpacing: FlareSizes.spacingSm) {
                ForEach(places.commands) { placeKey($0, variant: .secondary) }
            }
        }
        ForEach(Array(places.list.enumerated()), id: \.offset) { _, group in
            listCard(group.group == "records" ? strings.pluginViewGroupRecords
                     : group.group == "common" ? strings.pluginViewGroupCommon : nil, group.actions, colors)
        }
        if !places.more.isEmpty { listCard(strings.pluginViewMore, places.more, colors) }
        if !places.danger.isEmpty { listCard(nil, places.danger, colors, danger: true) }
    }

    /// A kit list card of actions: rows in the primary text whatever the role, an action's icon in the leading slot,
    /// a chevron only on a destination; danger rows in the error colour without one (always through DangerConfirm).
    func listCard(_ title: String?, _ actions: [PluginViewAction], _ colors: FlareColors, danger: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: FlareSizes.spacingSm) {
            if let title {
                Text(title)
                    .font(.system(size: FlareTextRoles.section.fontSize * textScale, weight: .medium))
                    .foregroundColor(colors.textSecondary)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                    if index > 0 { Divider().overlay(colors.borderSecondary) }
                    let spinning = busyActionId == action.id
                    let off = locked || onAction == nil || action.disabledReason != nil
                    VStack(alignment: danger ? .center : .leading, spacing: 0) {
                        if danger {
                            // R2.1: a danger row is centred, in the error colour (§12.3), without a chevron.
                            Button { run(action.confirm == nil ? Self.confirming(action) : action, .empty) } label: {
                                Text(action.label)
                                    .font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .medium))
                                    .foregroundColor(colors.errorText)
                                    .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTarget)
                                    .overlay(alignment: .trailing) { if spinning { ProgressView().controlSize(.small) } }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(off)
                            .opacity(off && !spinning ? FlareOpacity.disabled : 1)
                        } else {
                            FlareSettingsRow(item: FlareSettingsItem(
                                key: action.id, label: action.label,
                                icon: action.icon.flatMap { flareIconNames.contains($0) ? $0 : nil },
                                // The running row trades its chevron for a spinner (R2.5).
                                kind: !spinning && PluginExperienceRules.role(action) == .destination ? .navigation : .action,
                                disabled: off, danger: false),
                                onSelect: { _ in run(action, .empty) })
                                .overlay(alignment: .trailing) { if spinning { ProgressView().controlSize(.small) } }
                        }
                        // R2.5: why the row is off, under its label (a danger row's too).
                        if let reason = action.disabledReason {
                            PluginCaption(text: reason)
                                .padding(.leading, danger || action.icon == nil ? 0 : FlareSizes.iconSizeMd + FlareSizes.spacingMd)
                                .padding(.bottom, FlareSizes.spacingSm)
                        }
                    }
                    .padding(.horizontal, FlareSizes.spacingLg)
                    .accessibilityElement(children: .combine)
                }
            }
            .flarePluginCard(colors)
        }
    }

    /// A danger action with no confirm of its own still asks first (R2.1), in its own words.
    static func confirming(_ action: PluginViewAction) -> PluginViewAction {
        PluginViewAction(id: action.id, label: action.label, style: action.style, confirm: action.label,
                         form: action.form, target: action.target, group: action.group, icon: action.icon,
                         disabledReason: action.disabledReason)
    }

    /// R7: the result block as FlareResultView; the view's fields are its details and its actions follow as secondary
    /// keys. The page polls while it is pending (``FlarePluginPage``).
    func resultView(_ result: PluginResultBlock) -> some View {
        let facts = PluginExperienceRules.resultFacts(result, unknownTitle: strings.pluginViewUnknownStatus)
        let actions = PluginExperienceRules.topLevelActions(view, embedded: true)
        return FlareResultView(
            title: facts.title, tone: facts.tone,
            amount: result.amount.map { PluginFormatRules.text($0, result.format, strings) },
            description: result.description, details: view.fields, busy: locked,
            // R7: on touch the done key is pinned to the page's bottom bar (``resultChrome``).
            onDone: FlarePluginPage.refreshKeyInHeader ? onDone : nil,
            actions: actions.isEmpty ? nil : AnyView(VStack(spacing: FlareSizes.spacingSm) {
                ForEach(actions) { placeKey($0, variant: .secondary, size: .lg, block: true) }
            }))
    }

    /// 6.1: the status card — a tone icon 48, the status as the title, a description line, the steps and the key.
    func statusCardView(_ colors: FlareColors) -> some View {
        let parts = Self.statusCardRest(view)
        let draw = parts.status.map {
            PluginExperienceRules.statusDraw(text: $0.value, tone: $0.tone, unmapped: $0.unmapped, context: "\(scope)statusCard:\($0.label)")
        }
        let tone = draw?.tone ?? .neutral
        let title = draw.map { $0.unknown ? strings.pluginViewUnknownStatus : $0.text } ?? view.title
        let icon = PluginExperienceRules.statusCardIcon(tone, unknown: draw?.unknown == true, hasKey: statusCardKey != nil)
        // 6.1: a 24 icon in a 48 tone circle.
        let circle = FlareSizes.iconSizeLg * 2
        return VStack(alignment: .leading, spacing: FlareSizes.spacingMd) {
            HStack(spacing: FlareSizes.spacingMd) {
                FlareIconImage(name: icon, size: FlareSizes.iconSizeLg, weight: .semibold)
                    .foregroundColor(pluginToneText(tone, colors))
                    .frame(width: circle, height: circle)
                    .background(Circle().fill(pluginToneFill(tone, colors).opacity(FlareOpacity.tintWeak)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                    Text(title).font(.system(size: FlareTextRoles.title.fontSize * textScale, weight: .bold))
                        .foregroundColor(colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if let description = parts.description {
                        Text(description).font(.system(size: FlareSizes.fontSizeLg * textScale))
                            .foregroundColor(colors.textSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let steps = parts.steps { PluginStepsBlockView(block: steps) }
            if let key = statusCardKey {
                placeKey(key, variant: .primary, size: .lg, block: true)
                if offline { PluginCaption(text: strings.pluginViewAvailableOnline) }
            }
        }
        .padding(FlareSizes.spacingLg)
        .flarePluginCard(colors)
    }
}

/// R6: an action's long form as a page of its own — the action's name as the title, a back key that closes it while
/// it is not running, the form in its 560 column, its submit pinned to the bottom on touch.
struct PluginPageFormLayer<Content: View>: View {
    let title: String
    let onClose: () -> Void
    @ViewBuilder let content: Content
    @State private var submit: PluginFormSubmit?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        FlareScreen(title: title, onBack: onClose, surface: .surface) {
            content
                .frame(maxWidth: FlareSizes.componentFormColumnWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, FlarePluginPage.pageMargin)
                .padding(.vertical, FlareSizes.spacingMd)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let submit {
                VStack(spacing: FlareSizes.spacingSm) {
                    ButtonView(label: submit.label, size: .lg, loading: submit.busy, disabled: submit.disabled, block: true,
                               action: submit.submit)
                    if let caption = submit.caption { PluginCaption(text: caption) }
                }
                .padding(.horizontal, FlareSizes.spacingLg)
                .padding(.vertical, FlareSizes.spacingMd)
                .background(colors.bgPrimary.ignoresSafeArea(edges: .bottom))
                .overlay(alignment: .top) { Rectangle().fill(colors.borderSecondary).frame(height: 1) }
            }
        }
        .onPreferenceChange(PluginFormSubmitKey.self) { submit = $0 }
    }
}

/// What a plugin page view hands its page: the header key and, on touch, the bottom bar's keys (R2.2, R2.3). The keys
/// run through the view's own runner (confirm, form, settle).
struct PluginPageChrome: Equatable {
    var header: [PluginViewAction]
    var bar: [PluginViewAction]
    var barSecondary: [PluginViewAction]
    var busyActionId: String?
    var locked: Bool
    var offline: Bool
    var run: (PluginViewAction) -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.header == rhs.header && lhs.bar == rhs.bar && lhs.barSecondary == rhs.barSecondary
            && lhs.busyActionId == rhs.busyActionId && lhs.locked == rhs.locked && lhs.offline == rhs.offline
    }
}

/// Whether an action form (sheet or page) is open in a plugin view below: the page then leaves its failure to the form.
struct PluginFormOpenKey: PreferenceKey {
    static var defaultValue: Bool { false }
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct PluginPageChromeKey: PreferenceKey {
    static var defaultValue: PluginPageChrome? { nil }
    static func reduce(value: inout PluginPageChrome?, nextValue: () -> PluginPageChrome?) {
        if value == nil { value = nextValue() }
    }
}

/// A caption line under a key (R2.5 reasons, R8 offline).
struct PluginCaption: View {
    let text: String
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    var body: some View {
        Text(text).font(.system(size: FlareTextRoles.caption.fontSize * textScale))
            .foregroundColor(FlareColors.of(scheme, brand: flareBrandTheme).textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A field's value (R3): a toned value as the kit Tag, an unmapped one as the unknown status (never the raw text),
/// else the text through its format.
struct PluginFieldValue: View {
    let field: PluginViewField
    var alignment: Alignment = .leading
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flarePluginScope) private var scope

    var body: some View {
        let draw = PluginExperienceRules.statusDraw(text: field.value, tone: field.tone, unmapped: field.unmapped,
                                                    context: "\(scope)field:\(field.label)")
        Group {
            if draw.tag {
                PluginBadgeView(badge: PluginBadge(text: draw.unknown ? strings.pluginViewUnknownStatus : draw.text,
                                                   tone: draw.tone ?? .neutral))
            } else {
                Text(PluginFormatRules.text(field.value, field.format, strings))
                    .foregroundColor(FlareColors.of(scheme, brand: flareBrandTheme).textPrimary)
                    .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment)
    }
}

/// Identical options can resolve against different page records. Keep the opaque
/// action data with the page reference, including inside projected account views.
struct PluginChoicesPage: Equatable, Sendable {
    let page: PluginPageRef
    let data: PluginJSONValue?
}

private struct PluginChoicesPageKey: EnvironmentKey {
    static let defaultValue: PluginChoicesPage? = nil
}

extension EnvironmentValues {
    var flarePluginChoicesPage: PluginChoicesPage? {
        get { self[PluginChoicesPageKey.self] }
        set { self[PluginChoicesPageKey.self] = newValue }
    }
}

/// An action on its way out: confirmation and form come first; `block` marks a choices submit.
struct PluginActionRun: Identifiable {
    let id = UUID()
    let action: PluginViewAction
    let payload: PluginActionPayload
    let block: Int?
    let view: PluginViewModel
    let viewerId: String?
    var choicesPage: PluginChoicesPage?

    /// A final warning belongs to the same viewer and card. Embedded forms may rebuild
    /// while a sheet is open. A choice always belongs to its original poll.
    func canConfirm(_ current: PluginViewModel, viewerId: String?, locked: Bool, hasAction: Bool,
                    embedded: Bool = false, choicesPage: PluginChoicesPage? = nil) -> Bool {
        !locked && hasAction && current.available && !current.readOnly && self.viewerId == viewerId
            && (payload.selection == nil || self.choicesPage == choicesPage)
            && (current == view || (embedded && payload.selection == nil))
    }
}
