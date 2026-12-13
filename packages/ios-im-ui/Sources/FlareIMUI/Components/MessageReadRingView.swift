import SwiftUI

/// Time starts at twelve. The positive y axis points down in SwiftUI, so a
/// positive sweep from the top grows through the right half of the circle.
struct MessageReadSector: Shape {
    let fraction: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let start = -Double.pi / 2
        path.move(to: center)
        path.addArc(center: center, radius: min(rect.width, rect.height) / 2,
                    startAngle: .radians(start), endAngle: .radians(start + fraction * 2 * .pi),
                    clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// The visible mark and the button have different sizes. Keep the mark constant
/// as counts change, including the transition to everyone having read it.
struct MessageReadRingView: View {
    let ring: FlareMessageReadRing
    let color: Color

    var body: some View {
        let size = FlareSizes.componentReadReceiptRingSize
        let line = FlareSizes.spacing3xs
        ZStack {
            switch ring.state {
            case .none:
                Circle().strokeBorder(color, lineWidth: line)
            case .partial:
                Circle().strokeBorder(color, lineWidth: line)
                MessageReadSector(fraction: ring.fraction).fill(color)
            case .all:
                Circle().fill(color)
                MessageSingleCheckShape()
                    .stroke(style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                    .blendMode(.destinationOut)
            }
        }
        .compositingGroup()
        .frame(width: size, height: size)
    }
}

/// The timeline draws the tip outside its scrolling content, above adjacent rows.
private struct MessageReceiptTipKey: PreferenceKey {
    struct Tip {
        let trigger: Anchor<CGRect>
        let label: String
        let hovered: Bool
    }

    static var defaultValue: Tip? { nil }
    static func reduce(value: inout Tip?, nextValue: () -> Tip?) {
        if let next = nextValue(), value == nil || next.hovered { value = next }
    }
}

struct MessageReceiptTip: ViewModifier {
    let label: String
    var focused = false
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .onHover { hovered = $0 }
            .anchorPreference(key: MessageReceiptTipKey.self, value: .bounds) {
                hovered || focused ? .init(trigger: $0, label: label, hovered: hovered) : nil
            }
    }
}

extension View {
    func flareMessageReceiptTips() -> some View {
        overlayPreferenceValue(MessageReceiptTipKey.self) { tip in
            if let tip {
                GeometryReader { geometry in
                    let trigger = geometry[tip.trigger]
                    if CGRect(origin: .zero, size: geometry.size).intersects(trigger) {
                        MessageReceiptTipLayout(trigger: trigger) {
                            MessageReceiptTipLabel(label: tip.label)
                        }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

private struct MessageReceiptTipLabel: View {
    let label: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        Text(label)
            .font(FlareTextRoles.caption.font)
            .foregroundColor(colors.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, FlareSizes.spacingXs)
            .padding(.horizontal, FlareSizes.spacingSm)
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusSm).fill(colors.bgElevated))
            .flareShadow(FlareShadows.of(scheme).md)
    }
}

struct MessageReceiptTipLayout: Layout {
    let trigger: CGRect

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        guard let tip = subviews.first else { return }
        let size = tip.sizeThatFits(.init(width: bounds.width, height: nil))
        let origin = origin(in: bounds.size, tip: size)
        tip.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                  proposal: ProposedViewSize(size))
    }

    /// Prefer below the time. On the last row the tip moves above the mark and
    /// towards the free space to its left, clear of the pointer.
    func origin(in window: CGSize, tip: CGSize) -> CGPoint {
        let gap = FlareSizes.spacingSm
        let below = trigger.maxY + gap
        let fitsBelow = below + tip.height <= window.height
        let right = fitsBelow ? trigger.maxX : trigger.minX - gap
        let x = min(right - tip.width, window.width - tip.width)
        let y = fitsBelow ? below : trigger.minY - gap - tip.height
        return CGPoint(x: max(0, x), y: max(0, y))
    }
}
