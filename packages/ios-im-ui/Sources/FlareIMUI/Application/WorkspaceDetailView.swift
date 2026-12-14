import SwiftUI

private struct WorkspaceDetailPresentationKey: EnvironmentKey {
    static let defaultValue = FlareWorkspaceDetailPresentation.route
}

public extension EnvironmentValues {
    /// The inspector's actual placement after scaling. Outside a workspace detail, assume a pushed page.
    var flareWorkspaceDetailPresentation: FlareWorkspaceDetailPresentation {
        get { self[WorkspaceDetailPresentationKey.self] }
        set { self[WorkspaceDetailPresentationKey.self] = newValue }
    }
}

/// An inspector inside a workspace's content pane. The shell/list already occupy their
/// widths, so use the available content width and the shared scaled minimum for chat.
public struct WorkspaceDetailView: View {
    private let primary: AnyView?
    private let content: AnyView
    private let detail: AnyView?
    @Environment(\.flareShellResponsiveMode) private var shellMode
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    /// The host routes a phone detail on the stack and supplies a single slot on wider layouts.
    public init(content: AnyView, detail: AnyView?) {
        self.primary = nil
        self.content = content
        self.detail = detail
    }

    /// A persistent list beside a flexible page, for destinations without a chat
    /// minimum width. The host selects this layout using the shell's wide modes.
    public init(primary: AnyView, content: AnyView) {
        self.primary = primary
        self.content = content
        self.detail = nil
    }

    static func primaryWidth(available: CGFloat) -> CGFloat {
        min(FlareSizes.primaryPaneDefaultWidth, available / 2)
    }

    static func placement(mode: FlareApplicationResponsiveMode, width: CGFloat,
                          textScale: CGFloat) -> FlareWorkspaceDetailPresentation {
        let plan = resolveWorkspacePresentation(mode, hasDetail: true, width: width,
                                                textScale: textScale, navigationWidth: 0, primaryWidth: 0)
        if mode != .mobile && plan.detail == .route { return .overlay }
        return plan.detail
    }

    public var body: some View {
        if let primary {
            GeometryReader { geometry in
                HStack(spacing: .zero) {
                    primary.frame(width: Self.primaryWidth(available: geometry.size.width))
                        .overlay(alignment: .trailing) { FlareHairline(.vertical) }
                    content.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        } else {
            inspector
        }
    }

    private var inspector: some View {
        GeometryReader { geometry in
            let mode = shellMode ?? resolveApplicationResponsiveMode(width: geometry.size.width)
            let placement = Self.placement(mode: mode, width: geometry.size.width, textScale: textScale)
            let width = min(geometry.size.width, FlareSizes.detailPaneDefaultWidth)
            // Keep the same subtrees when the inspector moves between overlay and inline.
            ZStack(alignment: .trailing) {
                content.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.trailing, detail != nil && placement == .inline ? width : 0)
                if let detail, placement != .route {
                    detail.frame(width: width)
                        .environment(\.flareWorkspaceDetailPresentation, placement)
                        .frame(maxHeight: .infinity)
                        .background(FlareColors.of(scheme, brand: brand).bgPrimary)
                        .overlay(alignment: .leading) { FlareHairline(.vertical) }
                }
            }
        }
    }
}
