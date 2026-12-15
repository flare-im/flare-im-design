import SwiftUI

func flareAccountWalletColumnCount(width: CGFloat, count: Int) -> Int {
    count > 1 && width >= FlareSizes.primaryPaneMinWidth * 2 + FlareSizes.spacingMd ? 2 : 1
}

struct FlareAccountWalletGrid: Layout {
    private func geometry(_ proposal: ProposedViewSize, _ subviews: Subviews) -> (CGFloat, Int, CGFloat, [CGFloat]) {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? FlareSizes.primaryPaneMinWidth
        let columns = flareAccountWalletColumnCount(width: width, count: subviews.count)
        let cell = max(0, (width - FlareSizes.spacingMd * CGFloat(columns - 1)) / CGFloat(columns))
        var heights: [CGFloat] = []
        for index in subviews.indices {
            let row = index / columns
            if row == heights.count { heights.append(0) }
            heights[row] = max(heights[row], subviews[index].sizeThatFits(ProposedViewSize(width: cell, height: nil)).height)
        }
        return (width, columns, cell, heights)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let (width, _, _, heights) = geometry(proposal, subviews)
        return CGSize(width: width, height: heights.reduce(0, +) + CGFloat(max(0, heights.count - 1)) * FlareSizes.spacingMd)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let (_, columns, cell, heights) = geometry(ProposedViewSize(width: bounds.width, height: nil), subviews)
        for index in subviews.indices {
            let row = index / columns
            let y = heights.prefix(row).reduce(0, +) + CGFloat(row) * FlareSizes.spacingMd
            subviews[index].place(at: CGPoint(x: bounds.minX + CGFloat(index % columns) * (cell + FlareSizes.spacingMd), y: bounds.minY + y),
                                 anchor: .topLeading, proposal: ProposedViewSize(width: cell, height: nil))
        }
    }
}

/// Two semantic groups: trailing controls on one row, leading controls when wrapped.
struct FlareAccountHeaderLayout: Layout {
    private func sizes(_ subviews: Subviews, width: CGFloat?) -> [CGSize] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let items = sizes(subviews, width: proposal.width)
        let width = proposal.width ?? items.map(\.width).reduce(0, +) + FlareSizes.spacingMd
        let wrapped = items.map(\.width).reduce(0, +) + FlareSizes.spacingMd > width
        return CGSize(width: width, height: wrapped ? items.map(\.height).reduce(0, +) + FlareSizes.spacingMd : items.map(\.height).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let items = sizes(subviews, width: bounds.width)
        let wrapped = items.map(\.width).reduce(0, +) + FlareSizes.spacingMd > bounds.width
        var y = bounds.minY
        for index in subviews.indices {
            let size = items[index]
            let x = !wrapped && index > 0 ? bounds.maxX - size.width : bounds.minX
            subviews[index].place(at: CGPoint(x: x, y: wrapped ? y : bounds.minY + ((items.map(\.height).max() ?? 0) - size.height) / 2), anchor: .topLeading, proposal: ProposedViewSize(size))
            y += size.height + FlareSizes.spacingMd
        }
    }
}
