import SwiftUI

/// A page keeps its own focus while a child covers it. Pop cancellation and
/// unrelated transitions must not replay a bookmark for a different depth.
struct FlarePageFocus {
    private var depth = 0
    private var restore: (() -> Void)?

    mutating func appeared(depth: Int) {
        let action = self.depth == depth ? restore : nil
        self.depth = depth
        restore = nil
        action?()
    }

    mutating func disappearing(nextDepth: Int, capture: () -> (() -> Void)?) {
        restore = nextDepth > depth ? capture() : nil
    }
}

@MainActor
enum FlareEdgeBack {
    /// Only the top page may pop. An editor can request confirmation before
    /// changing the path. In that case UIKit must not also remove a page.
    static func begin(depth: Int, disabled: Bool, feedback: FlareFeedback?, inLayer: Bool,
                      intercept: (() -> Void)?) -> Bool {
        guard depth > 1, !disabled else { return false }
        if let feedback, feedback.blocksDesktopShortcuts {
            guard inLayer, feedback.layers.last?.kind == .drawer,
                  feedback.layers.last?.closing == false,
                  feedback.confirmRequest == nil, feedback.promptRequest == nil else { return false }
        }
        guard let intercept else { return true }
        intercept()
        return false
    }
}

private struct FlareScreenTitleKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

public extension EnvironmentValues {
    /// The title of the page a view is on (Vue `useFlareScreen().title`), so a panel there can leave out a heading
    /// that only repeats it (``VersionPanelView``). Set by ``SwiftUI/View/flareScreenHeader(_:onBack:backDisabled:actions:)``.
    var flareScreenTitle: String? {
        get { self[FlareScreenTitleKey.self] }
        set { self[FlareScreenTitleKey.self] = newValue }
    }
}

/// The visible controls live in one row, including the return action in a pushed page.
struct FlareScreenHeaderModifier<Actions: View>: ViewModifier {
    let title: String
    let onBack: (() -> Void)?
    let backDisabled: Bool
    let actions: Actions
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented

    private var back: (() -> Void)? {
        if let onBack { return onBack }
        guard isPresented else { return nil }
        return { dismiss() }
    }

    func body(content: Content) -> some View {
        content
            // A page fills its column from the top: content shorter than the screen (a loading spinner) would
            // otherwise be centred, and the header inset with it.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .environment(\.flareScreenTitle, title)
            .safeAreaInset(edge: .top, spacing: .zero) {
                FlarePageHeader(title: title, back: back, backDisabled: backDisabled, actions: actions)
            }
            .modifier(FlareSurfaceHeaderDeclaration(back: back))
            .flareLayerDismissDisabled(backDisabled)
            .flareStackPage(interceptBack: onBack, backDisabled: backDisabled)
    }
}

struct FlarePageHeader<Actions: View>: View {
    let title: String
    let back: (() -> Void)?
    let backDisabled: Bool
    let actions: Actions
    @Environment(\.flareStrings) private var strings

    var body: some View {
        ScreenHeaderView(title: title, leading: {
            if let back {
                IconButtonView(icon: "back", accessibilityLabel: strings.back,
                               disabled: backDisabled, action: back)
                    .flipsForRightToLeftLayoutDirection(true)
            }
        }, actions: { actions })
    }
}

public extension View {
    /// Pushed pages get a back button and interactive edge pop. An explicit `onBack` handles both
    /// paths when leaving needs a decision. `backDisabled` blocks either path during a save.
    func flareScreenHeader<Actions: View>(_ title: String, onBack: (() -> Void)? = nil, backDisabled: Bool = false,
                                          @ViewBuilder actions: () -> Actions = { EmptyView() }) -> some View {
        modifier(FlareScreenHeaderModifier(title: title, onBack: onBack, backDisabled: backDisabled, actions: actions()))
    }
}
