import SwiftUI

/// Shared breakpoints with Vue/Flutter/Compose: 600 / 900 / 1500 on width divided by the text scale.
public func resolveApplicationResponsiveMode(width: CGFloat, textScale: CGFloat = 1) -> FlareApplicationResponsiveMode {
    let effective = width / max(1, textScale)
    if effective < FlareSizes.navigationRailMinWidth { return .mobile }
    if effective < FlareSizes.appShellCompactMinWidth { return .tablet }
    if effective < FlareSizes.appShellExpandedMinWidth { return .desktop }
    return .wideDesktop
}

public enum FlareWorkspacePaneMode: String, Sendable { case singlePane, dualPane, triplePane }

public enum FlareWorkspaceDetailPresentation: String, Sendable { case hidden, inline, overlay, route }

public struct FlareWorkspacePresentation: Sendable, Equatable {
    public let paneMode: FlareWorkspacePaneMode
    public let detail: FlareWorkspaceDetailPresentation
    public init(paneMode: FlareWorkspacePaneMode, detail: FlareWorkspaceDetailPresentation) {
        self.paneMode = paneMode; self.detail = detail
    }
}

/// Width the navigation presentation for `mode` occupies beside the panes.
public func resolveNavigationWidth(_ mode: FlareApplicationResponsiveMode) -> CGFloat {
    switch mode {
    case .mobile: return 0
    case .tablet: return FlareSizes.navigationRailWidth
    case .wideDesktop: return FlareSizes.primaryPaneDefaultWidth
    case .desktop: return FlareSizes.primaryPaneMinWidth
    }
}

/// Width that `paneMode` needs side by side — the one pane rule of every layout in the kit (FR-110,
/// `spec/application-layout-vectors.json` `panes`). Two panes: navigation + list + a usable chat
/// (``FlareSizes/chatMinWidth`` times the text scale, never less than the minimum); three: that plus the
/// detail. Navigation, list and detail are drawn at fixed widths, so only the chat grows with the text.
/// A 72 pt rail + 320 pt list + 360 pt chat = 752 pt. One pane needs nothing.
public func paneModeMinWidth(_ paneMode: FlareWorkspacePaneMode, navigationWidth: CGFloat = 0,
                             primaryWidth: CGFloat = FlareSizes.primaryPaneDefaultWidth,
                             detailWidth: CGFloat = FlareSizes.detailPaneDefaultWidth,
                             textScale: CGFloat = 1) -> CGFloat {
    if paneMode == .singlePane { return 0 }
    let scale = textScale.isFinite ? max(1, textScale) : 1
    let two = max(0, navigationWidth) + max(0, primaryWidth) + FlareSizes.chatMinWidth * scale
    return paneMode == .dualPane ? two : two + max(0, detailWidth)
}

/// The most panes that fit side by side in `width` (a third only when there is a detail to show).
public func resolvePaneMode(width: CGFloat, hasDetail: Bool = false, textScale: CGFloat = 1,
                            navigationWidth: CGFloat = 0,
                            primaryWidth: CGFloat = FlareSizes.primaryPaneDefaultWidth,
                            detailWidth: CGFloat = FlareSizes.detailPaneDefaultWidth) -> FlareWorkspacePaneMode {
    func needs(_ mode: FlareWorkspacePaneMode) -> CGFloat {
        paneModeMinWidth(mode, navigationWidth: navigationWidth, primaryWidth: primaryWidth,
                         detailWidth: detailWidth, textScale: textScale)
    }
    guard width >= needs(.dualPane) else { return .singlePane }
    return hasDetail && width >= needs(.triplePane) ? .triplePane : .dualPane
}

/// Shared rule (spec/application-layout-vectors.json): the pane rule above with the navigation `mode`
/// draws, and the detail inline only when three panes fit.
public func resolveWorkspacePresentation(_ mode: FlareApplicationResponsiveMode, hasDetail: Bool = false,
                                         width: CGFloat? = nil, textScale: CGFloat = 1, navigationWidth: CGFloat? = nil,
                                         primaryWidth: CGFloat = FlareSizes.primaryPaneDefaultWidth,
                                         detailWidth: CGFloat = FlareSizes.detailPaneDefaultWidth) -> FlareWorkspacePresentation {
    let routed: FlareWorkspaceDetailPresentation = hasDetail ? .route : .hidden
    if mode == .mobile { return FlareWorkspacePresentation(paneMode: .singlePane, detail: routed) }
    let measured = width.map(\.isFinite) ?? false
    func fit(_ detail: Bool) -> FlareWorkspacePaneMode {
        resolvePaneMode(width: width ?? 0, hasDetail: detail, textScale: textScale,
                        navigationWidth: navigationWidth ?? resolveNavigationWidth(mode),
                        primaryWidth: primaryWidth, detailWidth: detailWidth)
    }
    if mode == .tablet {
        // A tablet's layout has no detail column: two panes at most, and a detail over them. One pane makes
        // the detail a page the host routes to. A width the caller does not know keeps two panes rather
        // than collapsing on a guess.
        if measured && fit(false) == .singlePane { return FlareWorkspacePresentation(paneMode: .singlePane, detail: routed) }
        return FlareWorkspacePresentation(paneMode: .dualPane, detail: hasDetail ? .overlay : .hidden)
    }
    let paneMode: FlareWorkspacePaneMode = measured ? fit(hasDetail) : (hasDetail ? .triplePane : .dualPane)
    switch paneMode {
    case .triplePane: return FlareWorkspacePresentation(paneMode: .triplePane, detail: .inline)
    // Two panes: a detail opens over the chat rather than crushing the navigation.
    case .dualPane: return FlareWorkspacePresentation(paneMode: .dualPane, detail: hasDetail ? .overlay : .hidden)
    case .singlePane: return FlareWorkspacePresentation(paneMode: .singlePane, detail: routed)
    }
}

public func resolveApplicationNavigationPresentation(
    _ mode: FlareApplicationResponsiveMode
) -> FlareApplicationNavigationPresentation {
    switch mode {
    case .mobile: return .bottom
    case .tablet: return .rail
    case .desktop: return .sidebar
    case .wideDesktop: return .expandedSidebar
    }
}

/// One host state per pane, plus the cross-pane banner. Contacts, settings,
/// search and media all come through here, so the fallback text stays generic
/// and the panes resolve through the same `WorkspacePaneView` the inbox uses.
public struct FlareWorkspaceState: Sendable, Equatable {
    public var primary: FlareWorkspacePaneState
    public var content: FlareWorkspacePaneState
    public var detail: FlareWorkspacePaneState
    public var banner: FlareWorkspaceBanner?

    public init(primary: FlareWorkspacePaneState = .init(),
                content: FlareWorkspacePaneState = .init(),
                detail: FlareWorkspacePaneState = .init(),
                banner: FlareWorkspaceBanner? = nil) {
        self.primary = primary; self.content = content
        self.detail = detail; self.banner = banner
    }

    func pane(_ pane: FlareApplicationWorkspacePane) -> FlareWorkspacePaneState {
        switch pane {
        case .primary: return primary
        case .content: return content
        case .detail: return detail
        }
    }
}
