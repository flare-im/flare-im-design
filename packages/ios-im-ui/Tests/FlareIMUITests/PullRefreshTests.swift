import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class PullRefreshTests: XCTestCase {
    func testScrollHeaderAndHorizontalBackGestureCannotRefresh() {
        var pull = FlarePullState()
        let inset = FlareSizes.screenHeaderHeight
        let height = FlareSizes.touchTarget
        let vertical = CGSize(width: 0, height: height)
        for top in [-height, 0, inset, inset + height - 1] {
            pull.measure(top, inset: inset)
            pull.release(vertical)
            XCTAssertEqual(pull, FlarePullState())
        }
        for direction in [CGSize(width: height, height: height), CGSize(width: 0, height: -height)] {
            pull.measure(inset + height, inset: inset)
            pull.release(direction)
            XCTAssertEqual(pull, FlarePullState())
        }
        pull.measure(inset + height, inset: inset)
        pull.measure(inset, inset: inset)
        pull.release(vertical)
        XCTAssertFalse(pull.refreshing)
    }

    func testReleaseStartsOneRefreshAndCompletionOrLeavingClearsTheIndicator() {
        var pull = FlarePullState()
        let height = FlareSizes.touchTarget
        let vertical = CGSize(width: 0, height: height)
        pull.measure(height * 2, inset: .zero)
        XCTAssertEqual(pull.distance, height)
        XCTAssertFalse(pull.refreshing)
        pull.release(vertical)
        XCTAssertTrue(pull.refreshing)
        let pending = pull
        pull.measure(height, inset: .zero)
        pull.release(vertical)
        pull.start()
        XCTAssertEqual(pull, pending, "a repeated pull or accessibility action cannot restart the running task")
        pull.reset()
        XCTAssertEqual(pull, FlarePullState())
        pull.start()
        XCTAssertTrue(pull.refreshing)
        pull.reset()
        XCTAssertEqual(pull, FlarePullState())
    }

    @MainActor
    func testRefreshIndicatorUsesKitGlyphAndScrollBodyKeepsItsContent() throws {
        for refreshing in [false, true] {
            let indicator = FlareRefreshIndicator(refreshing: refreshing)
            let icon = try indicator.inspect().find(FlareIconImage.self).actualView()
            XCTAssertEqual(icon.name, "refresh")
            XCTAssertEqual(icon.size, FlareSizes.iconSizeMd)
        }
        let scroll = FlareRefreshScrollView(onRefresh: {}) { Text("feed") }
        XCTAssertNoThrow(try scroll.inspect().find(ViewType.ScrollView.self))
    }
}
