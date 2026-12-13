import XCTest
@testable import FlareIMUI

final class MessageMenuLayoutVectorsTests: XCTestCase {
    private struct Expected: Decodable {
        let quick: [String]
        let list: [String]
        let danger: [String]
    }

    private struct Vector: Decodable {
        let id: String
        let actions: [String]
        let expected: Expected
    }

    private struct Fixture: Decodable {
        let cases: [Vector]
    }

    func testSharedMessageMenuLayoutVectors() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/message-menu-layout-vectors.json")
        let vectors = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).cases
        XCTAssertGreaterThanOrEqual(vectors.count, 11)
        for vector in vectors {
            let layout = flareLayoutMessageMenu(vector.actions)
            XCTAssertEqual(layout.quick, vector.expected.quick, vector.id)
            XCTAssertEqual(layout.list, vector.expected.list, vector.id)
            XCTAssertEqual(layout.danger, vector.expected.danger, vector.id)
            let sections = MessageMenuSections(vector.actions.map {
                FlareMessageMenuEntry(id: $0, label: $0, icon: "plugin")
            })
            XCTAssertEqual(sections.quick.map(\.id), vector.expected.quick, vector.id)
            XCTAssertEqual(sections.list.map(\.id), vector.expected.list, vector.id)
            XCTAssertEqual(sections.danger.map(\.id), vector.expected.danger, vector.id)
        }
    }

    func testDuplicateIdsKeepTheFirstEntryOnceAcrossSections() {
        let ids = ["pin", "pin", "plugin.first", "report", "plugin.second", "plugin.first", "recall", "recall"]
        let layout = flareLayoutMessageMenu(ids)
        XCTAssertEqual(layout.quick, ["pin"])
        XCTAssertEqual(layout.list, ["report", "plugin.first", "plugin.second"])
        XCTAssertEqual(layout.danger, ["recall"])
        let original = FlareMessageMenuEntry(id: "plugin.first", label: "A", icon: "plugin", enabled: false)
        let duplicate = FlareMessageMenuEntry(id: "plugin.first", label: "B", icon: "plugin")
        XCTAssertEqual(MessageMenuSections([original, duplicate]).list, [original])
    }
}
