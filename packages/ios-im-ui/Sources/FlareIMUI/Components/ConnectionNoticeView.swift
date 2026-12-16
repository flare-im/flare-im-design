import SwiftUI

/// The connection strip (L2, L3) an app places once, at the top of the conversation list. Spec:
/// IM/ConnectionNotice (`ConnectionNoticeView`).
///
/// The host hands in the core SDK's connection status (`connection://status`) as it arrives; what shows
/// when is ``FlareConnectionNoticeTracker``'s call (`spec/connection-notice-vectors.json`, the same in
/// every kit); the title slot's label (L1) is ``ConnectionLabel``. The strip is one line of
/// ``FlareConnectionStrip/height`` whatever its words and action, and opens and closes with a height
/// transition of ``FlareMotion/normal`` (none under reduced motion), so it moves the list once per outage. An
/// action is drawn only when the host passes its handler. The words are announced when they change.
public struct ConnectionNoticeView: View {
    private let status: FlareConnectionStatus?
    private let floating: Bool
    private let onRetry: (() -> Void)?
    private let onSignIn: (() -> Void)?
    private let onUpdate: (() -> Void)?
    private let onDiagnose: (() -> Void)?
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tracker = FlareConnectionNoticeTracker()
    @State private var model = FlareConnectionNoticeModel.hidden

    /// - Parameters:
    ///   - status: the latest `connection://status`; nil before the SDK has reported one.
    ///   - floating: hang the strip over the content (``StatusBannerView`` `floating`).
    ///   - onRetry: reconnect now (the SDK's `connection.reconnectNow`), offered once reconnecting keeps failing.
    ///   - onSignIn: sign in again, offered when the session was kicked or expired.
    ///   - onUpdate: open the app update, offered when the server requires a newer app.
    ///   - onDiagnose: open the network diagnostics, offered while the service is unavailable.
    public init(status: FlareConnectionStatus?, floating: Bool = false, onRetry: (() -> Void)? = nil,
                onSignIn: (() -> Void)? = nil, onUpdate: (() -> Void)? = nil, onDiagnose: (() -> Void)? = nil) {
        self.status = status; self.floating = floating
        self.onRetry = onRetry; self.onSignIn = onSignIn; self.onUpdate = onUpdate; self.onDiagnose = onDiagnose
    }

    private func handler(_ action: FlareConnectionNoticeAction?) -> (() -> Void)? {
        switch action {
        case .retry: return onRetry
        case .signIn: return onSignIn
        case .update: return onUpdate
        case .diagnose: return onDiagnose
        case nil: return nil
        }
    }

    public var body: some View {
        Group {
            // A strip slides under its own edge; a floating card keeps its shadow.
            if floating { stack } else { stack.clipped() }
        }
        .animation(reduceMotion ? nil : FlareMotion.normalAnimation, value: model.visible)
        .task(id: status) { await flareFollowConnection(status, tracker: tracker) { model = $0 } }
        .onChange(of: model.visible ? model.message(strings) : nil) { message in
            if let message { flareAnnounce(message) }
        }
    }

    private var stack: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let perform = handler(model.action)
        return VStack(alignment: .trailing, spacing: FlareSizes.spacingXs) {
            if model.badge {
                Text(strings.connectionDevelopmentMode)
                    .font(.system(size: FlareSizes.fontSizeXs, weight: .medium))
                    .foregroundColor(colors.warningText)
                    .padding(.horizontal, FlareSizes.spacingSm)
                    .padding(.vertical, FlareSizes.spacing3xs)
                    .background(Capsule().fill(colors.warning.opacity(FlareOpacity.tintWeak)))
            }
            if model.visible {
                StatusBannerView(text: model.message(strings) ?? "", tone: model.tone == .danger ? .danger : .neutral,
                                 dot: model.tone == .danger, pulse: model.tone == .neutral,
                                 actionText: perform == nil ? nil : model.action?.label(strings),
                                 onAction: perform, floating: floating,
                                 // Above the list, the strip runs across the pane, not a card in it.
                                 strip: !floating, lineLimit: 1,
                                 minHeight: floating ? nil : FlareConnectionStrip.height)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

/// The connection strip's one-line height: the action target and the strip padding.
public enum FlareConnectionStrip {
    public static let height: CGFloat = FlareSizes.touchTarget + FlareSizes.spacingSm * 2
}

/// The connection label (L1) for a title slot. Spec: IM/ConnectionLabel (`ConnectionLabel`).
///
/// The host hands in the core SDK's connection status as it arrives; once an outage or a catch-up has lasted
/// two seconds it says 连接中… / 等待网络… / 收取中… with the sync ring, and keeps it at least a second
/// (``FlareConnectionNoticeTracker``). While quiet it draws `content`, the slot's own content, so the swap
/// keeps the slot's height and never moves the page.
public struct ConnectionLabel<Content: View>: View {
    private let status: FlareConnectionStatus?
    private let content: Content
    @Environment(\.flareStrings) private var strings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ScaledMetric private var textSize: CGFloat = FlareSizes.fontSizeMd
    @State private var tracker = FlareConnectionNoticeTracker()
    @State private var model = FlareConnectionNoticeModel.hidden

    public init(status: FlareConnectionStatus?, @ViewBuilder content: () -> Content) {
        self.status = status; self.content = content()
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let words = model.labelText(strings)
        Group {
            if let words {
                HStack(spacing: FlareSizes.spacing2xs) {
                    FlareSyncRing(size: 14)
                    Text(words).font(.system(size: textSize)).foregroundColor(colors.textSecondary).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            } else {
                content
            }
        }
        .task(id: status) { await flareFollowConnection(status, tracker: tracker) { model = $0 } }
        .onChange(of: words) { words in if let words { flareAnnounce(words) } }
    }
}

public extension ConnectionLabel where Content == EmptyView {
    init(status: FlareConnectionStatus?) { self.init(status: status) { EmptyView() } }
}

/// Observes `status`, then hands over what the tracker presents whenever it turns over, until the next status.
@MainActor
func flareFollowConnection(_ status: FlareConnectionStatus?, tracker: FlareConnectionNoticeTracker,
                           update: (FlareConnectionNoticeModel) -> Void) async {
    tracker.observe(status ?? FlareConnectionStatus(phase: .idle), nowMs: flareConnectionNowMs())
    var last: FlareConnectionNoticeModel?
    while !Task.isCancelled {
        let now = flareConnectionNowMs()
        let next = tracker.present(nowMs: now)
        if next != last { update(next); last = next }
        guard let wake = tracker.nextChangeAt(nowMs: now) else { return }
        try? await Task.sleep(nanoseconds: UInt64(max(0, wake - now)) * 1_000_000)
    }
}

private func flareConnectionNowMs() -> Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
