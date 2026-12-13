import SwiftUI

/// The receipt status the SDK projects for a message (`MessageReceiptView.status`), and the final visual
/// projection of the orthogonal message lifecycle. Five states: there is no delivered one — a single check means
/// the server has the message, a double check that it was read (`spec/message-receipt-vectors.json`).
public enum FlareMessageDeliveryStatus: String, Sendable, CaseIterable {
    case pending, sending, sent, read, failed
}

public enum FlareMessageStatusVariant: Sendable {
    case tick, compact
}

/// The read receipt's double check (never the sent check's shape: read is not told apart by colour alone).
public struct MessageDoubleCheckShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / FlareSizes.iconSizeSm
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        }
        var path = Path()
        path.move(to: point(1.75, 8.5))
        path.addLine(to: point(4.5, 11.25))
        path.addLine(to: point(9.25, 5.75))
        path.move(to: point(6, 8.5))
        path.addLine(to: point(8.75, 11.25))
        path.addLine(to: point(14.25, 4.75))
        return path
    }
}

struct MessageSingleCheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / FlareSizes.iconSizeSm
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        }
        var path = Path()
        path.move(to: point(3.5, 8))
        path.addLine(to: point(6.5, 11))
        path.addLine(to: point(12.5, 4.75))
        return path
    }
}

public struct MessageStatusView: View {
    private let status: FlareMessageDeliveryStatus
    private let lifecycle: FlareMessageLifecycle?
    private let variant: FlareMessageStatusVariant
    private let tint: Color?
    private let resendDisabledReason: String?
    private let onResend: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @FocusState private var focused: Bool

    /// - Parameters:
    ///   - tint: Tint on the outgoing surface. Read and failed use their dedicated colors.
    ///   - resendDisabledReason: The reason retry is unavailable, also announced by VoiceOver.
    ///   - onResend: The failed badge is a retry control only with this listener.
    public init(
        status: FlareMessageDeliveryStatus,
        lifecycle: FlareMessageLifecycle? = nil,
        variant: FlareMessageStatusVariant = .tick,
        tint: Color? = nil,
        resendDisabledReason: String? = nil,
        onResend: (() -> Void)? = nil
    ) {
        self.status = status
        self.lifecycle = lifecycle
        self.variant = variant
        self.tint = tint
        self.resendDisabledReason = resendDisabledReason
        self.onResend = onResend
    }

    static func resendEnabled(_ status: FlareMessageDeliveryStatus, _ onResend: (() -> Void)?) -> Bool {
        status == .failed && onResend != nil
    }

    static func side(_ variant: FlareMessageStatusVariant) -> CGFloat {
        variant == .compact ? FlareSizes.fontSizeSm : FlareSizes.iconSizeSm
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let dim = Self.side(variant)
        let effectiveStatus = lifecycle?.visualStatus ?? status
        let label = flareMessageStatusText(effectiveStatus, strings: strings, resendDisabledReason: resendDisabledReason)
        if Self.resendEnabled(effectiveStatus, onResend) {
            Button { if resendDisabledReason == nil { onResend?() } } label: {
                glyph(colors, dim, effectiveStatus)
                    .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(resendDisabledReason != nil)
            .flareCompactLayout(width: dim, height: dim)
            .accessibilityLabel(label)
        } else {
            passiveMark(colors, dim, effectiveStatus)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .modifier(MessageReceiptTip(label: label, focused: focused))
        }
    }

    @ViewBuilder
    private func passiveMark(_ colors: FlareColors, _ dim: CGFloat, _ state: FlareMessageDeliveryStatus) -> some View {
        if #available(iOS 17.0, macOS 14.0, *), state == .sent || state == .read {
            glyph(colors, dim, state).focusable().focused($focused)
        } else {
            glyph(colors, dim, state)
        }
    }

    @ViewBuilder
    private func glyph(_ colors: FlareColors, _ dim: CGFloat, _ state: FlareMessageDeliveryStatus) -> some View {
        let stroke = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
        switch state {
        case .pending, .sending:
            FlareIconImage(name: state == .pending ? "more" : "clock", size: dim)
                .frame(width: dim, height: dim)
                .foregroundStyle(tint ?? colors.messageStatusPending)
        case .sent:
            MessageSingleCheckShape()
                .stroke(tint ?? colors.messageStatusSent, style: stroke)
                .frame(width: dim, height: dim)
        case .read:
            MessageDoubleCheckShape()
                .stroke(tint == nil ? colors.messageStatusRead : colors.messageStatusReadOnOutgoing, style: stroke)
                .frame(width: dim, height: dim)
        case .failed:
            FlareIconImage(name: "error", size: dim)
                .symbolVariant(.fill)
                .frame(width: dim, height: dim)
                .foregroundStyle(colors.messageStatusFailed)
        }
    }
}
