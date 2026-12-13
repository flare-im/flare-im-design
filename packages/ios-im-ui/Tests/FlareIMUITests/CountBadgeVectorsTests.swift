import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// `spec/count-badge-vectors.json`, the table the four kits run: what a navigation item's count badge and a filter tab's
/// badge read (``flareCountBadgeText(count:more:)``), and when a filter tab draws one
/// (``flareCountBadgeDrawn(count:more:)``).
final class CountBadgeVectorsTests: XCTestCase {
    private struct Vectors: Decodable {
        struct Case: Decodable { let id: String; let count: Int?; let more: Bool?; let text: String; let drawn: Bool }
        let cap: Int
        let overflow: String
        let cases: [Case]
    }

    private func vectors() throws -> Vectors {
        var root = URL(fileURLWithPath: #filePath).resolvingSymlinksInPath()
        for _ in 0..<5 { root.deleteLastPathComponent() }
        return try JSONDecoder().decode(
            Vectors.self, from: Data(contentsOf: root.appendingPathComponent("spec/count-badge-vectors.json")))
    }

    func testBadgesReadAsTheSharedTableSays() throws {
        let table = try vectors()
        XCTAssertGreaterThanOrEqual(table.cases.count, 14, "the shared table lost cases")
        XCTAssertEqual(table.cap, 99)
        XCTAssertEqual(table.overflow, "99+")
        for row in table.cases {
            XCTAssertEqual(flareCountBadgeText(count: row.count, more: row.more ?? false), row.text, "\(row.id) text")
            XCTAssertEqual(flareCountBadgeDrawn(count: row.count, more: row.more ?? false), row.drawn, "\(row.id) drawn")
            if row.more == nil {
                // A host that passes no `more` gets the default.
                XCTAssertEqual(flareCountBadgeText(count: row.count), row.text, "\(row.id) text by default")
                XCTAssertEqual(flareCountBadgeDrawn(count: row.count), row.drawn, "\(row.id) drawn by default")
            }
        }
    }

    func testAFilterTabDrawsTheSharedBadge() throws {
        for row in try vectors().cases {
            let option = FlareFilterTabOption(value: "requests", label: "申请", badge: row.count, badgeMore: row.more ?? false)
            let tabs = FilterTabsView(options: [option], selection: .constant("requests"))
            if row.drawn {
                XCTAssertNoThrow(try tabs.inspect().find(text: row.text), "\(row.id) draws \(row.text)")
            } else {
                XCTAssertThrowsError(try tabs.inspect().find(text: row.text), "\(row.id) draws no badge")
            }
        }
    }

    @MainActor
    func testSettingsOnlyShowDrawnCountsWhileNavigationDisplaysTheSuppliedBadge() throws {
        for row in try vectors().cases {
            let more = row.more ?? false
            let navigation = NavigationBadgeView(badge: .init(count: row.count ?? 0, more: more))
            XCTAssertNoThrow(try navigation.inspect().find(text: row.text), row.id)
            let item = FlareSettingsItem(key: "requests", label: "Requests", badgeCount: row.count, badgeMore: more)
            XCTAssertEqual(FlareSettingsRow.drawsCountBadge(item), row.drawn, row.id)
            let settings = SettingsListView(sections: [.init(items: [item])], scrollable: false, flush: true)
            if row.drawn {
                let badge = try settings.inspect().find(NavigationBadgeView.self)
                XCTAssertNoThrow(try badge.find(text: row.text), row.id)
            } else {
                XCTAssertThrowsError(try settings.inspect().find(NavigationBadgeView.self), row.id)
            }
        }
    }

    @MainActor
    func testSettingsCountReplacesTheDotAndNeverReplacesASwitch() throws {
        for kind in [FlareSettingKind.navigation, .action, .value, .toggle] {
            let item = FlareSettingsItem(key: "requests", label: "Requests", kind: kind,
                                         detail: "A long description under the row", badge: true, badgeCount: 5)
            XCTAssertFalse(FlareSettingsRow.drawsBadge(item))
            XCTAssertEqual(FlareSettingsRow.drawsCountBadge(item), kind != .toggle)
            let row = try FlareSettingsRow(item: item).inspect()
            if kind == .toggle {
                XCTAssertThrowsError(try row.find(NavigationBadgeView.self))
            } else {
                XCTAssertNoThrow(try row.find(text: "5"))
            }
        }
        let dot = FlareSettingsItem(key: "about", label: "About", badge: true, badgeCount: 0)
        XCTAssertTrue(FlareSettingsRow.drawsBadge(dot))
        XCTAssertNoThrow(try FlareSettingsRow(item: dot).inspect().find(NavigationBadgeView.self))
        let mention = NavigationBadgeView(badge: .init(kind: .mention, label: "@Ada"))
        XCTAssertNoThrow(try mention.inspect().find(text: "@Ada"))
    }

    func testANavigationBadgeAndAFilterTabTakeMoreWithoutAnyHostChange() {
        // The new fields have defaults: a host that writes neither still builds and reads the same.
        XCTAssertFalse(FlareApplicationNavigationBadge(count: 3).more)
        XCTAssertFalse(FlareFilterTabOption(value: "requests", label: "申请", badge: 3, icon: "people").badgeMore)
        let more = FlareApplicationNavigationBadge(kind: .count, count: 5, more: true)
        XCTAssertEqual(flareCountBadgeText(count: more.count, more: more.more), "99+")
    }
}
