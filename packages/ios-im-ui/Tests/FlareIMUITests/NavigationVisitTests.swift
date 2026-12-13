import XCTest
@testable import FlareIMUI

final class NavigationVisitTests: XCTestCase {
    func testSharedNavigationVisits() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/navigation-visit-vectors.json")
        struct Expected: Decodable { let active: String; let visited: [String] }
        struct Case: Decodable {
            let id: String
            let items: [String]
            let active: String
            let visited: [String]
            let expected: Expected
        }
        struct Fixture: Decodable { let cases: [Case] }
        let cases = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).cases
        XCTAssertFalse(cases.isEmpty)
        for vector in cases {
            let result = resolveNavigationVisit(items: vector.items, active: vector.active, visited: vector.visited)
            XCTAssertEqual(result.active, vector.expected.active, vector.id)
            XCTAssertEqual(result.visited, vector.expected.visited, vector.id)
        }
    }
}
