import SwiftUI

extension FlareRestoreScreen.Status {
    func label(_ copy: FlareAppStrings) -> String {
        switch self {
        case .restoreInProgress: copy.restoreInProgress
        case .restoreSlow: copy.restoreSlow
        case .restoreFailedTitle: copy.restoreFailedTitle
        case .sessionExpiredTitle: copy.restoreExpiredTitle
        }
    }
}

extension FlareRestoreScreen.Action {
    func label(_ copy: FlareAppStrings, kit: FlareStrings) -> String {
        switch self {
        case .retry: kit.retry
        case .signIn: copy.restoreSignInAgain
        }
    }
}

/// The full-page waiting, retry and sign-in-again states. The host replaces this page with its
/// destination or sign-in form for `.none` or `.signIn`. Both sign-in actions request the host's normal login flow.
public struct FlareRestoreScreenView: View {
    private let screen: FlareRestoreScreen
    private let onAction: (FlareRestoreScreen.Action) -> Void
    @Environment(\.flareAppStrings) private var copy
    @Environment(\.flareStrings) private var kit
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @ScaledMetric(relativeTo: .title3) private var titleSize = FlareSizes.fontSize4xl
    @ScaledMetric(relativeTo: .body) private var statusSize = FlareSizes.fontSizeLg
    @AccessibilityFocusState private var titleFocused: Bool

    public init(screen: FlareRestoreScreen, onAction: @escaping (FlareRestoreScreen.Action) -> Void) {
        self.screen = screen
        self.onAction = onAction
    }

    public var body: some View {
        if let status = screen.status {
            FlareScreen(surface: .surface, scroll: false) {
                GeometryReader { viewport in
                    ScrollView {
                        panel(status)
                            .multilineTextAlignment(.center)
                            .padding(FlareSizes.spacingLg)
                            .frame(maxWidth: .infinity, minHeight: viewport.size.height)
                    }
                }
            }
        }
    }

    private func panel(_ status: FlareRestoreScreen.Status) -> some View {
        let colors = FlareColors.of(scheme, brand: brand)
        return VStack(spacing: FlareSizes.spacing2xl) {
            VStack(spacing: FlareSizes.spacing2md) {
                FlareBrandLogo(size: FlareSizes.componentRestoreLogoSize)
                    .accessibilityHidden(true)
                Text(screen.action == nil ? copy.authBrandProduct : status.label(copy))
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($titleFocused)
                    .onAppear { titleFocused = screen.action != nil }
            }
            if let action = screen.action {
                buttons(action)
            } else {
                HStack(spacing: FlareSizes.spacingSm) {
                    ProgressView().controlSize(.small).tint(colors.primaryText)
                        .accessibilityHidden(true)
                    Text(status.label(copy))
                        .font(.system(size: statusSize))
                        .foregroundColor(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .onAppear { flareAnnounce(status.label(copy)) }
                .onChange(of: status) { flareAnnounce($0.label(copy)) }
            }
        }
        .id(screen.kind)
    }

    private func buttons(_ action: FlareRestoreScreen.Action) -> some View {
        VStack(spacing: FlareSizes.spacingSm) {
            ButtonView(label: action.label(copy, kit: kit), size: .lg) { onAction(action) }
            if action == .retry {
                ButtonView(label: copy.restoreSwitchAccount, variant: .text, maintainTouchTarget: true) {
                    onAction(.signIn)
                }
            }
        }
    }
}
