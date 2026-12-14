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

extension Text {
    /// Keep the literal spacing of names such as “测试群2”. Chinese system
    /// typesetting automatically inserts a gap at a Han/ASCII boundary.
    static func flareTitle(_ title: String) -> Text {
        guard #available(iOS 17, macOS 14, *) else { return Text(verbatim: title) }
        let scalars = title.unicodeScalars
        let mixed = zip(scalars, scalars.dropFirst()).contains { left, right in
            (left.properties.isIdeographic && right.isASCII && CharacterSet.alphanumerics.contains(right)) ||
            (right.properties.isIdeographic && left.isASCII && CharacterSet.alphanumerics.contains(left))
        }
        return Text(verbatim: title).typesettingLanguage(Locale.Language(identifier: "en-US"), isEnabled: mixed)
    }
}

/// The visible controls live in one row, including the return action in a pushed page.
struct FlareScreenHeaderModifier<Actions: View>: ViewModifier {
    let title: String
    let onBack: (() -> Void)?
    let backDisabled: Bool
    let actions: Actions
    var interceptsBack = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented

    private var back: (() -> Void)? {
        if let onBack { return onBack }
        guard isPresented else { return nil }
        return { dismiss() }
    }

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: FlareSizes.readableWidth)
            // A page fills its column from the top: content shorter than the screen (a loading spinner) would
            // otherwise be centred, and the header inset with it.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(FlareColors.of(scheme, brand: brand).bgPrimary.ignoresSafeArea())
            .environment(\.flareScreenTitle, title)
            .safeAreaInset(edge: .top, spacing: .zero) {
                FlarePageHeader(title: title, back: back, backDisabled: backDisabled, actions: actions)
            }
            .modifier(FlareSurfaceHeaderDeclaration(back: back))
            .flareLayerDismissDisabled(backDisabled)
            .flareStackPage(interceptBack: interceptsBack ? onBack : nil, backDisabled: backDisabled)
    }
}

struct FlarePageHeader<Actions: View>: View {
    let title: String
    let back: (() -> Void)?
    let backDisabled: Bool
    let actions: Actions
    var backLabel: String? = nil
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareCompactOverlays) private var compact
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .headline) private var scale: CGFloat = 1

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        let role = compact ? FlareTextRoles.subPageTitleMobile : FlareTextRoles.screenTitle
        HStack(spacing: 3) {
            if let back {
                IconButtonView(icon: "back", accessibilityLabel: backLabel ?? strings.back,
                               disabled: backDisabled, action: back)
                    .flipsForRightToLeftLayoutDirection(true)
            }
            if !title.isEmpty {
                Text.flareTitle(title)
                    .font(.system(size: role.fontSize * scale, weight: .semibold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: FlareSizes.spacingXs)
            actions
        }
        .environment(\.flareHeaderIcons, true)
        .foregroundColor(colors.textPrimary)
        .padding(.leading, back == nil ? FlareSizes.controlPadXMd : compact ? 5 : FlareSizes.spacingXs)
        .padding(.trailing, compact ? FlareSizes.spacingMd : FlareSizes.spacing2sm)
        .frame(minHeight: compact ? FlareSizes.headerHeightMobile : FlareSizes.headerHeight)
        .background(colors.bgPrimary)
        .overlay(alignment: .bottom) { colors.borderPrimary.frame(height: 1) }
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
