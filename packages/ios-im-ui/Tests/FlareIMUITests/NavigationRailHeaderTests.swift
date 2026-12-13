import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class NavigationRailHeaderTests: XCTestCase {
    private let actions: [FlareActionItem] = [
        .init(id: "a", label: "First"),
        .init(id: "b", label: "Hidden", visible: false),
        .init(id: "c", label: "Disabled", enabled: false),
        .init(id: "d", label: "Second"),
        .init(id: "e", label: "Last")
    ]

    @MainActor
    func testHeaderPresentsTheThreeControlsInOrderAndUsesTheHostBinding() throws {
        var shown = false
        var calls: [String] = []
        let header = NavigationRailHeaderView(
            userId: "u", displayName: "Ada", newLabel: "New", searchLabel: "Search ⌘K", items: actions,
            menuPresented: Binding(get: { shown }, set: { shown = $0 }),
            onProfile: { calls.append("profile") }, onSearch: { calls.append("search") },
            onSelect: { calls.append($0) })
        let buttons = try header.inspect().findAll(ViewType.Button.self)
        XCTAssertEqual(try buttons.map { try $0.accessibilityLabel().string() }, ["Ada", "New", "Search ⌘K"])
        for button in buttons { try button.tap() }
        XCTAssertTrue(shown)
        XCTAssertEqual(calls, ["profile", "search"])
    }

    func testKeyboardSelectionSkipsHiddenAndDisabledActionsInBothDirections() {
        typealias Key = NavigationRailMenuKey
        XCTAssertEqual(Key.home.resolve(items: actions, active: "d"), .focus("a"))
        XCTAssertEqual(Key.end.resolve(items: actions, active: "d"), .focus("e"))
        XCTAssertEqual(Key.down.resolve(items: actions, active: "a"), .focus("d"))
        XCTAssertEqual(Key.up.resolve(items: actions, active: "d"), .focus("a"))
        XCTAssertEqual(Key.down.resolve(items: actions, active: "e"), .focus("a"))
        XCTAssertEqual(Key.up.resolve(items: actions, active: "a"), .focus("e"))
        XCTAssertEqual(Key.enter.resolve(items: actions, active: "d"), .select("d"))
        XCTAssertEqual(Key.enter.resolve(items: actions, active: nil), .select("a"))
        XCTAssertEqual(Key.escape.resolve(items: actions, active: "d"), .dismiss)
    }

    func testUnavailableActionsCannotBeInvokedAndEscapeAlwaysWorks() {
        let unavailable = actions.filter { !$0.visible || !$0.enabled }
        XCTAssertNil(NavigationRailMenuKey.enter.resolve(items: unavailable, active: "c"))
        XCTAssertNil(NavigationRailMenuKey.home.resolve(items: unavailable, active: "b"))
        XCTAssertEqual(NavigationRailMenuKey.escape.resolve(items: [], active: nil), .dismiss)
    }
}
