import SwiftUI

/// Page surface for `FlareScreen` — mirrors the Vue contract.
public enum FlareScreenSurface { case canvas, surface, brand }

func flareContentMaxWidth(_ value: CGFloat?) -> CGFloat? {
    guard let value, value.isFinite, value > 0 else { return nil }
    return value
}

/// FlareScreen — the base page scaffold every Flare business page builds on.
///
/// It owns the themed page surface (auto light/dark via `@Environment(\.colorScheme)`,
/// which follows the OS unless the app forces `.preferredColorScheme`), an optional
/// header (back / title / actions), and a scrollable body. Business code
/// writes `FlareScreen(title: "设置", onBack: pop) { … }` and gets a consistent,
/// fully themeable page — no page-level colours are hard-coded.
public struct FlareScreen<Content: View>: View {
    private let backLabel: String?
    private let title: String?
    private let onBack: (() -> Void)?
    private let surface: FlareScreenSurface
    private let padded: Bool
    private let scroll: Bool
    private let actions: AnyView?
    private let contentMaxWidth: CGFloat?
    private let content: Content
    private var onRefresh: (() async -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(
        title: String? = nil,
        onBack: (() -> Void)? = nil,
        surface: FlareScreenSurface = .surface,
        padded: Bool = false,
        scroll: Bool = true,
        actions: AnyView? = nil,
        backLabel: String? = nil,
        contentMaxWidth: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.contentMaxWidth = flareContentMaxWidth(contentMaxWidth)
        self.backLabel = backLabel
        self.title = title
        self.onBack = onBack
        self.surface = surface
        self.padded = padded
        self.scroll = scroll
        self.actions = actions
        self.content = content()
    }

    private var hasHeader: Bool { title != nil || onBack != nil || actions != nil }

    /// Enable pull on the scroll body only. The header and bottom actions stay fixed.
    func pullToRefresh(enabled: Bool, perform: @escaping () async -> Void) -> Self {
        var screen = self
        screen.onRefresh = enabled ? perform : nil
        return screen
    }

    private var pageContent: some View {
        content
            .padding(padded ? FlareSizes.spacingLg : 0)
            .frame(maxWidth: contentMaxWidth ?? .infinity)
            .frame(maxWidth: .infinity)
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let base: Color = surface == .surface ? colors.bgPrimary : colors.bgSecondary
        VStack(spacing: 0) {
            if hasHeader {
                FlarePageHeader(title: title ?? "", back: onBack, backDisabled: false,
                                actions: actions, backLabel: backLabel)
            }
            if scroll {
                Group {
                    if let onRefresh {
                        FlareRefreshScrollView(onRefresh: onRefresh) { pageContent }
                    } else {
                        ScrollView { pageContent }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                pageContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A page with a way back is not its destination's root: a shell hides its phone navigation under it.
        .flareDestinationDepth(onBack != nil)
        .modifier(FlareSurfaceHeaderDeclaration(back: onBack))
        .background(
            ZStack {
                base
                if surface == .brand {
                    LinearGradient(colors: [colors.primary.opacity(0.16), Color.clear],
                                   startPoint: .top, endPoint: .center)
                }
            }
            .ignoresSafeArea()
        )
    }
}

public extension FlareSizes {
    /// Offset for notices floating above a phone page.
    static var screenHeaderHeight: CGFloat { headerHeightMobile }
}

/// The visible page's own way back, consumed by a drawer before its outer close action.
struct FlareSurfaceHeaderClaim: Equatable {
    let id: UUID
    let back: () -> Void
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

struct FlareSurfaceHeaderKey: PreferenceKey {
    static var defaultValue: FlareSurfaceHeaderClaim? { nil }
    static func reduce(value: inout FlareSurfaceHeaderClaim?, nextValue: () -> FlareSurfaceHeaderClaim?) {
        if let next = nextValue() { value = next }
    }
}

private final class FlareSurfaceBackAction {
    let id = UUID()
    var back: (() -> Void)?
}

struct FlareSurfaceHeaderDeclaration: ViewModifier {
    let back: (() -> Void)?
    @State private var action = FlareSurfaceBackAction()
    func body(content: Content) -> some View {
        // Update the non-observable relay without changing preference identity on every render.
        // A drawer retaining the claim must always invoke the currently rendered page callback.
        action.back = back
        return content.preference(key: FlareSurfaceHeaderKey.self,
                                  value: back == nil ? nil : FlareSurfaceHeaderClaim(id: action.id, back: { action.back?() }))
    }
}
