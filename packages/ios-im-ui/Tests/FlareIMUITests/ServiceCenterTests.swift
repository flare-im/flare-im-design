import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

@MainActor
final class ServiceCenterTests: XCTestCase {
    private let strings = FlareAppStrings.zhCN

    private func services(pins: [String], visible: [String] = ["a", "b", "c", "d", "e", "f"],
                          hidden: [String] = ["h"]) throws -> FlareMeServices {
        let menu = FlareMeMenu(items: [
            .init(kind: .plugin, id: "a", title: "Daily notes"),
            .init(kind: .plugin, id: "b", title: "Daily pay", upgrade: .init()),
            .init(kind: .plugin, id: "c", title: "Vote"),
            .init(kind: .plugin, id: "d", title: "Profile"),
            .init(kind: .plugin, id: "e", title: "Music"),
            .init(kind: .plugin, id: "f", title: "Calendar"),
            .init(kind: .plugin, id: "h", title: "Daily hidden")
        ])
        let layout = FlareServiceLayout(pinnedIds: pins, visibleIds: visible,
                                        groups: ["a": .collaboration, "b": .assets, "c": .activity,
                                                 "d": .identity, "f": .collaboration], hiddenIds: hidden)
        return try XCTUnwrap(flareMePage(menu, layout: layout).services)
    }

    func testRecentUsesVisibleRowsInOrderWithIndependentClearAndReadRetry() throws {
        var actions: [String] = []
        let center = ServiceCenterView(services: try services(pins: []), onOpen: { actions.append($0.key) },
                                       recentIDs: ["c", "a", "h", "c", "gone"], recentFailed: true,
                                       onClearRecent: { actions.append("clear") },
                                       onRetryRecent: { actions.append("read") })
        let view = try center.inspect()
        _ = try view.find(text: strings.meRecentServices)
        _ = try view.find(text: strings.meRecentFailed)
        let lists = view.findAll(SettingsListView.self)
        XCTAssertEqual(lists.count, 2)
        let list = try XCTUnwrap(lists.first { $0.findAll(ViewType.Button.self).count == 2 })
        for button in list.findAll(ViewType.Button.self) { try button.tap() }
        try view.find(button: FlareStrings().clear).tap()
        try view.find(button: FlareStrings().retry).tap()
        XCTAssertEqual(actions, ["c", "a", "clear", "read"])
    }

    func testCategoryOrderMatchesFirstOccurrenceAndSearchIgnoresCategory() throws {
        let services = try services(pins: ["b"])
        func directory(_ category: String, _ query: String) -> FlareServiceDirectory {
            FlareServiceDirectory(services: services, query: query, category: category, strings: strings)
        }
        let all = directory("", " \n ")
        XCTAssertFalse(all.searching)
        XCTAssertEqual(all.options.map(\.value), ["", "collaboration", "assets", "activity", "identity", "other"])
        XCTAssertEqual(all.sections.map { $0.items.map(\.key) }, [["a", "f"], ["b"], ["c"], ["d"], ["e"]])
        XCTAssertEqual(directory("collaboration", "").sections.flatMap(\.items).map(\.key), ["a", "f"])
        XCTAssertEqual(directory("revoked", "").selected, "")
        let matches = directory("identity", " DaIlY\n")
        XCTAssertTrue(matches.searching)
        XCTAssertTrue(matches.options.isEmpty)
        XCTAssertEqual(matches.sections.flatMap(\.items).map(\.key), ["a", "b"])
        XCTAssertTrue(directory("identity", "hidden").sections.isEmpty)
    }

    func testPartialGridUsesFourEqualColumnsCappedAtTheReadableWidth() throws {
        let entries = try services(pins: ["b", "a"])
        let view = try QuickTilesView(items: entries.items, onSelect: { _ in }).inspect()
        let grid = try view.find(ViewType.LazyVGrid.self)
        let columns = try grid.columns()
        XCTAssertEqual(columns.count, 4)
        for column in columns {
            guard case let .flexible(minimum, maximum) = column.size else {
                return XCTFail("A short row must keep four equal flexible columns")
            }
            XCTAssertGreaterThanOrEqual(minimum, FlareSizes.touchTargetMin)
            XCTAssertEqual(maximum, .infinity)
            XCTAssertEqual(column.spacing, 0)
        }
        XCTAssertEqual(try grid.flexFrame().maxWidth, FlareSizes.componentFormColumnWidth)
        let buttons = view.findAll(ViewType.Button.self)
        XCTAssertEqual(buttons.count, 2)
        for button in buttons {
            XCTAssertGreaterThanOrEqual(try button.labelView().flexFrame().minHeight, FlareSizes.touchTargetMin)
        }
    }

    func testServiceCenterShowsFourPinsAndAnIndependentPermissionsLink() throws {
        let services = try services(pins: ["d", "f", "b", "c"])
        var actions: [String] = []
        let center = ServiceCenterView(services: services, onOpen: { actions.append($0.key) },
                                      onPermissions: { actions.append("permissions") })
        let view = try center.inspect()
        XCTAssertNoThrow(try view.find(SearchBarView.self))
        XCTAssertNoThrow(try view.find(FilterTabsView.self))
        XCTAssertNoThrow(try view.find(text: strings.meFrequentServices))
        XCTAssertThrowsError(try view.find(text: "Daily hidden"))
        let grid = try view.find(QuickTilesView.self)
        let buttons = grid.findAll(ViewType.Button.self)
        XCTAssertEqual(buttons.count, 4)
        XCTAssertEqual(try buttons.map { try $0.accessibilityLabel().string() },
                       ["Profile", "Calendar", "Daily pay, " + FlareStrings().pluginUpgradeBadge, "Vote"])
        XCTAssertEqual(try grid.find(text: "Daily pay").lineLimit(), 1)
        for button in buttons { try button.tap() }
        try view.find(button: strings.settingsServicePermissions).tap()
        XCTAssertEqual(actions, ["d", "f", "b", "c", "permissions"])
    }

    func testEmptyPinListOmitsGridAndAllHiddenStillHasRecovery() throws {
        for visible in [["a"], []] {
            let services = try services(pins: [], visible: visible)
            let center = try ServiceCenterView(services: services, onOpen: { _ in }).inspect()
            XCTAssertThrowsError(try center.find(QuickTilesView.self))
            XCTAssertThrowsError(try center.find(FilterTabsView.self))
            XCTAssertThrowsError(try center.find(text: strings.meFrequentServices))
            if visible.isEmpty {
                XCTAssertNoThrow(try center.find(text: strings.meServicesEmpty))
                XCTAssertNoThrow(try center.find(text: strings.meServicesNoMatchHint))
            }
            var opened = ""
            let profile = MeServicesView(services: services, onSelect: { _ in XCTFail() },
                                         onAll: { opened = "all" }, onManage: { opened = "manage" })
            try profile.inspect().find(ViewType.Button.self).tap()
            XCTAssertEqual(opened, visible.isEmpty ? "manage" : "all")
        }
    }

    func testManagementKeepsEveryServiceAndOnlyValidControlsInOrder() throws {
        let services = try services(pins: ["d", "b", "c"])
        var actions: [FlareServiceAction] = []
        var keys: [String] = []
        let management = ServiceManagementView(services: services) { action, key in
            actions.append(action)
            keys.append(key)
        }
        let content = try management.inspect()
        XCTAssertNoThrow(try content.find(text: strings.meServiceManageHint))
        XCTAssertNoThrow(try content.find(text: strings.meServicePinnedCount(count: 3)))
        XCTAssertNoThrow(try content.find(text: strings.meServiceOthers))
        XCTAssertNoThrow(try content.find(text: strings.meServiceHidden))
        let rows = content.findAll(ServiceManagementRow.self)
        XCTAssertEqual(try rows.map { try $0.actualView().item.key }, ["d", "b", "c", "a", "e", "f", "h"])
        XCTAssertEqual(try rows.map { try $0.actualView().moves },
                       [[.moveDown], [.moveUp, .moveDown], [.moveUp], [], [], [], []])
        let middle = try XCTUnwrap(rows.dropFirst().first)
        XCTAssertEqual(try rows[0].actualView().focus(after: .moveUp), .moveDown)
        XCTAssertEqual(try middle.actualView().focus(after: .moveUp), .moveUp)
        XCTAssertEqual(try middle.actualView().focus(after: .moveDown), .moveDown)
        XCTAssertEqual(try rows[2].actualView().focus(after: .moveDown), .moveUp)
        XCTAssertNoThrow(try middle.find(text: strings.meServiceAssets))
        let buttons = middle.findAll(ViewType.Button.self)
        let icons = middle.findAll(IconButtonView.self)
        XCTAssertEqual(try icons.map { try $0.find(ViewType.Button.self).accessibilityLabel().string() }, [
            strings.meServiceUnpin(name: "Daily pay"), strings.meServiceMoveUpLabel(name: "Daily pay"),
            strings.meServiceMoveDownLabel(name: "Daily pay")
        ])
        // ViewInspector also visits the two named VoiceOver actions attached to the service name.
        XCTAssertNoThrow(try middle.find(button: strings.meServiceMoveUp))
        XCTAssertNoThrow(try middle.find(button: strings.meServiceMoveDown))
        for button in buttons { try button.tap() }
        for button in try XCTUnwrap(rows.dropFirst(3).first).findAll(ViewType.Button.self) { try button.tap() }
        for button in try XCTUnwrap(rows.last).findAll(ViewType.Button.self) { try button.tap() }
        XCTAssertEqual(actions, [.unpin, .moveUp, .moveDown, .moveUp, .moveDown, .hide, .pin, .hide, .restore])
        XCTAssertEqual(keys, ["b", "b", "b", "b", "b", "b", "a", "a", "h"])
    }

    func testFullPinButtonStaysEnabledAndBusyRejectsEdits() throws {
        let services = try services(pins: ["a", "b", "c", "d"], hidden: [])
        for busy in [false, true] {
            let screen = ServiceManagementView(services: services, busy: busy, error: "Try again") { _, _ in
                XCTFail("A full pin attempt or busy action must not dispatch an edit")
            }
            let content = try screen.inspect()
            XCTAssertNoThrow(try content.find(text: "Try again"))
            XCTAssertThrowsError(try content.find(text: strings.meServiceHidden))
            let pin = try content.find(ViewType.Button.self, where: {
                try $0.accessibilityLabel().string() == self.strings.meServicePin(name: "Music")
            })
            XCTAssertEqual(pin.isDisabled(), busy)
            if !busy { try pin.tap() }
        }
    }
}
