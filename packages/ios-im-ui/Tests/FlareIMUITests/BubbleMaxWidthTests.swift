import XCTest
@testable import FlareIMUI

final class BubbleMaxWidthTests: XCTestCase {
    func testPhoneBubblesTakeEightyPercentInsideTheThreadGutters() {
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: 390), 294.4, accuracy: 0.01)
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: 320), 238.4, accuracy: 0.01)
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: 0), 0)
    }

    func testWidePanesGetTheNarrowerRatio() {
        // 窗格够宽时比例收窄：一行字太长就不好读了。
        let pane: CGFloat = 700
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: pane),
                       pane * FlareSizes.componentBubbleMaxWidthRatioRegular, accuracy: 0.01)
    }

    func testTheAbsoluteCeilingBinds() {
        // 再宽也不超过 layout.bubbleMaxWidth —— 这是改前这一端缺的那一半。
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: 4000), FlareSizes.bubbleMaxWidth, accuracy: 0.01)
    }

    func testTheRatioSwitchesAtTheKitBreakpoint() {
        let bp = FlareSizes.navigationRailMinWidth
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: bp - 1),
                       (bp - 1 - 22) * 0.8, accuracy: 0.01)
        XCTAssertEqual(flareBubbleMaxWidth(paneWidth: bp),
                       bp * FlareSizes.componentBubbleMaxWidthRatioRegular, accuracy: 0.01)
    }
}
