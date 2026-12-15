import SwiftUI

/// Lucide paths use a 24-point canvas. Keep the stroke proportional to the icon, including on desktop.
struct StrokeGlyphView: View {
    let path: Path
    let size: CGFloat

    var body: some View {
        let scale = size / StrokeGlyphs.viewBox
        let style = StrokeStyle(lineWidth: StrokeGlyphs.stroke * scale, lineCap: .round, lineJoin: .round)
        path.applying(CGAffineTransform(scaleX: scale, y: scale))
            .stroke(style: style)
            .frame(width: size, height: size)
    }
}
