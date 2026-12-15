import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The "+" panel pages on a phone (rows × columns per page) and shows at most three scrolling rows on a desktop; a
/// new list keeps the page, and a composer whose menu is empty hides "+".
final class ComposerActionPanelPagingTests: XCTestCase {
    private func actions(_ count: Int) -> [FlareComposerAction] {
        (0..<count).map { FlareComposerAction(id: "a\($0)", label: "a\($0)", icon: "plugin") }
    }

    @MainActor
    func testBothGroupsEnableFiltersAndRevocationRestoresAll() throws {
        let tiles = [FlareComposerAction(id: "a", icon: "image", group: "attachments"),
                     .init(id: "unknown", icon: "plugin"),
                     .init(id: "b", icon: "plugin", group: "interactions"),
                     .init(id: "c", icon: "file", group: "attachments")]
        typealias Panel = FlareComposerActionPanel
        XCTAssertNoThrow(try Panel(actions: tiles).inspect().find(FilterTabsView.self))
        XCTAssertEqual(Panel.filtered(tiles, group: "all").map(\.id), ["a", "unknown", "b", "c"])
        XCTAssertEqual(Panel.filtered(tiles, group: "attachments").map(\.id), ["a", "c"])
        XCTAssertEqual(Panel.filtered(tiles, group: "interactions").map(\.id), ["b"])
        let remaining = tiles.filter { $0.id != "b" }
        XCTAssertEqual(Panel.filtered(remaining, group: "interactions").map(\.id), ["a", "unknown", "c"])
        XCTAssertThrowsError(try Panel(actions: remaining).inspect().find(FilterTabsView.self))
    }

    func testAPhonePagesTheGridByRowsAndColumns() {
        let ids = (0..<11).map { "a\($0)" }
        XCTAssertEqual(composerPanelPages(ids, rows: 2, columns: 4).map(\.count), [8, 3])
        XCTAssertEqual(composerPanelPages(ids, rows: 2, columns: 4)[1], ["a8", "a9", "a10"])
        XCTAssertEqual(composerPanelPages(ids, rows: 1, columns: 5).map(\.count), [5, 5, 1])
        XCTAssertTrue(composerPanelPages([String](), rows: 2, columns: 4).isEmpty)
    }

    func testANewListKeepsThePageAndClampsWhenPagesGoAway() {
        XCTAssertEqual(composerPanelPage(1, pages: 2), 1)
        XCTAssertEqual(composerPanelPage(1, pages: 1), 0)
        XCTAssertEqual(composerPanelPage(3, pages: 0), 0)
    }

    @MainActor
    func testAPhonePagesAndADesktopScrolls() throws {
        let phone = FlareComposerActionPanel(actions: actions(13))
        XCTAssertEqual(phone.rowCount, 2)
        XCTAssertEqual(composerPanelPages(actions(17), rows: phone.rowCount, columns: 4).map(\.count), [8, 8, 1])
        XCTAssertNoThrow(try phone.inspect().find(ViewType.GeometryReader.self))
        XCTAssertThrowsError(try phone.inspect().find(ViewType.ScrollView.self))
        let desktop = FlareComposerActionPanel(actions: actions(17), formFactor: .desktop)
        XCTAssertEqual(desktop.rowCount, 3)
        XCTAssertNoThrow(try desktop.inspect().find(ViewType.ScrollView.self))
        XCTAssertThrowsError(try desktop.inspect().find(ViewType.GeometryReader.self))
        XCTAssertEqual(try desktop.inspect().findAll(ViewType.Button.self).count, 17)
        XCTAssertEqual(try desktop.inspect().findAll(FlareIconTile.self).count, 17)
        XCTAssertEqual(FlareComposerActionPanel.rowHeight, 81)
    }

    @MainActor
    func testPhoneKeepsTheAccessibleTitleWithoutSpendingARowEvenWithTheSamePaging() throws {
        let panel = FlareComposerActionPanel(actions: actions(7))
        let title = FlareStrings().composerToolsTitle
        XCTAssertEqual(try panel.inspect().vStack().accessibilityLabel().string(), title)
        #if os(macOS)
        XCTAssertNoThrow(try panel.inspect().find(text: title))
        func height(_ mode: FlareApplicationResponsiveMode) -> CGFloat {
            let view = panel.environment(\.flareShellResponsiveMode, mode).frame(width: 390)
            return NSHostingView(rootView: view).fittingSize.height
        }
        XCTAssertEqual(height(.tablet), height(.desktop))
        XCTAssertEqual(height(.desktop) - height(.mobile), FlareSizes.spacingXl + FlareSizes.spacingSm)
        #endif
    }

    @MainActor
    func testAComposerWhoseMenuIsEmptyHidesPlus() throws {
        func keyNames(_ actions: [FlareComposerAction]) throws -> Set<String> {
            let view = ComposerView(onSend: { _ in }, actions: actions, onAction: { _ in })
            return Set(try view.inspect().findAll(ViewType.Button.self).compactMap { try? $0.accessibilityLabel().string() })
        }
        let more = FlareStrings().composerMore
        XCTAssertTrue(try keyNames(actions(1)).contains(more))
        XCTAssertFalse(try keyNames([]).contains(more))
    }
}
