import SwiftUI

public enum FlareApplicationResponsiveMode: String, Sendable {
    case mobile, tablet, desktop, wideDesktop
}

public enum FlareApplicationNavigationPresentation: String, Sendable {
    case bottom, rail, sidebar, expandedSidebar
}

public enum FlareApplicationWorkspacePane: String, Sendable {
    case primary, content, detail
}

public enum FlareApplicationViewStatus: String, Sendable {
    case loading, ready, empty, error, offline
}

/// A navigation item's badge. A `.count` badge reads `count`, or 99+ above 99 or when `more` says there are more than
/// the count (the server had more than it counted) — ``flareCountBadgeText(count:more:)``, `spec/count-badge-vectors.json`.
public struct FlareApplicationNavigationBadge: Sendable, Equatable {
    public enum Kind: String, Sendable { case dot, count, mention }
    public var kind: Kind
    public var count: Int
    public var label: String?
    public var more: Bool

    public init(kind: Kind = .count, count: Int = 0, label: String? = nil, more: Bool = false) {
        self.kind = kind; self.count = count; self.label = label; self.more = more
    }
}

public struct FlareApplicationNavigationItem: Identifiable, Sendable, Equatable {
    public var id: String
    public var label: String
    /// Semantic kit icon name (``flareIconNames``); the selected item may draw the platform's filled
    /// variant, which is the kit's own idiom — the host passes only the name.
    public var icon: String
    public var accessibilityLabel: String
    public var badge: FlareApplicationNavigationBadge?
    public var enabled: Bool
    public var visible: Bool
    public var order: Int?
    public var capability: String?
    public var intent: FlareNavigationIntent?

    public init(id: String, label: String, icon: String,
                accessibilityLabel: String? = nil,
                badge: FlareApplicationNavigationBadge? = nil, enabled: Bool = true,
                visible: Bool = true, order: Int? = nil, capability: String? = nil,
                intent: FlareNavigationIntent? = nil) {
        self.id = id; self.label = label; self.icon = icon
        self.accessibilityLabel = accessibilityLabel ?? label
        self.badge = badge; self.enabled = enabled; self.visible = visible
        self.order = order; self.capability = capability; self.intent = intent
    }
}

public struct FlareApplicationNavigationGroup: Identifiable, Sendable, Equatable {
    public var id: String
    public var items: [FlareApplicationNavigationItem]
    public var label: String?

    public init(id: String, items: [FlareApplicationNavigationItem], label: String? = nil) {
        self.id = id; self.items = items; self.label = label
    }
}

public struct FlareApplicationViewState<Value> {
    public var status: FlareApplicationViewStatus
    public var value: Value?
    /// What went wrong, for `error` and `offline`; never the empty state's words (FR-057).
    public var error: String?
    /// What an empty list should say. Without it the container falls back to its own words.
    public var emptyTitle: String?
    /// A failed refresh over content that is still worth showing: the rows stay and the failure is a
    /// banner above them, instead of replacing everything a person was reading (FR-057).
    public var stale: Bool
    public var hasMore: Bool

    public init(status: FlareApplicationViewStatus = .ready, value: Value? = nil,
                error: String? = nil, emptyTitle: String? = nil, stale: Bool = false,
                hasMore: Bool = false) {
        self.status = status; self.value = value; self.error = error
        self.emptyTitle = emptyTitle; self.stale = stale; self.hasMore = hasMore
    }
}

/// What a container draws for a state: the rows, the rows under a banner, or a state of its own.
public enum FlareViewPresentation: String, Sendable, CaseIterable {
    case content, contentWithNotice, state
}

/// How a list container presents a state (`spec/view-state-vectors.json`, the same table on four kits).
public func flareViewPresentation(_ status: FlareApplicationViewStatus, stale: Bool) -> FlareViewPresentation {
    if status == .ready { return .content }
    if stale, status == .error || status == .offline { return .contentWithNotice }
    return .state
}

public struct FlareCapabilitySet: Sendable, Equatable {
    public var values: Set<String>
    public init(_ values: Set<String> = []) { self.values = values }
    public func contains(_ capability: String) -> Bool { values.contains(capability) }
}

public struct FlareApplicationFeatures: Sendable, Equatable {
    public var search = true
    public var contacts = true
    public var groups = true
    public var calls = false
    public var media = true
    public var savedMessages = true
    public var settings = true
    public init() {}
}

public struct FlareIMAppConfiguration: Sendable, Equatable {
    public var features: FlareApplicationFeatures
    public var capabilities: FlareCapabilitySet
    public var locale: String?

    public init(features: FlareApplicationFeatures = FlareApplicationFeatures(),
                capabilities: FlareCapabilitySet = FlareCapabilitySet(), locale: String? = nil) {
        self.features = features; self.capabilities = capabilities; self.locale = locale
    }
}

public protocol FlareDataSource {
    associatedtype Request
    associatedtype Value
    func load(_ request: Request) async -> FlareApplicationViewState<Value>
}

public protocol FlareIMHostAdapter {
    func execute(_ intent: FlareNavigationIntent) async throws
}

public enum FlareNavigationIntent: Sendable, Equatable {
    case openConversation(String)
    case openContact(String)
    case openGroup(String)
    case openSearch(String)
    case openSettings
    case custom(id: String, payload: [String: String])
}

/// The app shell's own navigation, named by the strings table so a host that overrides ``FlareStrings``
/// (or ships another language) reaches these labels too — they used to be English literals in a
/// Chinese-first kit.
public func flareDefaultIMNavigation(_ strings: FlareStrings = FlareStrings()) -> [FlareApplicationNavigationItem] {
    [
        .init(id: "chats", label: strings.navChats, icon: "chats", order: 0),
        .init(id: "contacts", label: strings.navContacts, icon: "people", order: 1),
        .init(id: "profile", label: strings.navProfile, icon: "person", order: 2),
    ]
}

/// The contacts page's own sections, named by the strings table (see ``flareDefaultIMNavigation(_:)``).
public func flareDefaultContactNavigation(_ strings: FlareStrings = FlareStrings()) -> [FlareApplicationNavigationItem] {
    [
        .init(id: "friends", label: strings.navFriends, icon: "person", order: 0),
        .init(id: "groups", label: strings.navigationGroups, icon: "group", order: 1),
        .init(id: "newFriends", label: strings.navNewFriends, icon: "person-add", order: 2),
        .init(id: "favorites", label: strings.favorites, icon: "star", order: 3),
    ]
}

public func resolveNavigationItems(
    defaults: [FlareApplicationNavigationItem],
    items: [FlareApplicationNavigationItem]? = nil,
    capabilities: FlareCapabilitySet = FlareCapabilitySet()
) -> [FlareApplicationNavigationItem] {
    var seen = Set<String>()
    return (items ?? defaults).enumerated()
        .filter { _, item in
            !item.id.isEmpty && item.visible && seen.insert(item.id).inserted
                && (item.capability == nil || capabilities.contains(item.capability!))
        }
        .sorted { left, right in
            let leftOrder = left.element.order ?? left.offset
            let rightOrder = right.element.order ?? right.offset
            return leftOrder == rightOrder ? left.offset < right.offset : leftOrder < rightOrder
        }
        .map(\.element)
}

public struct FlareMessageActionExtension {
    public var id: String
    public var label: String
    public var capability: String?
    public var group: String?
    public var order: Int?
    public var visible: Bool
    public var enabled: (String) -> Bool
    public var available: (String) -> Bool
    public var intent: String?
    public var accessibilityLabel: String
    public var disabledReason: String?
    public var invoke: (String) -> Void

    public init(id: String, label: String, capability: String? = nil,
                group: String? = nil, order: Int? = nil, visible: Bool = true,
                enabled: @escaping (String) -> Bool = { _ in true },
                available: @escaping (String) -> Bool = { _ in true },
                intent: String? = nil, accessibilityLabel: String? = nil,
                disabledReason: String? = nil,
                invoke: @escaping (String) -> Void) {
        self.id = id; self.label = label; self.capability = capability
        self.group = group; self.order = order; self.visible = visible
        self.enabled = enabled; self.available = available; self.intent = intent
        self.accessibilityLabel = accessibilityLabel ?? label
        self.disabledReason = disabledReason; self.invoke = invoke
    }
}

public func resolveMessageActionExtensions(
    _ extensions: [FlareMessageActionExtension], capabilities: FlareCapabilitySet, messageID: String
) -> [FlareMessageActionExtension] {
    extensions.enumerated()
        .filter { _, action in
            action.visible
                && (action.capability == nil || capabilities.contains(action.capability!))
                && action.available(messageID)
        }
        .sorted { left, right in
            let leftOrder = left.element.order ?? left.offset
            let rightOrder = right.element.order ?? right.offset
            return leftOrder == rightOrder ? left.offset < right.offset : leftOrder < rightOrder
        }
        .map(\.element)
}

public struct AdaptiveNavigationView: View {
    private let groups: [FlareApplicationNavigationGroup]
    private let activeID: String
    private let responsiveMode: FlareApplicationResponsiveMode
    private let presentation: FlareApplicationNavigationPresentation?
    private let header: AnyView?
    private let onNavigate: (String) -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    /// - Parameter header: Drawn above the items, with a divider under it, in the side forms only (the web rail's
    ///   identity, 新建 and 搜索 keys); the bottom bar has none.
    public init(groups: [FlareApplicationNavigationGroup], activeID: String,
                responsiveMode: FlareApplicationResponsiveMode,
                presentation: FlareApplicationNavigationPresentation? = nil,
                header: AnyView? = nil,
                onNavigate: @escaping (String) -> Void) {
        self.groups = groups; self.activeID = activeID; self.responsiveMode = responsiveMode
        self.presentation = presentation; self.header = header; self.onNavigate = onNavigate
    }

    public var body: some View {
        let resolved = presentation ?? resolveApplicationNavigationPresentation(responsiveMode)
        let items = groups.flatMap(\.items).filter(\.visible)
        if resolved == .bottom {
            HStack(spacing: 0) {
                ForEach(items) { item in navButton(item, expanded: false).frame(maxWidth: .infinity) }
            }
            .padding(.bottom, FlareSizes.spacingXs)
            .background(FlareColors.of(scheme, brand: flareBrandTheme).bgPrimary)
            .overlay(Divider(), alignment: .top)
        } else {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: FlareSizes.spacingXs) {
                        if let header {
                            header
                            Divider().frame(width: resolved == .rail ? FlareSizes.navigationRailDividerWidth : nil)
                        }
                        ForEach(items) { item in
                            navButton(item, expanded: resolved == .sidebar || resolved == .expandedSidebar)
                        }
                    }
                    .padding(FlareSizes.spacingSm)
                }
                .onPreferenceChange(NavigationRailMenuPresentedKey.self) { open in
                    if open { proxy.scrollTo(NavigationRailControl.new) }
                }
            }
            // The widths the pane rule assumes for each presentation (resolveNavigationWidth).
            .frame(width: resolved == .rail ? FlareSizes.navigationRailWidth
                   : resolved == .expandedSidebar ? FlareSizes.primaryPaneDefaultWidth : FlareSizes.primaryPaneMinWidth)
            .background(FlareColors.of(scheme, brand: flareBrandTheme).bgSecondary)
        }
    }

    private func navButton(_ item: FlareApplicationNavigationItem, expanded: Bool) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        return Button { onNavigate(item.id) } label: {
            Group {
                if expanded {
                    HStack(spacing: FlareSizes.spacingSm) { navIcon(item); Text(item.label); Spacer(minLength: 0) }
                } else {
                    VStack(spacing: FlareSizes.spacingXs) { navIcon(item); Text(item.label).font(.system(size: FlareSizes.fontSizeXs)) }
                }
            }
            .foregroundColor(item.id == activeID ? colors.primaryText : colors.textSecondary)
            .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
            .padding(.horizontal, FlareSizes.spacingXs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!item.enabled)
        .opacity(item.enabled ? 1 : FlareOpacity.disabled)
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityAddTraits(item.id == activeID ? .isSelected : [])
    }

    private func navIcon(_ item: FlareApplicationNavigationItem) -> some View {
        Image(systemName: flareIconSymbol(item.icon))
            .font(.system(size: FlareSizes.iconSizeMd))
            .overlay(alignment: .topTrailing) {
                if let badge = item.badge {
                    NavigationBadgeView(badge: badge)
                        .offset(x: FlareSizes.spacingSm, y: -FlareSizes.spacing2xs)
                        .accessibilityLabel(badge.label ?? item.accessibilityLabel)
                }
            }
    }
}

/// The application frame: navigation beside (or under) the panes the host supplies.
///
/// Inside a shell it takes the shell's responsive mode (`\.flareShellResponsiveMode`); on its own it resolves the
/// mode from its own box. It measures **its own box**, not the window, and decides from that width how many panes
/// fit (``resolveWorkspacePresentation(_:hasDetail:width:textScale:navigationWidth:primaryWidth:detailWidth:)``):
/// below navigation + list + a usable chat (``paneModeMinWidth(_:navigationWidth:primaryWidth:detailWidth:textScale:)``,
/// 752 pt with the tablet rail and the default list) it shows **one pane at a time** — the host's
/// `activePane` — and keeps the navigation rail; a detail is then a page the host routes to, not an
/// overlay over a pane that already fills the container. A phone always shows one pane, and a pane other than
/// the list is a page beyond the destination's root.
///
/// `onLayoutChange` hands the host the presentation actually in use (pane mode and detail mode) on the
/// first resolution and whenever it changes, so a host never has to guess it back from a width.
public struct AppLayoutView: View {
    private let activePane: FlareApplicationWorkspacePane
    private let navigation: AnyView?
    private let primary: AnyView?
    private let content: AnyView
    private let detail: AnyView?
    private let overlay: AnyView?
    private let floating: AnyView?
    private let onLayoutChange: ((FlareWorkspacePresentation) -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    /// Inside a shell the mode is the shell's: it measured the box the whole app lives in.
    @Environment(\.flareShellResponsiveMode) private var shellMode
    /// The reader's text size as a factor: the chat's minimum width grows with it, so a container that fits
    /// two panes at the default size can stop fitting them at 150%.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(activePane: FlareApplicationWorkspacePane = .content,
                navigation: AnyView? = nil, primary: AnyView? = nil, content: AnyView,
                detail: AnyView? = nil, overlay: AnyView? = nil, floating: AnyView? = nil,
                onLayoutChange: ((FlareWorkspacePresentation) -> Void)? = nil) {
        self.activePane = activePane
        self.navigation = navigation; self.primary = primary; self.content = content
        self.detail = detail; self.overlay = overlay; self.floating = floating
        self.onLayoutChange = onLayoutChange
    }

    /// The pane the host asked for, for a layout that shows one at a time.
    @ViewBuilder private var activePaneBody: some View {
        switch activePane {
        case .primary: primary ?? content
        case .content: content
        case .detail: detail ?? content
        }
    }

    public var body: some View {
        ZStack {
            GeometryReader { geometry in
                // On its own the layout is its own shell and resolves the mode from the box it was given.
                let mode = shellMode ?? resolveApplicationResponsiveMode(width: geometry.size.width, textScale: textScale)
                let presentation = mode == .mobile
                    ? resolveWorkspacePresentation(.mobile, hasDetail: detail != nil)
                    : resolveWorkspacePresentation(
                        mode, hasDetail: detail != nil, width: geometry.size.width,
                        textScale: textScale, navigationWidth: navigation == nil ? 0 : nil)
                Group {
                    if mode == .mobile {
                        // A phone shows the host's active pane; its navigation is the shell's.
                        activePaneBody.frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        HStack(spacing: 0) {
                            if let navigation { navigation; Divider() }
                            if presentation.paneMode == .singlePane {
                                // One pane: the host's active pane fills what is left beside the rail.
                                activePaneBody.frame(maxWidth: .infinity, maxHeight: .infinity)
                            } else {
                                if let primary {
                                    primary.frame(width: FlareSizes.primaryPaneDefaultWidth)
                                        .overlay(alignment: .trailing) { Divider() }
                                }
                                content.frame(maxWidth: .infinity, maxHeight: .infinity)
                                if let detail, presentation.detail == .inline { Divider(); detail.frame(width: FlareSizes.detailPaneDefaultWidth) }
                            }
                        }
                        .overlay(alignment: .trailing) {
                            if let detail, presentation.detail == .overlay, activePane == .detail {
                                detail.frame(width: FlareSizes.detailPaneDefaultWidth).frame(maxHeight: .infinity)
                                    .background(FlareColors.of(scheme, brand: flareBrandTheme).bgPrimary)
                                    .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
                            }
                        }
                    }
                }
                .modifier(ReportWorkspacePresentation(presentation: presentation, onLayoutChange: onLayoutChange))
                // One pane showing something other than the list is a page beyond the destination's root.
                .flareDestinationDepth(presentation.paneMode == .singlePane && primary != nil && activePane != .primary)
            }
            overlay
            floating
        }
    }
}

/// Tells the host which presentation a layout settled on: once when it first appears, then on every change.
/// Reporting from a modifier keeps it out of `body`, which must not change state as it runs. Shared by the
/// application frames and `ResponsiveLayoutView`, so both layout families report panes the same way.
struct ReportWorkspacePresentation: ViewModifier {
    let presentation: FlareWorkspacePresentation
    let onLayoutChange: ((FlareWorkspacePresentation) -> Void)?
    func body(content: Content) -> some View {
        content
            .onAppear { onLayoutChange?(presentation) }
            .onChange(of: presentation) { value in onLayoutChange?(value) }
    }
}

public struct MobileAppShellView: View {
    private let groups: [FlareApplicationNavigationGroup]
    private let activeID: String
    private let onNavigate: (String) -> Void
    private let content: AnyView
    private let hideNavigation: Bool
    public init(groups: [FlareApplicationNavigationGroup], activeID: String,
                onNavigate: @escaping (String) -> Void, hideNavigation: Bool = false,
                content: AnyView) {
        self.groups = groups; self.activeID = activeID; self.onNavigate = onNavigate
        self.hideNavigation = hideNavigation; self.content = content
    }
    public var body: some View {
        VStack(spacing: 0) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            if !hideNavigation {
                AdaptiveNavigationView(groups: groups, activeID: activeID, responsiveMode: .mobile, onNavigate: onNavigate)
            }
        }
    }
}

/// The desktop shell: navigation beside the host's content. It arranges no panes of its own — the
/// navigation column and one content slot — so there is no presentation for it to report; a host that
/// needs that composes ``WorkspaceFrameView`` or ``IMAppKitView``, which do arrange panes.
public struct DesktopAppShellView: View {
    private let groups: [FlareApplicationNavigationGroup]
    private let activeID: String
    private let responsiveMode: FlareApplicationResponsiveMode
    private let onNavigate: (String) -> Void
    private let content: AnyView
    public init(groups: [FlareApplicationNavigationGroup], activeID: String,
                responsiveMode: FlareApplicationResponsiveMode = .desktop,
                onNavigate: @escaping (String) -> Void, content: AnyView) {
        self.groups = groups; self.activeID = activeID; self.responsiveMode = responsiveMode
        self.onNavigate = onNavigate; self.content = content
    }
    public var body: some View {
        HStack(spacing: 0) {
            AdaptiveNavigationView(groups: groups, activeID: activeID, responsiveMode: responsiveMode, onNavigate: onNavigate)
            // A desktop shell is told its presentation rather than measuring for it; frames inside read it.
            Divider(); content.frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.flareShellResponsiveMode, responsiveMode)
        }
    }
}

public struct WorkspaceFrameView: View {
    private let activePane: FlareApplicationWorkspacePane
    private let primary: AnyView?
    private let content: AnyView
    private let detail: AnyView?
    private let state: FlareWorkspaceState
    private let onRetry: ((FlareApplicationWorkspacePane) -> Void)?
    private let onEmptyAction: ((FlareApplicationWorkspacePane) -> Void)?
    private let onBannerAction: (() -> Void)?
    private let onLayoutChange: ((FlareWorkspacePresentation) -> Void)?
    @Environment(\.flareStrings) private var strings

    /// - Parameter onLayoutChange: The inner ``AppLayoutView``'s report, passed straight through: one
    ///   pane or two, and how a detail is presented.
    public init(activePane: FlareApplicationWorkspacePane = .content,
                primary: AnyView? = nil, content: AnyView, detail: AnyView? = nil,
                state: FlareWorkspaceState = .init(),
                onRetry: ((FlareApplicationWorkspacePane) -> Void)? = nil,
                onEmptyAction: ((FlareApplicationWorkspacePane) -> Void)? = nil,
                onBannerAction: (() -> Void)? = nil,
                onLayoutChange: ((FlareWorkspacePresentation) -> Void)? = nil) {
        self.activePane = activePane
        self.primary = primary; self.content = content; self.detail = detail
        self.state = state; self.onRetry = onRetry
        self.onEmptyAction = onEmptyAction; self.onBannerAction = onBannerAction
        self.onLayoutChange = onLayoutChange
    }

    private static func skeleton(_ pane: FlareApplicationWorkspacePane) -> SkeletonVariant {
        switch pane {
        case .primary: return .conversation
        case .content: return .message
        case .detail: return .profile
        }
    }

    private static func skeletonRows(_ pane: FlareApplicationWorkspacePane) -> Int {
        switch pane {
        case .primary: return 6
        case .content: return 5
        case .detail: return 1
        }
    }

    private static func icon(_ pane: FlareApplicationWorkspacePane) -> String {
        switch pane {
        case .primary: return "folder"
        case .content: return "comment"
        case .detail: return "info"
        }
    }

    private func pane(_ key: FlareApplicationWorkspacePane, _ body: AnyView) -> AnyView {
        AnyView(WorkspacePaneView(
            state: state.pane(key),
            skeleton: Self.skeleton(key),
            skeletonRows: Self.skeletonRows(key),
            emptyIcon: Self.icon(key),
            emptyText: strings.workspaceFrameEmpty,
            failureText: strings.workspaceFrameFailure,
            loadingText: strings.workspaceFrameLoading,
            onRetry: onRetry.map { handler in { handler(key) } },
            onEmptyAction: onEmptyAction.map { handler in { handler(key) } },
            content: body
        ))
    }

    public var body: some View {
        let banner = state.banner
        let bannerAction = workspaceBannerActionVisible(banner, hasAction: onBannerAction != nil)
        return VStack(spacing: 0) {
            if let banner, workspaceBannerVisible(banner) {
                StatusBannerView(text: banner.message, tone: workspaceBannerTone(banner.tone),
                                 actionText: bannerAction ? banner.actionLabel : nil,
                                 onAction: bannerAction ? onBannerAction : nil)
                    .padding(FlareSizes.spacingSm)
            }
            AppLayoutView(activePane: activePane,
                          primary: primary.map { pane(.primary, $0) },
                          content: pane(.content, content),
                          detail: detail.map { pane(.detail, $0) },
                          onLayoutChange: onLayoutChange)
        }
    }
}


/// The application shell (FR-095). It measures its own box — not the window — for the responsive mode and hands that
/// mode down (`\.flareShellResponsiveMode`), draws the navigation the mode calls for, and shows one destination per
/// navigation item from `destination`. A destination arranges its own panes (``AppLayoutView``,
/// ``WorkspaceFrameView``, ``ConversationWorkspaceView``, or a `NavigationSplitView` of its own).
///
/// Every destination opened so far stays in the hierarchy (invisible, not hit-testable and hidden from
/// VoiceOver while another is active), like `TabView`, so coming back finds the list scrolled where it was and a
/// pushed chat still open; a change of mode does not rebuild them either. The phone navigation steps aside while
/// the active destination shows a page beyond its root (``SwiftUI/View/flareDestinationDepth(_:)``).
public struct IMAppKitView: View {
    private let configuration: FlareIMAppConfiguration
    private let groups: [FlareApplicationNavigationGroup]
    private let activeID: String
    private let navigationHeader: AnyView?
    private let onNavigate: (String) -> Void
    private let destination: (String) -> AnyView
    @StateObject private var depths = FlareShellDepths()
    @State private var visited: [String] = []
    @State private var heightWithoutKeyboard: CGFloat = 0
    @Environment(\.flareShellNavigationProbe) private var navigationProbe
    /// Text scaling raises the minimum chat width. It never removes a rail that fits.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    /// - Parameter navigationHeader: The side navigation's ``AdaptiveNavigationView`` header (wide modes only).
    public init(configuration: FlareIMAppConfiguration = FlareIMAppConfiguration(),
                groups: [FlareApplicationNavigationGroup], activeID: String,
                navigationHeader: AnyView? = nil,
                onNavigate: @escaping (String) -> Void,
                destination: @escaping (String) -> AnyView) {
        self.configuration = configuration; self.groups = groups; self.activeID = activeID
        self.navigationHeader = navigationHeader; self.onNavigate = onNavigate; self.destination = destination
    }

    private struct Selection: Equatable {
        let requested: String
        let visit: FlareNavigationVisit
    }

    private func reconcile(_ selection: Selection) {
        visited = selection.visit.visited
        depths.forget(except: Set(visited))
        if selection.visit.active != selection.requested { onNavigate(selection.visit.active) }
    }

    public var body: some View {
        let ids = groups.flatMap(\.items).filter(\.visible).map(\.id)
        let visit = resolveNavigationVisit(items: ids, active: activeID, visited: visited)
        let selection = Selection(requested: activeID, visit: visit)
        GeometryReader { geometry in
            let mode = resolveApplicationResponsiveMode(width: geometry.size.width)
            let mobile = mode == .mobile
            let keyboardCoversBottom = geometry.size.height + 1 < heightWithoutKeyboard
            let navigationHidden = mobile && (depths.depth(of: visit.active) > 0 || keyboardCoversBottom)
            // One structure for every mode, so the destinations keep their identity when the window crosses a
            // breakpoint: the navigation column is an optional sibling before them, the bottom bar one after.
            HStack(spacing: 0) {
                if !mobile {
                    AdaptiveNavigationView(groups: groups, activeID: visit.active, responsiveMode: mode,
                                           presentation: .rail, header: navigationHeader, onNavigate: onNavigate)
                        .overlay(alignment: .trailing) { Divider() }
                }
                VStack(spacing: 0) {
                    GeometryReader { region in
                        // The panes the destination region holds, for a destination that splits with a platform
                        // container of its own; a kit frame inside measures the same box itself.
                        let panes = resolveWorkspacePresentation(mode, width: region.size.width, textScale: textScale,
                                                                 navigationWidth: 0)
                        ZStack {
                            ForEach(visit.visited, id: \.self) { id in
                                let active = id == visit.active
                                destination(id)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .environment(\.flareDestinationHandle, FlareDestinationHandle(depths: depths, id: id))
                                    .environment(\.flareDestinationActive, active)
                                    .opacity(active ? 1 : 0)
                                    .disabled(!active)
                                    .allowsHitTesting(active)
                                    .accessibilityHidden(!active)
                                    .zIndex(active ? 1 : 0)
                            }
                        }
                        .environment(\.flareShellResponsiveMode, mode)
                        .environment(\.flareDestinationPresentation, panes)
                    }
                    if mobile && !navigationHidden {
                        AdaptiveNavigationView(groups: groups, activeID: visit.active, responsiveMode: .mobile, onNavigate: onNavigate)
                    }
                }
            }
            .flareNavigationRailOverlay()
            .onAppear { navigationProbe?(!navigationHidden) }
            .onChange(of: navigationHidden) { navigationProbe?(!$0) }
        }
        #if os(iOS)
        .background {
            // Measure the same box without the keyboard so the tabs never move into the remaining space above it.
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heightWithoutKeyboard = $0 }
                .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        #endif
        .onAppear { reconcile(selection) }
        .onChange(of: selection, perform: reconcile)
    }
}

public struct ConversationListContainerView<Content: View>: View {
    private let state: FlareApplicationViewState<[String]>
    private let retryLabel: String
    private let loadMoreLabel: String
    /// The container's own words for an empty list; `state.emptyTitle` overrides it per state.
    private let emptyTitle: String
    private let onRetry: (() -> Void)?
    private let onLoadMore: (() -> Void)?
    private let header: AnyView?
    private let search: AnyView?
    /// The host's actions for an empty list or a failure without rows. Loading always uses a skeleton.
    private let placeholder: AnyView?
    private let content: Content

    public init(state: FlareApplicationViewState<[String]> = FlareApplicationViewState(),
                retryLabel: String = "", loadMoreLabel: String = "", emptyTitle: String = "",
                onRetry: (() -> Void)? = nil, onLoadMore: (() -> Void)? = nil,
                header: AnyView? = nil, search: AnyView? = nil, placeholder: AnyView? = nil,
                @ViewBuilder content: () -> Content) {
        self.state = state; self.retryLabel = retryLabel; self.loadMoreLabel = loadMoreLabel
        self.emptyTitle = emptyTitle
        self.onRetry = onRetry; self.onLoadMore = onLoadMore
        self.header = header; self.search = search; self.placeholder = placeholder; self.content = content()
    }

    private var notice: some View {
        StatusBannerView(text: state.error ?? "", tone: state.status == .error ? .danger : .neutral,
                         actionText: onRetry == nil || retryLabel.isEmpty ? nil : retryLabel, onAction: onRetry)
    }

    public var body: some View {
        let presentation = flareViewPresentation(state.status, stale: state.stale)
        return VStack(spacing: 0) {
            header; search
            // A refresh notice is a sibling, so the list and its position survive a failed refresh.
            if presentation == .contentWithNotice { notice }
            Group {
                if presentation != .state {
                    content
                } else if state.status == .loading {
                    SkeletonView(variant: .conversation, still: true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .clipped()
                        .accessibilityHidden(true)
                } else if let placeholder {
                    placeholder
                } else if state.status == .empty {
                    EmptyStateView(title: state.emptyTitle ?? emptyTitle)
                } else {
                    notice
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if state.hasMore, let onLoadMore, !loadMoreLabel.isEmpty {
                ButtonView(label: loadMoreLabel, size: .lg, block: true, action: onLoadMore).padding(FlareSizes.spacingSm)
            }
        }
    }
}

public struct FriendListContainerView<Content: View>: View {
    private let container: ConversationListContainerView<Content>
    public init(state: FlareApplicationViewState<[String]> = FlareApplicationViewState(),
                retryLabel: String = "", emptyTitle: String = "", onRetry: (() -> Void)? = nil,
                header: AnyView? = nil, search: AnyView? = nil,
                @ViewBuilder content: () -> Content) {
        container = ConversationListContainerView(
            state: state, retryLabel: retryLabel, emptyTitle: emptyTitle, onRetry: onRetry,
            header: header, search: search, content: content
        )
    }
    public var body: some View { container }
}
