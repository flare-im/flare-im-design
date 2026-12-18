import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class StrokeGlyphTests: XCTestCase {
    private let names = [
        "back", "search", "more", "phone", "video", "expand", "collapse", "emoji",
        "mention", "mic", "image", "rich-text", "add", "send", "close",
        "layers", "list-tree", "calendar-check", "circle", "sun", "receipt", "waveform",
    ]

    @MainActor
    func testHandDrawnPathScalesWithoutFillingAndInheritsTint() throws {
        func sample(_ unit: CGFloat) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 4 * unit, y: 4 * unit))
            path.addLine(to: CGPoint(x: 20 * unit, y: 4 * unit))
            path.addCurve(
                to: CGPoint(x: 12 * unit, y: 20 * unit),
                control1: CGPoint(x: 20 * unit, y: 12 * unit),
                control2: CGPoint(x: 16 * unit, y: 20 * unit)
            )
            path.closeSubpath()
            return path
        }
        func pixels(_ view: some View) throws -> Data {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            return try XCTUnwrap(renderer.cgImage?.dataProvider?.data) as Data
        }
        let glyph = StrokeGlyphView(path: sample(1), size: 12)
        let style = try glyph.inspect().shape().strokeStyle()
        XCTAssertEqual(style.lineWidth, 0.875)
        let expected = sample(0.5)
            .stroke(.orange, style: StrokeStyle(lineWidth: 0.875, lineCap: .round, lineJoin: .round))
            .frame(width: 12, height: 12)
        XCTAssertEqual(try pixels(glyph.foregroundColor(.orange)), try pixels(expected))
        XCTAssertNotEqual(try pixels(glyph.foregroundColor(.blue)), try pixels(expected))
    }

    @MainActor
    func testPrimaryHeaderKeysUseTheirOwnPaths() throws {
        let header = ConversationHeaderView(
            identity: .init(id: "c", title: "Chat"),
            configuration: .init(compactMaxPrimaryActions: 3),
            onAction: { _ in }
        )
        let view = try header.inspect()
        let strings = FlareStrings()
        for (label, name) in [
            (strings.conversationHeaderSearch, "search"),
            (strings.conversationHeaderAudioCall, "phone"),
            (strings.conversationHeaderVideoCall, "video"),
        ] {
            let key = try view.find(ViewType.Button.self) { try $0.accessibilityLabel().string() == label }
            let glyph = try key.labelView().find(StrokeGlyphView.self)
            XCTAssertEqual(try glyph.actualView().path, StrokeGlyphs.paths[name], name)
        }
    }

    @MainActor
    func testChatIconsStrokeAtPhoneAndDesktopSizes() throws {
        XCTAssertEqual(Set(StrokeGlyphs.paths.keys), Set(names))
        for name in names {
            let path = try XCTUnwrap(StrokeGlyphs.paths[name])
            XCTAssertFalse(path.isEmpty, name)
            for size: CGFloat in [24, 20] {
                let icon = try IconView(name, size: size).inspect()
                XCTAssertTrue(icon.findAll(ViewType.Image.self).isEmpty, name)
                let glyph = try icon.find(StrokeGlyphView.self)
                XCTAssertEqual(try glyph.actualView().path, path, name)
                XCTAssertEqual(try glyph.actualView().size, size, name)
                let style = try glyph.shape().strokeStyle()
                XCTAssertEqual(style.lineWidth, 1.75 * size / 24, accuracy: 0.0001, name)
                XCTAssertEqual(style.lineCap, .round, name)
                XCTAssertEqual(style.lineJoin, .round, name)
            }
        }
    }
}
