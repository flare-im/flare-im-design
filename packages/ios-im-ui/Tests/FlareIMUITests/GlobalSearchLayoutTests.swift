import XCTest
@testable import FlareIMUI

final class GlobalSearchLayoutTests: XCTestCase {
    private struct Fixture: Decodable {
        let sectionOrder: [String]
        let cases: [Vector]
    }

    private struct Vector: Decodable {
        let id: String
        let query: String
        let results: [String: [String]]
        let recentConversations: [String]
        let expected: Expected
    }

    private struct Expected: Decodable {
        struct Section: Decodable {
            let kind: String
            let ids: [String]
        }
        let sections: [Section]
        let quickAccess: Bool
        let lookup: Bool
        let localEmpty: Bool
    }

    func testEverySharedLayout() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/global-search-layout-vectors.json")
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        XCTAssertFalse(fixture.cases.isEmpty)
        XCTAssertEqual(FlareSearchSectionKind.resultOrder.map(\.rawValue), fixture.sectionOrder)
        for vector in fixture.cases {
            let results = try Dictionary(uniqueKeysWithValues: vector.results.map { name, ids in
                (try XCTUnwrap(FlareSearchSectionKind(rawValue: name), vector.id), ids)
            })
            let actual = flareLayoutGlobalSearch(vector.query, results: results, recentConversations: vector.recentConversations)
            XCTAssertEqual(actual.sections.map(\.kind.rawValue), vector.expected.sections.map(\.kind), vector.id)
            XCTAssertEqual(actual.sections.map(\.ids), vector.expected.sections.map(\.ids), vector.id)
            XCTAssertEqual(actual.quickAccess, vector.expected.quickAccess, vector.id)
            XCTAssertEqual(actual.lookup, vector.expected.lookup, vector.id)
            XCTAssertEqual(actual.localEmpty, vector.expected.localEmpty, vector.id)
        }
    }
}
