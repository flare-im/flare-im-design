import SwiftUI

/// All widths are content widths, measured before assigning either row a frame.
/// Exactly fitting text stays inline, regardless of the preceding layout.
func composerNeedsSecondRow(singleLineWidth: CGFloat, containerWidth: CGFloat,
                            buttonWidth: CGFloat, hasNewline: Bool) -> Bool {
    hasNewline || singleLineWidth > containerWidth - buttonWidth
}

enum ComposerFocus: Equatable {
    case idle, pointer, keyboard

    var thickness: CGFloat {
        self == .keyboard ? FlareSizes.componentFocusRingWidth : 1  // hairline
    }

    func color(_ colors: FlareColors) -> Color {
        switch self {
        case .idle: return colors.borderPrimary
        case .pointer: return colors.borderHover
        case .keyboard: return colors.primary
        }
    }
}

/// On the phone the field and expand key receive separate, exact widths.
/// An HStack can treat the empty UIKit editor as inflexible because its
/// intrinsic (unconstrained) width deliberately excludes the placeholder.
/// On wide screens expand is the first key in the measured tool row.
struct ComposerInputLayout: Layout {
    let phone: Bool
    let hasNewline: Bool
    let expanded: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? FlareSizes.chatMinWidth
        let frames = frames(width: width, subviews: subviews)
        return CGSize(width: width, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = frames(width: bounds.width, subviews: subviews)
        for (child, frame) in zip(subviews, positions) {
            child.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                        proposal: ProposedViewSize(frame.size))
        }
    }

    static func phoneFrames(width: CGFloat, fieldHeight: CGFloat, expanded: Bool) -> [CGRect] {
        let key = FlareSizes.componentComposerActionWidth
        let fieldWidth = max(0, width - key)
        let height = max(key, fieldHeight)
        return [
            CGRect(x: 0, y: 0, width: fieldWidth, height: height),
            CGRect(x: fieldWidth, y: expanded ? height - key : 0, width: key, height: key),
            CGRect(x: 0, y: height, width: width, height: key)
        ]
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        if phone {
            let fieldWidth = max(0, width - FlareSizes.componentComposerActionWidth)
            let field = subviews[0].sizeThatFits(ProposedViewSize(width: fieldWidth, height: nil))
            return Self.phoneFrames(width: width, fieldHeight: field.height, expanded: expanded)
        }
        let tools = subviews[1].sizeThatFits(.unspecified)
        let reserved = tools.width + FlareSizes.spacingLg
        let stacked = composerNeedsSecondRow(
            singleLineWidth: subviews[0].sizeThatFits(.unspecified).width,
            containerWidth: width, buttonWidth: reserved, hasNewline: hasNewline)
        let available = stacked ? width : max(0, width - reserved)
        let field = subviews[0].sizeThatFits(ProposedViewSize(width: available, height: nil))
        let rowHeight = stacked ? field.height : max(field.height, tools.height)
        return [
            CGRect(x: 0, y: (rowHeight - field.height) / 2, width: available, height: field.height),
            CGRect(x: width - tools.width, y: stacked ? rowHeight : (rowHeight - tools.height) / 2,
                   width: tools.width, height: tools.height)
        ]
    }
}

/// The shell chooses the control sizes independently of the draft's available width.
struct ComposerMetrics {
    let band: Bool
    var text: EdgeInsets {
        guard band else { return EdgeInsets(top: 0, leading: FlareSizes.spacingLg, bottom: 0, trailing: 0) }
        return EdgeInsets(top: FlareSizes.spacing2sm, leading: 9, bottom: FlareSizes.spacing2sm, trailing: 0)
    }
    var stripKey: CGSize {
        band ? CGSize(width: FlareSizes.touchTargetMin, height: FlareSizes.touchTargetMin)
            : CGSize(width: FlareSizes.componentComposerToolbarIcon, height: FlareSizes.controlHeightSm)
    }
    var stripInset: CGFloat { band ? FlareSizes.spacing2xs : 0 }
    var toolWidth: CGFloat? { band ? nil : FlareSizes.componentComposerToolbarIcon }
    var toolHeight: CGFloat? { band ? nil : 36 }
}
