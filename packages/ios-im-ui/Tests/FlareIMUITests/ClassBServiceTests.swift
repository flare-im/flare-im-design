import XCTest
@testable import FlareIMUI

final class ClassBServiceTests: XCTestCase {
    func testX100PageCrossesCategoryAndSearchReachesFinalRow() throws {
        let rows = (1...42).map { FlareMeMenuItem(kind: .plugin, id: "\($0)", title: "Service \($0)") }
        let groups = Dictionary(uniqueKeysWithValues: rows.enumerated().map { index, item in
            (item.id, index < 15 ? FlareServiceGroup.assets : .other)
        })
        let layout = FlareServiceLayout(pinnedIds: [], visibleIds: rows.map(\.id), groups: groups, hiddenIds: [])
        let services = try XCTUnwrap(flareMePage(.init(items: rows, complete: true), layout: layout).services)
        let all = FlareServiceDirectory(services: services, query: "", category: "", strings: .zhCN)
        XCTAssertEqual(all.page(limit: 20).groups.map { $0.items.count }, [15, 5])
        XCTAssertTrue(all.page(limit: 40).more)
        XCTAssertFalse(all.page(limit: 60).more)
        XCTAssertEqual(all.page(limit: 60).groups.flatMap(\.items).map(\.key), rows.map(\.id))
        let result = FlareServiceDirectory(services: services, query: "42", category: "assets", strings: .zhCN)
        XCTAssertEqual(result.page(limit: 20).groups.flatMap(\.items).map(\.key), ["42"])
    }
}
