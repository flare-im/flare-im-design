import SwiftUI

/// Semantic tone for a status banner.
public enum FlareStatusTone: String, Sendable {
    case info, success, warning, danger, neutral
}

/// Compact status strip (connection / sync / runtime state). Spec: General/StatusBanner (`StatusBannerView`).
/// A tone-tinted strip with an optional (optionally pulsing) dot and an optional inline underlined action.
///
/// `floating` is for a banner that a host lifts out of the page flow and hangs over the content
/// (a global connection notice, say). The inline form's fill is the tone at 10% — right on the
/// page's own surface, but as an overlay the content underneath shows straight through it and the
/// two sets of words collide. The floating form puts the tint on an opaque surface and adds the
/// elevation that says it is above the page.
///
/// A neutral strip uses the secondary surface, a brand link and no status dot or hairline.
public struct StatusBannerView: View {
    private let text: String
    private let tone: FlareStatusTone
    private let dot: Bool
    private let pulse: Bool
    private let actionText: String?
    private let onAction: (() -> Void)?
    private let floating: Bool
    private let strip: Bool
    private let dismissible: Bool
    private let onDismiss: (() -> Void)?
    /// The inline action shows but waits (R8: offline or busy disables, never hides).
    private let actionDisabled: Bool
    /// Cut the words short after this many lines (the connection strip keeps to one).
    private let lineLimit: Int?
    /// The strip's least height, padding included (the connection strip keeps one height whatever it says).
    private let minHeight: CGFloat?
    @Environment(\.flareAuthLayout) private var layout
    @Environment(\.flareStrings) private var strings
    @ScaledMetric private var noticeSize: CGFloat = FlareSizes.fontSizeLg
    @ScaledMetric private var textSize: CGFloat = FlareSizes.fontSizeMd
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.flareCompactOverlays) private var compact
    @State private var pulsing = false

    public init(text: String, tone: FlareStatusTone = .info, dot: Bool = true, pulse: Bool = false,
                actionText: String? = nil, onAction: (() -> Void)? = nil, floating: Bool = false,
                strip: Bool = false,
                dismissible: Bool = false, onDismiss: (() -> Void)? = nil, actionDisabled: Bool = false,
                lineLimit: Int? = nil, minHeight: CGFloat? = nil) {
        self.actionDisabled = actionDisabled; self.strip = strip
        self.lineLimit = lineLimit; self.minHeight = minHeight
        self.text = text; self.tone = tone; self.dot = dot; self.pulse = pulse
        self.actionText = actionText; self.onAction = onAction; self.floating = floating
        self.dismissible = dismissible; self.onDismiss = onDismiss
    }

    private func toneColor(_ colors: FlareColors) -> Color {
        switch tone {
        case .info: return colors.info
        case .success: return colors.success
        case .warning: return colors.warning
        case .danger: return colors.error
        case .neutral: return colors.textSecondary
        }
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        if layout.active {
            authNotice(colors)
                .onAppear { flareAnnounce(text) }
                .onChange(of: text) { flareAnnounce($0) }
        } else {
            stripNotice(colors)
        }
    }

    private func authNotice(_ colors: FlareColors) -> some View {
        let pending = tone == .info && actionText?.isEmpty == false && onAction != nil
        let (icon, ink): (String, Color) = switch tone {
        case .success: ("success", colors.authSuccess)
        case .danger: ("error", colors.errorText)
        case .warning: ("warning", colors.warningText)
        default: ("info", pending ? colors.textPrimary : colors.textSecondary)
        }
        let fontSize = (pending ? FlareSizes.fontSizeLg : FlareSizes.fontSizeXl) * layout.scale
        return HStack(spacing: 7) {
            if dot && !pending {
                IconView(icon, size: FlareSizes.iconSizeSm, color: ink)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.system(size: fontSize))
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: fontSize * 1.5, alignment: .leading)
            if let actionText, !actionText.isEmpty, let onAction {
                ButtonView(label: actionText, variant: .text, disabled: actionDisabled,
                           appearance: .text, action: onAction)
            }
            if dismissible, let onDismiss {
                IconButtonView(icon: "close", accessibilityLabel: strings.close, size: .sm, action: onDismiss)
            }
        }
        .padding(.leading, pending ? FlareSizes.spacingMd : 0)
        .padding(.vertical, pending ? 3 : 0)
        .background(pending ? colors.bgSecondary : .clear, in: RoundedRectangle(cornerRadius: FlareSizes.radiusLg))
    }

    private func stripNotice(_ colors: FlareColors) -> some View {
        let tint = toneColor(colors)
        let neutralStrip = strip && tone == .neutral
        return HStack(spacing: neutralStrip ? FlareSizes.spacing2sm : FlareSizes.spacingSm) {
            if dot && !neutralStrip {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                    .opacity(pulse && !reduceMotion && pulsing ? 0.35 : 1)
                    .animation(pulse && !reduceMotion
                        ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true)
                        : .default, value: pulsing)
                    .onAppear { if pulse && !reduceMotion { pulsing = true } }
            }
            Text(text)
                .font(.system(size: neutralStrip ? noticeSize : textSize))
                .foregroundColor(colors.textPrimary)
                .lineLimit(lineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionText, !actionText.isEmpty, onAction != nil {
                Button { onAction?() } label: {
                    Text(actionText)
                        .font(.system(size: neutralStrip ? noticeSize : textSize, weight: neutralStrip ? .medium : .semibold))
                        .underline(!neutralStrip)
                        .foregroundColor(neutralStrip ? colors.primaryText : colors.textPrimary)
                        .padding(.horizontal, !neutralStrip && Self.pointer ? FlareSizes.spacingSm : 0)
                        .frame(minWidth: neutralStrip || !Self.pointer ? FlareSizes.touchTarget : nil,
                               minHeight: neutralStrip ? (compact ? FlareSizes.controlHeightLg : FlareSizes.controlHeightMd)
                                   : Self.pointer ? 28 : FlareSizes.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(actionDisabled)
                .opacity(actionDisabled ? FlareOpacity.disabled : 1)
            }
            if dismissible, let onDismiss {
                IconButtonView(icon: "close", accessibilityLabel: strings.close, size: .sm, action: onDismiss)
            }
        }
        .padding(.horizontal, neutralStrip ? FlareSizes.spacingLg : FlareSizes.spacing2md)
        .padding(.vertical, neutralStrip ? 9 : FlareSizes.spacingSm)
        .frame(minHeight: minHeight)
        .background(
            RoundedRectangle(cornerRadius: radius)
                // Over content the tint alone is see-through; it needs a surface under it.
                .fill(floating ? AnyShapeStyle(colors.bgElevated) : AnyShapeStyle(Color.clear))
                .overlay(RoundedRectangle(cornerRadius: radius).fill(neutralStrip ? colors.bgSecondary : tint.opacity(0.10)))
                .shadow(color: .black.opacity(floating ? 0.12 : 0), radius: floating ? 10 : 0, y: floating ? 4 : 0)
        )
        .overlay(alignment: .bottom) {
            if neutralStrip {
                EmptyView()
            } else if strip {
                Rectangle().fill(tint.opacity(0.24)).frame(height: 1)
            } else {
                RoundedRectangle(cornerRadius: radius).stroke(tint.opacity(0.24), lineWidth: 1)
            }
        }
    }

    private var radius: CGFloat { strip ? 0 : FlareSizes.radiusLg }
    private static var pointer: Bool { flareDeviceIsPointerFirst() }
}
