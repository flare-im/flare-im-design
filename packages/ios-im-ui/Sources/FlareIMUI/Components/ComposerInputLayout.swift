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

/// The same two children stay mounted across edits, panel changes and resizes.
/// The phone's expand key lives beside the field. On wide screens it is the
/// first key in the tool row, so it participates in the measured button width.
struct ComposerInputLayout: Layout {
    let phone: Bool
    let hasNewline: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? FlareSizes.chatMinWidth
        let frames = frames(width: width, subviews: subviews)
        return CGSize(width: width, height: frames.tools.maxY)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = frames(width: bounds.width, subviews: subviews)
        for (child, frame) in zip(subviews, [positions.field, positions.tools]) {
            child.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                        proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> (field: CGRect, tools: CGRect) {
        let tools = subviews[1].sizeThatFits(ProposedViewSize(width: phone ? width : nil, height: nil))
        let reserved = tools.width + FlareSizes.spacingLg
        let stacked = phone || composerNeedsSecondRow(
            singleLineWidth: subviews[0].sizeThatFits(.unspecified).width,
            containerWidth: width, buttonWidth: reserved, hasNewline: hasNewline)
        let available = stacked ? width : max(0, width - reserved)
        let field = subviews[0].sizeThatFits(ProposedViewSize(width: available, height: nil))
        let rowHeight = stacked ? field.height : max(field.height, tools.height)
        return (
            CGRect(x: 0, y: (rowHeight - field.height) / 2, width: available, height: field.height),
            CGRect(x: width - tools.width, y: stacked ? rowHeight : rowHeight - tools.height,
                   width: tools.width, height: tools.height)
        )
    }
}
