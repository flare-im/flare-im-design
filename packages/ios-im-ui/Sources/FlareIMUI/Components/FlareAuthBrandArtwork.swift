import SwiftUI

/// Linked chats in the shared 320 × 200 coordinate system. The canvas is
/// larger than the motif so the faint rings reach the edge of the panel.
struct FlareAuthBrandArtwork: View {
    let colors: FlareColors

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let scale = proxy.size.width / 320
                context.translateBy(x: size.width / 2 - 160 * scale, y: size.height / 2 - 100 * scale)
                context.scaleBy(x: scale, y: scale)
                orbits(context)
                incoming(context)
                reply(context)
                sparkle(context, center: CGPoint(x: 253, y: 26), radius: 22, color: colors.primaryText)
                sparkle(context, center: CGPoint(x: 281, y: 44), radius: 10, color: colors.primaryText.opacity(0.48))
            }
            .frame(width: proxy.size.width * 2.4, height: proxy.size.height * 3)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func orbits(_ canvas: GraphicsContext) {
        var context = canvas
        let factor: CGFloat = 320 * 2.07 / 700
        context.translateBy(x: 160, y: 116 + 380 * factor * 0.04)
        context.scaleBy(x: factor, y: factor)
        context.rotate(by: .degrees(-18))
        let ink = colors.authOrbit
        let gradient = Gradient(stops: [.init(color: ink.opacity(0), location: 0.02),
                                        .init(color: ink, location: 0.30),
                                        .init(color: ink, location: 0.78),
                                        .init(color: ink.opacity(0), location: 1)])
        let stroke = GraphicsContext.Shading.linearGradient(
            gradient, startPoint: CGPoint(x: 59, y: -181), endPoint: CGPoint(x: -59, y: 181))
        for (rx, ry) in [(258.0, 113.0), (318.0, 142.0), (384.0, 172.0)] {
            let ring = CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry)
            context.stroke(Path(ellipseIn: ring), with: stroke, lineWidth: 1.2)
        }
        context.fill(Path(ellipseIn: CGRect(x: 200, y: -73.6, width: 10, height: 10)),
                     with: .color(colors.primaryText.opacity(0.27)))
        context.fill(Path(ellipseIn: CGRect(x: -216, y: 102, width: 8, height: 8)),
                     with: .color(colors.primaryText.opacity(0.19)))
    }

    private func incoming(_ canvas: GraphicsContext) {
        var context = canvas
        context.translateBy(x: 117, y: 84)
        context.rotate(by: .degrees(-7))
        context.translateBy(x: -117, y: -84)
        var bubble = Path()
        bubble.move(to: CGPoint(x: 55, y: 13))
        bubble.addLine(to: CGPoint(x: 183, y: 13))
        bubble.addQuadCurve(to: CGPoint(x: 215, y: 45), control: CGPoint(x: 215, y: 13))
        bubble.addLine(to: CGPoint(x: 215, y: 91))
        bubble.addQuadCurve(to: CGPoint(x: 183, y: 123), control: CGPoint(x: 215, y: 123))
        bubble.addLine(to: CGPoint(x: 87, y: 123))
        bubble.addLine(to: CGPoint(x: 57, y: 143))
        bubble.addQuadCurve(to: CGPoint(x: 51, y: 140), control: CGPoint(x: 51, y: 147))
        bubble.addLine(to: CGPoint(x: 51, y: 123))
        bubble.addQuadCurve(to: CGPoint(x: 22, y: 91), control: CGPoint(x: 22, y: 122))
        bubble.addLine(to: CGPoint(x: 22, y: 45))
        bubble.addQuadCurve(to: CGPoint(x: 55, y: 13), control: CGPoint(x: 22, y: 13))
        bubble.closeSubpath()
        context.fill(bubble, with: .color(colors.bgPrimary))
        context.stroke(bubble, with: .color(colors.authOrbit), lineWidth: 1.5)
        var lines = Path()
        lines.move(to: CGPoint(x: 54, y: 50))
        lines.addLine(to: CGPoint(x: 166, y: 50))
        lines.move(to: CGPoint(x: 54, y: 73))
        lines.addLine(to: CGPoint(x: 126, y: 73))
        context.stroke(lines, with: .color(colors.primaryText.opacity(0.26)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
    }

    private func reply(_ canvas: GraphicsContext) {
        var context = canvas
        context.translateBy(x: 211, y: 132)
        context.rotate(by: .degrees(6))
        context.translateBy(x: -211, y: -132)
        var bubble = Path()
        bubble.move(to: CGPoint(x: 151, y: 75))
        bubble.addLine(to: CGPoint(x: 260, y: 75))
        bubble.addQuadCurve(to: CGPoint(x: 291, y: 106), control: CGPoint(x: 291, y: 75))
        bubble.addLine(to: CGPoint(x: 291, y: 139))
        bubble.addQuadCurve(to: CGPoint(x: 264, y: 170), control: CGPoint(x: 291, y: 170))
        bubble.addLine(to: CGPoint(x: 264, y: 188))
        bubble.addQuadCurve(to: CGPoint(x: 257, y: 191), control: CGPoint(x: 264, y: 195))
        bubble.addLine(to: CGPoint(x: 224, y: 170))
        bubble.addLine(to: CGPoint(x: 151, y: 170))
        bubble.addQuadCurve(to: CGPoint(x: 120, y: 139), control: CGPoint(x: 120, y: 170))
        bubble.addLine(to: CGPoint(x: 120, y: 106))
        bubble.addQuadCurve(to: CGPoint(x: 151, y: 75), control: CGPoint(x: 120, y: 75))
        bubble.closeSubpath()
        context.fill(bubble, with: .color(colors.primary))
        for x in [CGFloat(174), 205, 236] {
            context.fill(Path(ellipseIn: CGRect(x: x - 7, y: 115, width: 14, height: 14)), with: .color(.white))
        }
    }

    private func sparkle(_ canvas: GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        var context = canvas
        context.translateBy(x: center.x, y: center.y)
        let offset = radius / 10
        var star = Path()
        star.move(to: CGPoint(x: 0, y: -radius - 1))
        star.addQuadCurve(to: CGPoint(x: radius, y: 0), control: CGPoint(x: offset, y: -offset))
        star.addQuadCurve(to: CGPoint(x: 0, y: radius + 1), control: CGPoint(x: offset, y: offset))
        star.addQuadCurve(to: CGPoint(x: -radius, y: 0), control: CGPoint(x: -offset, y: offset))
        star.addQuadCurve(to: CGPoint(x: 0, y: -radius - 1), control: CGPoint(x: -offset, y: -offset))
        star.closeSubpath()
        context.fill(star, with: .color(color))
    }
}
