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
    @ScaledMetric(relativeTo: .title3) private var titleSize: CGFloat = 21
    @ScaledMetric(relativeTo: .body) private var statusSize = FlareSizes.fontSizeMd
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
                    .frame(width: 74, height: 74)
                    .background {
                        ForEach([80, 98], id: \.self) { side in
                            RoundedRectangle(cornerRadius: CGFloat(side) * 0.4)
                                .stroke(colors.primary.opacity(side == 80 ? 0.15 : 0.08), lineWidth: 1.5)
                                .frame(width: CGFloat(side), height: CGFloat(side))
                        }
                    }
                    .accessibilityHidden(true)
                Text(screen.action == nil ? copy.authBrandProduct : status.label(copy))
                    .font(.system(size: titleSize, weight: .semibold)).tracking(-0.45)
                    .foregroundColor(colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($titleFocused)
                    .onAppear { titleFocused = screen.action != nil }
            }
            if let action = screen.action {
                buttons(action)
            } else {
                HStack(spacing: FlareSizes.spacingSm) {
                    FlareSyncRing(size: 20)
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

/// The same progress mark is used for restore, first read and the sync status.
struct FlareSyncRing: View {
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spinning = false

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        Circle().strokeBorder(colors.bgSelected, lineWidth: 2)
            .overlay {
                Circle().inset(by: 1).trim(from: 0, to: 0.25)
                    .stroke(colors.primary, lineWidth: 2)
                    .rotationEffect(.degrees(spinning && !reduceMotion ? 225 : -135))
                    .animation(reduceMotion ? nil : .linear(duration: 0.85).repeatForever(autoreverses: false), value: spinning)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .onAppear { spinning = true }
    }
}
