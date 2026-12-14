import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class GlobalSearchPanelTests: XCTestCase {
    @MainActor
    func testPhoneDirectoryRowsUseTheListAvatarAndOneLineName() throws {
        for kind in [SearchResultKind.contact, .group] {
            let row = SearchResultRowView(row: .hit(kind, "id"), title: "Blue", open: {})
            let tree = try row.inspect()
            let name = try tree.find(text: "Blue")
            XCTAssertEqual(try name.attributes().font().size(), 16)
            XCTAssertEqual(try name.lineLimit(), 1)
            let avatar = try tree.find(AvatarView.self).actualView()
            let height = try avatar.inspect().zStack().fixedFrame().height
            let padding = try tree.find(ViewType.HStack.self).padding()
            XCTAssertEqual(height, 35)
            XCTAssertEqual(padding, EdgeInsets(top: 12, leading: 18, bottom: 12, trailing: 18))
            XCTAssertEqual(height + padding.top + padding.bottom, 59)
        }
    }

    @MainActor
    func testPhoneMessageUsesAnInkGlyphAndLeavesTheExcerptVisible() throws {
        let excerpt = String(repeating: "Long excerpt ", count: 8)
        let row = SearchResultRowView(row: .hit(.message, "m"), title: "Blue", subtitle: excerpt, meta: "09:43", open: {})
        let stack = try row.inspect().find(ViewType.HStack.self)
        let icon = try stack.find(ViewType.Image.self)
        let leading = try stack.padding().leading
        let gap = try XCTUnwrap(stack.spacing())
        XCTAssertEqual(leading, 18)
        XCTAssertEqual(try icon.foregroundColor(), FlareColors.of(.light).textPrimary)
        // The drawing fits inside the semantic icon canvas. The canvas sets the text origin.
        let canvas = try stack.find(IconView.self).actualView()
        #if canImport(AppKit)
        let host = NSHostingController(rootView: canvas)
        #else
        let host = UIHostingController(rootView: canvas)
        #endif
        let size = host.sizeThatFits(in: CGSize(width: 100, height: 100))
        XCTAssertEqual(size, CGSize(width: FlareSizes.iconSizeMd, height: FlareSizes.iconSizeMd))
        XCTAssertLessThanOrEqual(try icon.fixedWidth(), size.width)
        XCTAssertEqual(leading + size.width + gap, 48)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(stack.flexFrame().minHeight), FlareSizes.touchTargetMin)
        XCTAssertEqual(try stack.find(text: "Blue").lineLimit(), 1)
        let snippet = try stack.find(text: excerpt)
        XCTAssertEqual(try snippet.lineLimit(), 1)
        XCTAssertEqual(try snippet.truncationMode(), .tail)
        XCTAssertThrowsError(try stack.find(text: "09:43"))
        let button = try row.inspect().find(ViewType.Button.self)
        XCTAssertEqual(try button.accessibilityLabel().string(), "Blue, " + excerpt)
    }

    func testMovementSpansSectionsWithoutConfusingEqualIDs() {
        let kinds: [SearchResultKind] = [.contact, .group, .message, .service]
        let groups = kinds.map { kind in
            SearchResultGroup(kind: kind, label: kind.rawValue,
                              items: [SearchResultItem(id: "42", kind: kind, title: "hit")])
        }
        let rows = SearchRow.rows(recent: [], quickAccess: false, services: true, groups: groups, lookup: true)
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

    func testAnUnselectedReturnNeverLooksUpOrLaunchesAShortcut() {
        XCTAssertNil(SearchRow.move(-1, from: nil, in: []))
        XCTAssertNil(SearchRow.target(nil, in: [.lookup]))
        XCTAssertNil(SearchRow.target(.lookup, in: []))
        let rows = SearchRow.rows(recent: ["blue", "red"], quickAccess: true, services: true, groups: [], lookup: false)
        XCTAssertEqual(rows, [.recent("blue"), .recent("red"), .addFriend, .services])
        XCTAssertNil(SearchRow.target(nil, in: rows))
        XCTAssertEqual(SearchRow.move(1, from: nil, in: rows), .recent("blue"))
        XCTAssertEqual(SearchRow.target(.recent("red"), in: rows), .recent("red"))
    }

    @MainActor
    func testLocalMissExplainsScopeAndOnlyTheButtonStartsALookup() throws {
        var lookedUp: [String] = []
        let criteria = FlareSearchCriteria(query: "apple", filterId: "all")
        let global = FlareGlobalSearchPage(layout: flareLayoutGlobalSearch(criteria.query, results: [:], recentConversations: []),
                                           onLookup: { lookedUp.append($0) }, conversations: [],
                                           onRecent: { _ in XCTFail() }, onAddFriend: {}, onServices: {}, onEdit: {})
        let panel = SearchPanelView(snapshot: .init(criteria: criteria, state: .success),
                                    filters: [:], onSearch: { _ in XCTFail() }, global: global)
        let view = try panel.inspect()
        let strings = FlareAppStrings.zhCN
        XCTAssertNoThrow(try view.find(text: strings.searchLocalOnly))
        XCTAssertNoThrow(try view.find(text: strings.searchLookupRemoteHint))
        XCTAssertTrue(lookedUp.isEmpty)
        try view.find(button: strings.searchLookupRemote).tap()
        XCTAssertEqual(lookedUp, [criteria.query])
    }

    @MainActor
    func testEmptyPageOpensSixRecentChatsAndBothQuickActionsWithoutSearching() throws {
        var actions: [String] = []
        let criteria = FlareSearchCriteria(query: "", filterId: "all")
        let conversations = (1...7).map { ConversationRowData(id: "c\($0)", title: "Chat \($0)") }
        let layout = flareLayoutGlobalSearch("", results: [:], recentConversations: conversations.map(\.id))
        let global = FlareGlobalSearchPage(layout: layout, onLookup: { _ in XCTFail() },
                                           conversations: conversations.reversed(),
                                           onRecent: { actions.append($0) }, onAddFriend: { actions.append("add") },
                                           onServices: { actions.append("services") }, onEdit: {})
        let view = try SearchPanelView(snapshot: .init(criteria: criteria, state: .idle), filters: [:],
                                       onSearch: { _ in XCTFail() }, global: global).inspect()
        let strings = FlareAppStrings.zhCN
        XCTAssertNoThrow(try view.find(text: strings.searchRecentConversations))
        XCTAssertNoThrow(try view.find(text: strings.searchQuickAccess))
        XCTAssertThrowsError(try view.find(text: strings.searchLookupRemote))
        XCTAssertThrowsError(try view.find(text: "Chat 7"))
        XCTAssertEqual(global.conversations.map(\.id), (1...6).map { "c\($0)" })
        try view.find(button: "Chat 6").tap()
        try view.find(button: strings.shellAddFriend).tap()
        try view.find(button: strings.meServiceCenter).tap()
        XCTAssertEqual(actions, ["c6", "add", "services"])
    }

    @MainActor
    func testUnavailableServicesCannotBeClickedOrSelectedWithArrowKeys() throws {
        let global = FlareGlobalSearchPage(layout: flareLayoutGlobalSearch("", results: [:], recentConversations: []),
                                           onLookup: { _ in XCTFail() }, conversations: [],
                                           onRecent: { _ in XCTFail() }, onAddFriend: {}, onServices: nil, onEdit: {})
        let panel = SearchPanelView(snapshot: .init(criteria: .init(query: "", filterId: "all"), state: .idle),
                                    filters: [:], onSearch: { _ in XCTFail() }, layout: .palette, global: global)
        let rows = try panel.inspect().findAll(SearchResultRowView.self).map { try $0.actualView().row }
        XCTAssertEqual(rows, [.addFriend])
        let keyboard = SearchRow.rows(recent: [], quickAccess: true, services: false, groups: [], lookup: false)
        XCTAssertEqual(keyboard, rows)
        XCTAssertEqual(SearchRow.move(1, from: .addFriend, in: keyboard), .addFriend)
        XCTAssertNil(SearchRow.target(.services, in: keyboard))
    }

    #if canImport(AppKit)
    @MainActor
    func testSavedServiceFilterReturnsToAllWithoutLosingQueryWhenTheCatalogIsHidden() async {
        let searched = expectation(description: "resubmitted under all")
        let criteria = FlareSearchCriteria(query: "Blue", filterId: "service")
        let global = FlareGlobalSearchPage(layout: flareLayoutGlobalSearch("Blue", results: [:], recentConversations: []),
                                           onLookup: { _ in XCTFail() }, conversations: [],
                                           onRecent: { _ in XCTFail() }, onAddFriend: {}, onServices: {}, onEdit: {})
        let panel = SearchPanelView(snapshot: .init(criteria: criteria, state: .success),
                                    filters: ["all": "All", "contact": "Contacts"],
                                    onSearch: { query in
                                        XCTAssertEqual(query, .init(query: "Blue", filterId: "all"))
                                        searched.fulfill()
                                    }, filterOrder: ["all", "contact", "service"], layout: .palette, global: global)
        let host = NSHostingView(rootView: panel.frame(width: 568, height: 400))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 568, height: 400),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        await fulfillment(of: [searched], timeout: 3)
    }
    #endif

    func testPalettePreselectsTheFirstLocalRowAndNavigationMovesFromThere() {
        let rows: [SearchRow] = [.hit(.contact, "c"), .hit(.message, "m"), .lookup]
        let active = SearchRow.selected(nil, in: rows, palette: true)
        XCTAssertEqual(active, rows.first)
        XCTAssertEqual(SearchRow.target(active, in: rows), rows.first)
        XCTAssertEqual(SearchRow.move(1, from: active, in: rows), rows[1])
        XCTAssertNil(SearchRow.selected(nil, in: rows, palette: false))
        XCTAssertNil(SearchRow.selected(nil, in: [.lookup], palette: true))
        XCTAssertEqual(SearchRow.selected(.lookup, in: rows, palette: true), .lookup)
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

    func testSearchPaletteTracksTheRailAndClampsToAvailableSpace() {
        let wide = SearchPaletteLayout.frame(in: CGSize(width: 1440, height: 900))
        XCTAssertEqual(wide.width, 568)
        XCTAssertEqual(wide.height, 504)
        XCTAssertEqual(wide.minX, FlareSizes.navigationRailWidth + 8)
        XCTAssertEqual(wide.minY, 62)
        let narrow = SearchPaletteLayout.frame(in: CGSize(width: 600, height: 480))
        XCTAssertEqual(narrow.maxX, 590)
        XCTAssertLessThanOrEqual(narrow.maxY, 480 - 8)
        XCTAssertEqual(narrow.minY, 480 * 0.08, accuracy: 0.001)
    }

    @MainActor
    func testQuickAccessHeadingFitsBelowSixDesktopRecents() throws {
        let frame = SearchPaletteLayout.frame(in: CGSize(width: 1024, height: 720))
        let conversations = (1...6).map { ConversationRowData(id: "c\($0)", title: "Chat \($0)") }
        let layout = flareLayoutGlobalSearch("", results: [:], recentConversations: conversations.map(\.id))
        let global = FlareGlobalSearchPage(layout: layout, onLookup: { _ in }, conversations: conversations,
                                           onRecent: { _ in }, onAddFriend: {}, onServices: {}, onEdit: {})
        let panel = SearchPanelView(snapshot: .init(criteria: .init(query: "", filterId: "all"), state: .idle),
                                    filters: ["all": "综合", "message": "消息"], onSearch: { _ in },
                                    layout: .palette, global: global)
        let tree = try panel.inspect()
        let rows = try tree.findAll(SearchResultRowView.self).map { try $0.actualView() }
        let headings = try tree.findAll(SearchGroupHeading.self).map { try $0.actualView() }
        XCTAssertEqual(rows.map(\.row), conversations.map { .recent($0.id) } + [.addFriend, .services])
        XCTAssertEqual(headings.map(\.label), [FlareAppStrings.zhCN.searchRecentConversations, FlareAppStrings.zhCN.searchQuickAccess])
        let search = try tree.find(SearchBarView.self)
        let field = try search.actualView()
        let insets = try search.padding()
        let tabs = try tree.find(FilterTabsView.self).actualView()
        let measured = VStack(spacing: 0) {
            field.padding(insets)
            tabs
            headings.first?.padding(.top, 4)
            ForEach(rows.prefix(6), id: \.row) { $0 }
            headings.last
        }
        .environment(\.searchPresentation, SearchResultPresentation(palette: true))
        .environment(\.flareShellResponsiveMode, .desktop)
        .dynamicTypeSize(.large)
        #if canImport(AppKit)
        let host = NSHostingController(rootView: measured)
        #else
        let host = UIHostingController(rootView: measured)
        #endif
        XCTAssertEqual(frame.height, 504)
        let fitted = host.sizeThatFits(in: CGSize(width: frame.width, height: 1_000))
        XCTAssertLessThanOrEqual(fitted.height, frame.height)
    }
}
