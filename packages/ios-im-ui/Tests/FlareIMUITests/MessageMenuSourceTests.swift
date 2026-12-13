#if os(macOS)
import AppKit
#endif
import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// MessageList `menu` (``FlareMessageMenuSource``): the long-press sheet and the pointer menu are drawn from one set of
/// entries, a missing snapshot reads "正在读取…" and asks the host, and rows coming on screen are prefetched.
final class MessageMenuSourceTests: XCTestCase {
    private let zh = FlareStrings()
    private let report = FlareMessageMenuEntry(id: "report", label: FlareStrings().report, icon: "report")

    private func message(_ id: String, _ text: String = "你好") -> FlareMessageData {
        FlareMessageData(id: id, senderId: "u", senderName: "U", content: FlareTextContent(text))
    }

    private func source(_ snapshots: [String: FlareMessageActionAvailability], prefetched: @escaping ([String]) -> Void = { _ in },
                        performed: @escaping (String, String) -> Void = { _, _ in }) -> FlareMessageMenuSource {
        let report = report
        return FlareMessageMenuSource(availability: { snapshots[$0.id] }, prefetch: prefetched, hiddenActions: ["pinSelf"],
                                      extraActions: { $0.senderId == "me" ? [] : [report] },
                                      perform: { performed($0.id, $1) })
    }

    private let snapshot = FlareMessageActionAvailability(canReply: true, canForward: true, canCopy: true,
                                                          canDelete: true, canPin: true)

    func testBothMenusAreTheSheetsEntryFunction() throws {
        let menu = source(["m": snapshot])
        let entries = try XCTUnwrap(menu.entries(for: message("m"), strings: zh))
        XCTAssertEqual(entries, messageMenuEntries(snapshot, strings: zh, hidden: ["pinSelf"], extra: [report],
                                                   content: FlareTextContent("你好")))
        XCTAssertFalse(entries.contains { $0.id == "pinSelf" }, "hidden actions are left out")
        XCTAssertEqual(entries.last?.id, "report", "extra actions follow")
        let pointer = MessagePointerActions(source: menu, message: message("m"), strings: zh, handlesReactions: true)
        let ids = pointer.sections.map { $0.map(\.id) }
        XCTAssertEqual(Set(ids.flatMap { $0 }), Set(entries.map(\.id)), "the same entries as the sheet")
        XCTAssertEqual(ids, [["reply", "forward", "copy", "pin"], ["mark", "report"], ["deleteSelf"]])
        XCTAssertEqual(pointer.items.filter(\.danger).map(\.id), ["deleteSelf"])
        XCTAssertFalse(pointer.canReact)
        #if os(macOS)
        XCTAssertTrue(FlareMessageMenuSource.pointerIdiom)
        #endif
        XCTAssertTrue(MessageListView.longPressEnabled(multiSelectMode: false, onMessageLongPress: nil, menu: menu))
        XCTAssertFalse(MessageListView.longPressEnabled(multiSelectMode: true, onMessageLongPress: nil, menu: menu))
    }

    /// The sheet the list opens draws the same entries, in order, and sends the choice to `perform`.
    @MainActor
    func testTheSheetDrawsTheSameEntriesAndPerformsTheChoice() throws {
        var performed: [String] = []
        var closed = 0
        let menu = source(["m": snapshot], performed: { performed.append("\($0):\($1)") })
        let sheet = MessageListView.menuSheet(message("m"), menu: menu, onReact: nil, done: { closed += 1 })
        let entries = try XCTUnwrap(menu.entries(for: message("m"), strings: zh))
        let view = try sheet.inspect()
        let labels = view.findAll(ViewType.Button.self).compactMap { try? $0.accessibilityLabel().string() }
        let sections = MessageMenuSections(entries)
        XCTAssertEqual(labels, (sections.quick + sections.list + sections.danger).map(\.label))
        try view.find(button: report.label).tap()
        XCTAssertEqual(performed, ["m:report"])
        XCTAssertEqual(closed, 1, "the sheet closes before the action runs")
    }

    /// The host's entries are asked for per message: "report" on someone else's message only, in both menus.
    @MainActor
    func testTheHostsEntriesFollowTheMessage() throws {
        let menu = source(["m": snapshot, "mine": snapshot])
        let own = FlareMessageData(id: "mine", senderId: "me", senderName: "Me", content: FlareTextContent("你好"))
        XCTAssertFalse(try XCTUnwrap(menu.entries(for: own, strings: zh)).contains { $0.id == "report" })
        XCTAssertTrue(try XCTUnwrap(menu.entries(for: message("m"), strings: zh)).contains { $0.id == "report" })
        let sheet = try MessageListView.menuSheet(own, menu: menu, onReact: nil, done: {}).inspect()
        XCTAssertThrowsError(try sheet.find(button: report.label), "the sheet draws the same entries")
    }

    func testWithoutASnapshotThePointerMenuIsOneLoadingItem() {
        let menu = source([:])
        XCTAssertNil(menu.entries(for: message("m"), strings: zh))
        let pointer = MessagePointerActions(source: menu, message: message("m"), strings: zh, handlesReactions: true)
        XCTAssertTrue(pointer.loading)
        XCTAssertEqual(pointer.items.map(\.label), [zh.messageMenuLoading])
        XCTAssertFalse(pointer.items[0].enabled)
        XCTAssertEqual(zh.messageMenuLoading, "正在读取…")
        XCTAssertEqual(FlareStrings.english.messageMenuLoading, "Loading…")
    }

    /// Ids asked for in one turn of the run loop go out in one call; an id is asked once until it settles.
    func testThePrefetcherBatchesAndAsksOnce() {
        var calls: [[String]] = []
        let prefetcher = FlareMessageMenuPrefetcher()
        let record: ([String]) -> Void = { calls.append($0) }
        prefetcher.request("a", record)
        prefetcher.request("b", record)
        prefetcher.request("a", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(calls, [["a", "b"]])
        prefetcher.request("a", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(calls.count, 1, "still waiting for a's snapshot")
        prefetcher.settle("a")
        prefetcher.request("a", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(calls, [["a", "b"], ["a"]])
    }

    /// A menu asked for without a snapshot asks again even while an earlier request waits: that request may have
    /// failed, or its snapshot lapsed since. A row coming on screen still asks once.
    func testAMenuAskedForWithoutASnapshotAlwaysAsks() {
        var calls: [[String]] = []
        let prefetcher = FlareMessageMenuPrefetcher()
        let record: ([String]) -> Void = { calls.append($0) }
        prefetcher.request("a", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        prefetcher.ask("a", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(calls, [["a"], ["a"]], "the menu's ask is not swallowed as a repeat")
        prefetcher.request("a", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(calls.count, 2, "a row coming on screen still waits for the asked snapshot")
    }

    /// Messages whose snapshot arrived are settled; the ones still waiting stay asked for.
    func testArrivedSnapshotsSettleTheirRequests() {
        var calls: [[String]] = []
        let prefetcher = FlareMessageMenuPrefetcher()
        let record: ([String]) -> Void = { calls.append($0) }
        prefetcher.request("a", record)
        prefetcher.request("b", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        prefetcher.settleArrived { $0 == "a" }
        prefetcher.request("a", record)
        prefetcher.request("b", record)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(calls, [["a", "b"], ["a"]])
    }

    #if os(macOS)
    /// Laid out for real: the rows on screen without a snapshot are asked for in one call, the one with a snapshot is
    /// not, and a notice row never is.
    @MainActor
    func testRowsComingOnScreenArePrefetched() {
        _ = NSApplication.shared
        var calls: [[String]] = []
        let notice = FlareMessageData(id: "n", senderId: "system", senderName: "", content: FlareNotificationContent("x"))
        let list = MessageListView(messages: [message("a"), message("b"), notice], currentUserId: "me",
                                   menu: source(["b": snapshot], prefetched: { calls.append($0) }))
        let size = NSSize(width: 400, height: 600)
        let host = NSHostingView(rootView: list.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        host.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        XCTAssertEqual(calls.flatMap { $0 }.sorted(), ["a"])
        XCTAssertEqual(calls.count, 1)
    }

    /// Laid out for real: a row whose snapshot arrived is settled when the list redraws with it, so once the snapshot
    /// lapses and the row comes back without one it is asked for again instead of being swallowed as a repeat.
    @MainActor
    func testARowWhoseSnapshotArrivedIsAskedForAgainAfterItLapses() {
        _ = NSApplication.shared
        var calls: [[String]] = []
        let model = MenuHostModel()
        let report = report
        let screen = MenuHostScreen(model: model) { snapshots in
            FlareMessageMenuSource(availability: { snapshots[$0.id] }, prefetch: { calls.append($0) },
                                   extraActions: { _ in [report] }, perform: { _, _ in })
        }
        let size = NSSize(width: 400, height: 600)
        let host = NSHostingView(rootView: screen.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        func settle() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            host.layoutSubtreeIfNeeded()
        }
        model.messages = [message("a")]
        settle()
        XCTAssertEqual(calls, [["a"]], "on screen without a snapshot: asked for")
        model.snapshots = ["a": snapshot]
        settle()
        model.snapshots = [:]
        model.messages = []
        settle()
        model.messages = [message("a")]
        settle()
        XCTAssertEqual(calls, [["a"], ["a"]], "back on screen after the snapshot lapsed: asked for again")
    }

    /// Exercise real AppKit input against the kit's own SwiftUI surface.
    @MainActor
    private func withOpenMenu(initial: FlareMessageActionAvailability?,
                              inspect: (MenuHostModel, NSView, () -> [[String]]) throws -> Void) throws {
        _ = NSApplication.shared
        let model = MenuHostModel()
        model.messages = [message("a")]
        model.snapshots["a"] = initial
        var calls: [[String]] = []
        let screen = MenuHostScreen(model: model) { snapshots in
            self.source(snapshots, prefetched: { calls.append($0) })
        }
        let size = NSSize(width: 400, height: 480)
        let host = NSHostingView(rootView: screen.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        if initial == nil { waitFor { calls == [["a"]] } }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))

        var y: CGFloat = 8
        while menuLabels(model).isEmpty && y < size.height {
            for type in [NSEvent.EventType.rightMouseDown, .rightMouseUp] {
                let event = try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: NSPoint(x: 120, y: y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                    eventNumber: 0, clickCount: 1, pressure: 1))
                NSApp.sendEvent(event)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            y += 12
        }
        XCTAssertFalse(menuLabels(model).isEmpty, "secondary click opens a kit menu")
        try inspect(model, host, { calls })
    }

    @MainActor private func waitFor(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(2)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        XCTAssertTrue(condition(), file: file, line: line)
    }

    private func menuLabels(_ model: MenuHostModel) -> [String] {
        model.items.map { $0.label + ($0.enabled ? "" : " (off)") }
    }

    private func expectedTitles(_ snapshot: FlareMessageActionAvailability) -> [String] {
        MessagePointerActions(source: source(["a": snapshot]), message: message("a"),
                              strings: zh, handlesReactions: false).items.map(\.label)
    }

    @MainActor
    func testAnOpenPointerMenuFollowsTheSnapshot() throws {
        try withOpenMenu(initial: nil) { model, host, calls in
            XCTAssertEqual(menuLabels(model), [zh.messageMenuLoading + " (off)"])
            waitFor { calls() == [["a"], ["a"]] }
            model.snapshots = ["a": snapshot]
            waitFor { menuLabels(model) == expectedTitles(snapshot) }
            let narrowed = FlareMessageActionAvailability(canReply: true, canCopy: true)
            model.snapshots = ["a": narrowed]
            waitFor { menuLabels(model) == expectedTitles(narrowed) }
            XCTAssertFalse(menuLabels(model).contains(zh.messageActionDeleteSelf))
            XCTAssertTrue(menuLabels(model).contains(zh.messageActionReply))
        }
    }

    @MainActor
    func testAnOpenPointerMenuAsksAgainForASnapshotTheHostDrops() throws {
        try withOpenMenu(initial: snapshot) { model, host, calls in
            XCTAssertEqual(menuLabels(model), expectedTitles(snapshot))
            XCTAssertEqual(calls(), [])
            model.snapshots = [:]
            waitFor { calls() == [["a"]] && menuLabels(model) == [zh.messageMenuLoading + " (off)"] }
            for _ in 0..<2 {
                model.messages = [message("a")]
                model.redraws += 1
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                XCTAssertEqual(calls(), [["a"]])
            }
            let unpinnable = FlareMessageActionAvailability(canReply: true, canCopy: true, canUnpin: true)
            model.snapshots = ["a": unpinnable]
            waitFor { menuLabels(model) == expectedTitles(unpinnable) }
            XCTAssertTrue(menuLabels(model).contains(zh.messageActionUnpin))
            XCTAssertFalse(menuLabels(model).contains(zh.messageActionDeleteSelf))
            model.snapshots = [:]
            waitFor { calls() == [["a"], ["a"]] }
            model.messages = []
            waitFor { menuLabels(model).isEmpty }
            model.redraws += 1
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            XCTAssertEqual(calls(), [["a"], ["a"]], "a closed menu asks for nothing")
        }
    }
    #endif
}

#if os(macOS)
/// A host that redraws its list when its snapshots or messages change.
private final class MenuHostModel: ObservableObject {
    @Published var snapshots: [String: FlareMessageActionAvailability] = [:]
    @Published var messages: [FlareMessageData] = []
    /// Bumped for a redraw that changes nothing the menu reads.
    @Published var redraws = 0
    var items: [FlareActionItem] = []
}

private struct MenuHostScreen: View {
    @ObservedObject var model: MenuHostModel
    let menu: ([String: FlareMessageActionAvailability]) -> FlareMessageMenuSource
    var body: some View {
        let _ = model.redraws
        MessageListView(messages: model.messages, currentUserId: "me", menu: menu(model.snapshots))
            .onPreferenceChange(MessageMenuItemsKey.self) { model.items = $0 }
    }
}
#endif
