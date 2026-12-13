import SwiftUI
import ViewInspector
import XCTest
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
            let frame = try button.labelView().find(ViewType.Text.self).flexFrame()
            XCTAssertGreaterThanOrEqual(frame.minWidth, FlareSizes.touchTargetMin)
            XCTAssertGreaterThanOrEqual(frame.minHeight, FlareSizes.touchTargetMin)
            try button.tap()
        }
        XCTAssertEqual(selections, letters)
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
}
