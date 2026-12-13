import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class GlobalSearchPanelTests: XCTestCase {
    func testMovementSpansSectionsWithoutConfusingEqualIDs() {
        let kinds: [SearchResultKind] = [.contact, .group, .message, .service]
        let groups = kinds.map { kind in
            SearchResultGroup(kind: kind, label: kind.rawValue,
                              items: [SearchResultItem(id: "42", kind: kind, title: "hit")])
        }
        let rows = SearchRow.rows(recent: [], groups: groups, lookup: true)
        XCTAssertEqual(rows, kinds.map { .hit($0, "42") } + [.lookup])
        var current: SearchRow?
        for row in rows {
            current = SearchRow.move(1, from: current, in: rows)
            XCTAssertEqual(current, row)
            XCTAssertEqual(SearchRow.target(current, in: rows), row)
        }
        XCTAssertEqual(SearchRow.move(1, from: current, in: rows), rows.first)
        XCTAssertEqual(SearchRow.move(-1, from: nil, in: rows), .lookup)
        for row in rows.dropLast().reversed() {
            current = SearchRow.move(-1, from: current, in: rows)
            XCTAssertEqual(current, row)
        }
        XCTAssertNil(SearchRow.target(.hit(.contact, "missing"), in: rows))
        XCTAssertEqual(SearchRow.target(nil, in: rows), .hit(.contact, "42"))
    }

    func testAnUnselectedReturnNeverLooksUpOrReplaysAQuery() {
        XCTAssertNil(SearchRow.move(-1, from: nil, in: []))
        XCTAssertNil(SearchRow.target(nil, in: [.lookup]))
        XCTAssertNil(SearchRow.target(.lookup, in: []))
        let rows = SearchRow.rows(recent: ["blue", "red"], groups: [], lookup: false)
        XCTAssertNil(SearchRow.target(nil, in: rows))
        XCTAssertEqual(SearchRow.move(1, from: nil, in: rows), .recent("blue"))
        XCTAssertEqual(SearchRow.target(.recent("red"), in: rows), .recent("red"))
    }

    @MainActor
    func testLocalMissExplainsScopeAndOnlyTheButtonStartsALookup() throws {
        var lookedUp: [String] = []
        let criteria = FlareSearchCriteria(query: "apple", filterId: "all")
        let global = FlareGlobalSearchPage(layout: flareLayoutGlobalSearch(criteria.query, results: [:], recent: []),
                                           onLookup: { lookedUp.append($0) }, onClearRecent: {}, onEdit: {})
        let panel = SearchPanelView(snapshot: .init(criteria: criteria, state: .success),
                                    filters: [:], onSearch: { _ in XCTFail() }, global: global)
        let view = try panel.inspect()
        let strings = FlareAppStrings.zhCN
        XCTAssertNoThrow(try view.find(text: strings.searchLocalOnly))
        XCTAssertTrue(lookedUp.isEmpty)
        try view.find(button: strings.searchLookupRemote).tap()
        XCTAssertEqual(lookedUp, [criteria.query])
    }

    @MainActor
    func testEmptyPageOffersRecentTermsAndOnlyClearsOnRequest() throws {
        var cleared = false
        let criteria = FlareSearchCriteria(query: "", filterId: "all")
        let global = FlareGlobalSearchPage(layout: flareLayoutGlobalSearch("", results: [:], recent: ["blue"]),
                                           onLookup: { _ in XCTFail() }, onClearRecent: { cleared = true }, onEdit: {})
        let view = try SearchPanelView(snapshot: .init(criteria: criteria, state: .idle), filters: [:],
                                       onSearch: { _ in XCTFail() }, requireQuery: true, global: global).inspect()
        XCTAssertNoThrow(try view.find(text: "blue"))
        XCTAssertThrowsError(try view.find(text: FlareAppStrings.zhCN.searchLookupRemote))
        XCTAssertFalse(cleared)
        try view.find(button: FlareStrings().recentSearchesClear).tap()
        XCTAssertTrue(cleared)
    }

    func testScrollAnchorRestoresTheSameOffsetWhenTheViewportChanges() {
        let position = FlareSearchPosition()
        position.offset = 150
        let height: CGFloat = 1200
        for viewport: CGFloat in [400, 600, 800] {
            let anchor = position.anchor(content: height, viewport: viewport)
            XCTAssertEqual(anchor.y * (height - viewport), position.offset, accuracy: 0.001)
        }
        XCTAssertEqual(position.anchor(content: height, viewport: 1100).y, 1)
        XCTAssertEqual(position.anchor(content: height, viewport: height).y, 0)
        position.selection = .hit(.contact, "person")
        position.reset()
        XCTAssertEqual(position.offset, .zero)
        XCTAssertNil(position.selection)
    }

    func testModalRespectsTheRequestedWidthAndNarrowWindows() {
        let width = FlareSizes.componentGlobalSearchModalWidth
        XCTAssertEqual(width, 720)
        XCTAssertEqual(FlareOverlayRules.modalWidth(requested: width, window: 1024), width)
        XCTAssertEqual(FlareOverlayRules.modalWidth(requested: width, window: 600), 600 - 2 * FlareSizes.spacingXl)
    }
}
