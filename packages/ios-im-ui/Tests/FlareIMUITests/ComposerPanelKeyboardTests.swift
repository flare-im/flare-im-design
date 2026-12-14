import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ComposerPanelKeyboardTests: XCTestCase {
    private func actions(_ count: Int, disabled: Set<Int> = []) -> [FlareComposerAction] {
        (0..<count).map { FlareComposerAction(id: "a\($0)", icon: "plugin", enabled: !disabled.contains($0)) }
    }

    func testFourArrowsKeepDisabledSlotsAndReachTheShortLastRow() {
        let grid = ComposerPanelKeyboard(actions: actions(10, disabled: [1, 4]), columns: 4, rowsPerPage: nil)
        XCTAssertEqual(grid.current(on: 0, keeping: nil), "a0")
        XCTAssertEqual(grid.command(.right, active: "a0", page: 0), .focus("a2", page: 0))
        XCTAssertEqual(grid.command(.left, active: "a2", page: 0), .focus("a0", page: 0))
        XCTAssertEqual(grid.command(.down, active: "a0", page: 0), .focus("a8", page: 0))
        XCTAssertEqual(grid.command(.up, active: "a8", page: 0), .focus("a0", page: 0))
        XCTAssertEqual(grid.command(.right, active: "a3", page: 0), .focus("a5", page: 0))
        XCTAssertNil(grid.command(.left, active: "a0", page: 0))
        XCTAssertNil(grid.command(.down, active: "a7", page: 0))
        XCTAssertNil(grid.command(.right, active: "a9", page: 0))
        XCTAssertEqual(grid.command(.enter, active: "a8", page: 0), .select("a8"))
    }

    func testPhoneNavigationFollowsPageChangesAndReturnCannotRunAnOffscreenTile() {
        let grid = ComposerPanelKeyboard(actions: actions(11), columns: 4, rowsPerPage: 2)
        XCTAssertNil(grid.command(.enter, active: nil, page: 0))
        XCTAssertEqual(grid.command(.right, active: nil, page: 0), .focus("a0", page: 0))
        XCTAssertEqual(grid.command(.right, active: nil, page: 1), .focus("a8", page: 1))
        XCTAssertEqual(grid.command(.down, active: "a6", page: 0), .focus("a10", page: 1))
        XCTAssertEqual(grid.command(.up, active: "a10", page: 1), .focus("a6", page: 0))
        XCTAssertEqual(grid.command(.right, active: "a7", page: 0), .focus("a8", page: 1))
        XCTAssertEqual(grid.command(.left, active: "a8", page: 1), .focus("a7", page: 0))
        XCTAssertEqual(grid.current(on: 1, keeping: "a5"), "a8")
        XCTAssertNil(grid.command(.enter, active: "a5", page: 1))
        XCTAssertEqual(grid.command(.enter, active: "a10", page: 1), .select("a10"))
    }

    func testMenuRefreshKeepsAnEnabledIDAndRejectsRemovedOrDisabledItems() {
        let grid = ComposerPanelKeyboard(actions: actions(5, disabled: [0, 2]), columns: 3, rowsPerPage: 2)
        XCTAssertEqual(grid.clampedPage(1), 0)
        XCTAssertEqual(grid.current(on: 0, keeping: "a4"), "a4")
        XCTAssertEqual(grid.current(on: 0, keeping: "a2"), "a1")
        XCTAssertEqual(grid.current(on: 0, keeping: "a6"), "a1")
        XCTAssertNil(grid.command(.enter, active: "a6", page: 0))
        XCTAssertNil(grid.command(.enter, active: "a2", page: 0))
        XCTAssertEqual(grid.command(.up, active: "a4", page: 0), .focus("a1", page: 0))
    }

    func testLoadingAndEmptyPagesHaveNoAction() {
        let grid = ComposerPanelKeyboard(actions: actions(4, disabled: [2, 3]), columns: 2, rowsPerPage: 1)
        XCTAssertNil(grid.command(.enter, active: nil, page: 1))
        XCTAssertEqual(grid.command(.up, active: nil, page: 1), .focus("a1", page: 0))
        let empty = ComposerPanelKeyboard(actions: [], columns: 4, rowsPerPage: nil)
        for key in ComposerPanelKeyboard.Key.allCases {
            XCTAssertNil(empty.command(key, active: nil, page: 0))
        }
    }

    @MainActor
    func testReturnInvokesOnlyTheFirstEnabledHostActionWhenThePanelOpens() throws {
        var selected: [String] = []
        let panel = FlareComposerActionPanel(
            actions: actions(3, disabled: [0]), formFactor: .desktop, loading: true,
            onAction: { selected.append($0.id) })
        let keys = ComposerPanelKeyboard.Key.allCases
        let commands = try panel.inspect().findAll(ViewType.Button.self).filter {
            (try? $0.accessibilityHidden()) == true
        }
        XCTAssertEqual(commands.count, keys.count)
        let enter = try XCTUnwrap(zip(keys, commands).first { $0.0.equivalent.character == KeyEquivalent.return.character })
        try enter.1.tap()
        XCTAssertEqual(selected, ["a1"])
    }
}
