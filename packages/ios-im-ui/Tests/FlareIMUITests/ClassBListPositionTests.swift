import XCTest
@testable import FlareIMUI

final class ClassBListPositionTests: XCTestCase {
    func testRestoredOffsetsStayWithinTheCurrentList() {
        XCTAssertEqual(FlareListPosition.clamped(57, content: 500, viewport: 120), 57)
        XCTAssertEqual(FlareListPosition.clamped(500, content: 500, viewport: 120), 380)
        XCTAssertEqual(FlareListPosition.clamped(10, content: 20, viewport: 120), 0)
        XCTAssertEqual(FlareListPosition.clamped(.nan, content: 500, viewport: 120), 0)
    }
}
