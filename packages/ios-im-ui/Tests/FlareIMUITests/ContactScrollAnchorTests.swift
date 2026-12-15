import XCTest
@testable import FlareIMUI

final class ContactScrollAnchorTests: XCTestCase {
    func testP003FirstVisibleIDRetainsMeasuredOffsetAfterRegrouping() {
        let anchor = ContactScrollAnchor()
        anchor.height = 450
        anchor.frames = ["a": CGRect(x: 0, y: -10, width: 300, height: 50),
                         "b": CGRect(x: 0, y: 40, width: 300, height: 50),
                         "c": CGRect(x: 0, y: 90, width: 300, height: 80)]
        let target = anchor.target(in: ["new", "a", "b", "c"])
        XCTAssertEqual(target?.row.id, "b")
        XCTAssertEqual(target?.y, 0.1)
        XCTAssertNil(anchor.target(in: ["x"]))
    }
}
