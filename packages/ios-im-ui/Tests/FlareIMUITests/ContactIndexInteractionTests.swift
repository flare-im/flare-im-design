import SwiftUI
import ViewInspector
import XCTest
#if os(macOS)
import AppKit
#endif
@testable import FlareIMUI

final class ContactIndexInteractionTests: XCTestCase {
    private let letters = ["A", "B", "C", "D", "E", "F", "#"]

    @MainActor
    func testEveryKeyHasItsOwnAccessibleTargetAndJump() throws {
        var selections: [String] = []
        let rail = ContactIndexView(letters: letters) { selections.append($0) }
        let view = try rail.inspect()
        for letter in letters {
            let button = try view.find(ViewType.Button.self, where: {
                try $0.accessibilityLabel().string() == "跳到 \(letter)"
            })
            let text = try button.labelView().find(ViewType.Text.self)
            let frame = try text.flexFrame()
            XCTAssertEqual(try text.attributes().foregroundColor(), FlareColors.of(.light).textSecondary)
            XCTAssertEqual(try text.fixedWidth(), 18)
            XCTAssertEqual(frame.alignment, .trailing)
            XCTAssertGreaterThanOrEqual(frame.minWidth, FlareSizes.touchTargetMin)
            XCTAssertGreaterThanOrEqual(frame.minHeight, FlareSizes.touchTargetMin)
            try button.tap()
        }
        XCTAssertEqual(selections, letters)
    }

    @MainActor
    func testIndexOverlaysTheFullWidthDirectoryWithoutMovingChevrons() throws {
        let contacts = [Contact(id: "a", name: "Ada"), Contact(id: "b", name: "Bob")]
        for indexed in [false, true] {
            let view = ContactListView(items: contacts, indexed: indexed, onSelect: { _ in })
            let scroll = try view.inspect().find(ViewType.ScrollView.self)
            if indexed {
                let overlay = try scroll.overlay()
                XCTAssertEqual(try overlay.alignment(), .trailing)
                let index = try overlay.view(ContactIndexView.self)
                XCTAssertEqual(try index.actualView().letters, ["A", "B"])
                XCTAssertEqual(try index.find(ViewType.GeometryReader.self).fixedWidth(), 44)
            } else {
                XCTAssertThrowsError(try scroll.overlay())
            }
            let row = try scroll.find(ContactItemView.self)
            let chevron = try row.find(FlareIconImage.self, where: { try $0.actualView().name == "chevron-right" })
            // Both insets belong to the button label so the full-width row accepts taps.
            let label = try row.find(ViewType.Button.self).labelView().find(ViewType.HStack.self)
            XCTAssertEqual(try row.padding(.trailing), 0)
            XCTAssertEqual(try label.padding(.leading), FlareSizes.controlPadXMd)
            XCTAssertEqual(try 390 - label.padding(.trailing) - chevron.fixedWidth(), 356)
        }
    }

    func testShortRailUsesWholeKeysAndSlidingCanVisitEveryLetter() {
        let key = FlareSizes.touchTargetMin
        let short = ContactIndexLayout(letters: letters, height: key * 3, extent: key)
        XCTAssertEqual(short.visible, ["A", "D", "#"])
        let indices = letters.indices.map { index in
            short.letter(at: key / 2 + CGFloat(index) * key / 3)
        }
        XCTAssertEqual(indices.compactMap { $0 }, letters)
        XCTAssertEqual(short.letter(at: -key), "A")
        XCTAssertEqual(short.letter(at: key * 4), "#")
    }

    func testLargerTypeReducesDensityWithoutShrinkingTheLetterOrTarget() {
        let normal = ContactIndexLayout.extent(for: FlareSizes.fontSize2xs)
        let large = ContactIndexLayout.extent(for: FlareSizes.touchTarget)
        XCTAssertEqual(normal, FlareSizes.touchTargetMin)
        XCTAssertGreaterThan(large, FlareSizes.touchTarget)
        let height = CGFloat(letters.count) * normal
        XCTAssertEqual(ContactIndexLayout(letters: letters, height: height, extent: normal).visible, letters)
        let layout = ContactIndexLayout(letters: letters, height: height, extent: large)
        XCTAssertLessThan(layout.visible.count, letters.count)
        XCTAssertLessThanOrEqual(CGFloat(layout.visible.count) * layout.extent, height)
        let single = ContactIndexLayout(letters: letters, height: large, extent: large)
        XCTAssertEqual(single.visible, ["A"])
        XCTAssertEqual(single.letter(at: large), "#")
        XCTAssertNil(ContactIndexLayout(letters: [], height: height, extent: large).letter(at: 0))
    }

    #if os(macOS)
    @MainActor
    func testMouseCanOpenTheContactAndJumpAtTheSameHeight() throws {
        _ = NSApplication.shared
        var hits: [String] = []
        let size = CGSize(width: 390, height: 220)
        let row = ContactItemView(item: .init(id: "a", name: "Ada"), onSelect: { hits.append("Ada") })
            .frame(width: size.width, height: size.height)
            .overlay(alignment: .trailing) {
                ContactIndexView(letters: ["A", "B", "C"]) { hits.append($0) }
            }
        let host = NSHostingView(rootView: row)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        host.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        window.displayIfNeeded()
        defer { window.orderOut(nil) }
        for x: CGFloat in [364, 381] {
            let count = hits.count
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: size.height / 2), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
            }
            let deadline = Date().addingTimeInterval(2)
            while hits.count == count && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
        }
        XCTAssertEqual(hits, ["Ada", "B"])
    }
    #endif
}
