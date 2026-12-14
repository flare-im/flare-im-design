import CoreGraphics
import Foundation
import SwiftUI
import XCTest
@testable import FlareIMUI

/// Whether the reader is at the bottom (`spec/message-list-paging-vectors.json` `atBottom`): the shared steps on the
/// list's report. The hosted tests below run the same rules on the component.
final class MessageListAtBottomTests: XCTestCase {
    private struct Table: Decodable {
        struct Group: Decodable {
            struct Step: Decodable {
                let `do`: String
                let fromBottom: CGFloat?
                let reports: Bool?
            }
            struct Case: Decodable {
                let id: String
                let steps: [Step]
            }
            let within: CGFloat
            let cases: [Case]
        }
        let atBottom: Group
    }

    private func table() throws -> Table.Group {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let url = root.appendingPathComponent("spec/message-list-paging-vectors.json")
        return try JSONDecoder().decode(Table.self, from: Data(contentsOf: url)).atBottom
    }

    func testTheBottomIsWithinTheDistanceTheTableNames() throws {
        let group = try table()
        XCTAssertEqual(FlareMessageListPaging.bottomWithin, group.within)
        XCTAssertEqual(TimelineFollow.stickyDistance, group.within)
        XCTAssertGreaterThanOrEqual(group.cases.count, 18)
    }

    func testTheReportTellsWhatTheTableSays() throws {
        for vector in try table().cases {
            var report = FlareMessageListPaging.BottomReport()
            let told: [Bool?] = try vector.steps.map { step in
                switch step.do {
                case "layout": return report.layout(fromBottom: try XCTUnwrap(step.fromBottom))
                case "replaced": return report.replaced()
                case "jumpedToLatest": return report.jumpedToLatest()
                case "located": return report.located()
                case "readerMoved": return report.readerMoved()
                case "wentToLatest": return report.wentToLatest()
                case "emptied": return report.emptied()
                case "anotherConversation": report.anotherConversation(); return nil
                default: XCTFail("unknown step \(step.do)"); return nil
                }
            }
            XCTAssertEqual(told, vector.steps.map(\.reports), vector.id)
        }
    }

    /// The rows tell the report which change they were: a replacement, the latest window asked for, or the reader's
    /// own message added at the end; the newest row of a replaced window is not the reader's arrival, even when theirs.
    func testTheRowsSayWhichChangeTheReportReads() {
        func rows(_ ids: [String], own: Set<String> = []) -> [TimelineFollow.Row] {
            ids.map { TimelineFollow.Row(id: $0, own: own.contains($0)) }
        }
        var follow = TimelineFollow()
        var paging = TimelinePaging()
        _ = paging.rowsChanged(from: ["a", "b"], to: TimelinePagingRows(rows: rows(["a", "b", "c"], own: ["c"]), detached: false), follow: &follow)
        XCTAssertEqual(paging.bottomStep, .ownArrived)
        _ = paging.rowsChanged(from: ["a", "b", "c"], to: TimelinePagingRows(rows: rows(["a", "b", "c", "d"]), detached: false), follow: &follow)
        XCTAssertEqual(paging.bottomStep, .none)
        _ = paging.rowsChanged(from: ["a", "b", "c", "d"], to: TimelinePagingRows(rows: rows(["x", "y"], own: ["y"]), detached: true), follow: &follow)
        XCTAssertEqual(paging.bottomStep, .replaced)
        paging.jumpRequested = true
        _ = paging.rowsChanged(from: ["x", "y"], to: TimelinePagingRows(rows: rows(["p", "q"]), detached: false), follow: &follow)
        XCTAssertEqual(paging.bottomStep, .jumpedToLatest)
    }
}

#if os(macOS)
import AppKit

/// The same rules on a hosted list, scrolled with wheel events the scroll view handles as the reader's own.
final class MessageListAtBottomHostedTests: XCTestCase {
    private final class Timeline: ObservableObject {
        @Published var messages: [FlareMessageData]
        @Published var windowId: String? = "timeline:1"
        @Published var hasNewer = false
        var followInitialSync = false
        var unreadFromId: String?
        var loadNewer: (() -> Void)?
        var proxyScrolling = false
        /// Every answer the list told, in order.
        var told: [Bool] = []
        var visibleTails: [String] = []
        init(_ messages: [FlareMessageData]) { self.messages = messages }
    }

    private struct Host: View {
        @ObservedObject var timeline: Timeline
        let controller: FlareMessageListController
        var body: some View {
            MessageListView(messages: timeline.messages, currentUserId: "me",
                            conversationKind: timeline.followInitialSync ? .group : .single,
                            hasNewer: timeline.hasNewer, followInitialSync: timeline.followInitialSync,
                            onLoadNewer: timeline.loadNewer, windowId: timeline.windowId,
                            onAtBottomChange: { [timeline] in timeline.told.append($0) },
                            onVisibleTail: { [timeline] in timeline.visibleTails.append($0) },
                            conversationId: "c1", unreadFromId: timeline.unreadFromId, controller: controller)
                .environment(\.flareLegacyTimelineScrolling, timeline.proxyScrolling)
        }
    }

    private static let size = NSSize(width: 360, height: 480)
    private static let today = Int64(Date().timeIntervalSince1970 * 1000)

    private static func message(_ index: Int, sender: String = "peer") -> FlareMessageData {
        FlareMessageData(id: "m\(index)", senderId: sender, senderName: sender,
                         content: FlareTextContent("message number \(index)"), sentAtMs: today + Int64(index))
    }

    private struct Hosted {
        let window: NSWindow
        let scroll: NSScrollView
        var distanceToBottom: CGFloat { (scroll.documentView?.frame.height ?? 0) - scroll.contentView.bounds.maxY }
    }

    private static func findScroll(_ view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        for sub in view.subviews { if let scroll = findScroll(sub) { return scroll } }
        return nil
    }

    private static func spin(_ seconds: TimeInterval = 0.4) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    private func host(_ timeline: Timeline, controller: FlareMessageListController = FlareMessageListController(),
                      firstCache: [FlareMessageData]? = nil, size: NSSize = MessageListAtBottomHostedTests.size) throws -> Hosted {
        _ = NSApplication.shared
        let root = Host(timeline: timeline, controller: controller).frame(width: size.width, height: size.height)
        let host = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        host.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        if let firstCache {
            waitFor("Initial empty timeline") { timeline.told == [true] }
            timeline.hasNewer = true
            timeline.messages = firstCache
        }
        Self.spin(0.6)
        let scroll = try XCTUnwrap(Self.findScroll(host), "the timeline scrolls")
        return Hosted(window: window, scroll: scroll)
    }

    /// Scrolls as a wheel or trackpad would: positive towards older messages, negative towards newer.
    private func scroll(_ hosted: Hosted, by points: Int32) {
        for _ in 0..<max(1, abs(points) / 100) {
            guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                                      wheel1: points > 0 ? 100 : -100, wheel2: 0, wheel3: 0).flatMap(NSEvent.init(cgEvent:))
            else { return }
            hosted.scroll.scrollWheel(with: event)
            Self.spin(0.02)
        }
        Self.spin()
    }

    @MainActor
    func testTheFirstLayoutTellsTheBottomOnce() throws {
        let timeline = Timeline((0..<60).map { Self.message($0) })
        let hosted = try host(timeline)
        defer { hosted.window.orderOut(nil) }
        XCTAssertLessThanOrEqual(hosted.distanceToBottom, 2)
        XCTAssertEqual(timeline.told, [true])
    }

    @MainActor
    func testScrollingUpTellsFalseAndComingBackTellsTrue() throws {
        let timeline = Timeline((0..<60).map { Self.message($0) })
        let hosted = try host(timeline)
        defer { hosted.window.orderOut(nil) }
        scroll(hosted, by: 1_200)
        XCTAssertGreaterThan(hosted.distanceToBottom, FlareMessageListPaging.bottomWithin)
        XCTAssertEqual(timeline.told, [true, false])
        scroll(hosted, by: -3_000)
        XCTAssertLessThanOrEqual(hosted.distanceToBottom, 2)
        XCTAssertEqual(timeline.told, [true, false, true])
    }

    @MainActor
    func testMessagesArrivingUnderAReaderAtTheBottomKeepThemThere() throws {
        let timeline = Timeline((0..<60).map { Self.message($0) })
        let hosted = try host(timeline)
        defer { hosted.window.orderOut(nil) }
        timeline.messages.append(Self.message(60))
        Self.spin()
        timeline.messages.append(contentsOf: [Self.message(61), Self.message(62)])
        Self.spin()
        XCTAssertLessThanOrEqual(hosted.distanceToBottom, 2, "the list follows the new messages")
        XCTAssertEqual(timeline.told, [true])
    }

    @MainActor
    func testAWindowReplacedWithoutTheReaderAskingIsNotTheirBottomUntilTheyMoveIt() throws {
        let timeline = Timeline((100..<160).map { Self.message($0) })
        let hosted = try host(timeline)
        defer { hosted.window.orderOut(nil) }
        timeline.messages = (20..<80).map { Self.message($0) }
        timeline.windowId = "timeline:2"
        Self.spin(0.8)
        // The list opened the new window at its newest row; that is not the reader arriving there.
        XCTAssertLessThanOrEqual(hosted.distanceToBottom, 2)
        XCTAssertEqual(timeline.told, [true, false])
        // The reader's own move, towards the newest row they are already at.
        scroll(hosted, by: -200)
        XCTAssertLessThanOrEqual(hosted.distanceToBottom, 2)
        XCTAssertEqual(timeline.told, [true, false, true])
    }

    @MainActor
    func testALocateHoldsTheAnswerEvenAtTheLastRow() throws {
        let timeline = Timeline((0..<60).map { Self.message($0) })
        let controller = FlareMessageListController()
        let hosted = try host(timeline, controller: controller)
        defer { hosted.window.orderOut(nil) }
        XCTAssertTrue(controller.scrollToMessage("m59"))
        Self.spin(0.8)
        XCTAssertEqual(timeline.told, [true, false])
        timeline.messages.append(Self.message(60, sender: "me"))
        Self.spin(0.8)
        XCTAssertEqual(timeline.told, [true, false, true], "a message of the reader's own takes them to the newest row")
    }

    private func waitFor(_ description: String, until settled: () -> Bool) {
        let deadline = Date().addingTimeInterval(3)
        while !settled() && Date() < deadline { Self.spin(0.01) }
        XCTAssertTrue(settled(), description)
    }

    @MainActor
    func testGroupOpeningFollowsEmptyCacheAndRepairsThroughFirstAttachment() throws {
        for proxy in [false, true] {
            let timeline = Timeline([])
            timeline.followInitialSync = true
            timeline.proxyScrolling = proxy
            var requests: [Int] = []
            timeline.loadNewer = { [weak timeline] in requests.append(timeline?.messages.count ?? 0) }
            // The first cache must overflow by more than the auto-fill threshold.
            let hosted = try host(timeline, firstCache: (1...12).map { Self.message($0) },
                                  size: NSSize(width: Self.size.width, height: 320))
            defer { hosted.window.orderOut(nil) }
            XCTAssertLessThanOrEqual(abs(hosted.distanceToBottom), 2)
            XCTAssertGreaterThan(hosted.scroll.contentView.bounds.minY, FlareMessageListPaging.newerWithin)
            for last in [18, 24, 36] {
                let previous = try XCTUnwrap(hosted.scroll.documentView).frame.height
                timeline.hasNewer = last < 24
                timeline.messages = (1...last).map { Self.message($0) }
                waitFor("Expected visible m\(last) at bottom (proxy \(proxy))") {
                    (hosted.scroll.documentView?.frame.height ?? 0) > previous &&
                        abs(hosted.distanceToBottom) <= 2 && timeline.visibleTails.last == "m\(last)"
                }
                XCTAssertLessThanOrEqual(abs(hosted.distanceToBottom), 2, "m\(last), proxy \(proxy)")
                XCTAssertEqual(timeline.told.last, true, "m\(last), proxy \(proxy), \(timeline.told)")
            }
            XCTAssertEqual(requests, [], "synchronization does not page by hand, proxy \(proxy)")
            scroll(hosted, by: 600)
            XCTAssertGreaterThan(hosted.distanceToBottom, FlareMessageListPaging.bottomWithin, "before m37, proxy \(proxy)")
            XCTAssertEqual(timeline.told.last, false, "before m37, proxy \(proxy)")
            let previous = try XCTUnwrap(hosted.scroll.documentView).frame.height
            timeline.messages.append(Self.message(37))
            waitFor("Received m37") { (hosted.scroll.documentView?.frame.height ?? 0) > previous }
            XCTAssertGreaterThan(hosted.distanceToBottom, FlareMessageListPaging.bottomWithin, "after m37, proxy \(proxy)")
            XCTAssertEqual(timeline.told.last, false, "after m37, proxy \(proxy)")
            XCTAssertFalse(timeline.visibleTails.contains("m37"), "A new row below the reader is not visible")
        }
    }

    @MainActor
    func testInitialRepairKeepsTheReaderUnreadOrLocatedRowInPlace() throws {
        enum Reading { case scrolled, unread, located, paged }
        for reading in [Reading.scrolled, .unread, .located, .paged] {
            let timeline = Timeline((1...24).map { Self.message($0) })
            timeline.followInitialSync = true
            timeline.hasNewer = true
            if reading == .unread { timeline.unreadFromId = "m23" }
            var requests = 0
            if reading == .paged { timeline.loadNewer = { requests += 1 } }
            let controller = FlareMessageListController()
            let hosted = try host(timeline, controller: controller)
            defer { hosted.window.orderOut(nil) }
            switch reading {
            case .scrolled:
                scroll(hosted, by: 400)
                XCTAssertGreaterThan(hosted.distanceToBottom, FlareMessageListPaging.bottomWithin)
            case .located:
                XCTAssertTrue(controller.scrollToMessage("m5"))
                waitFor("Target in view") { hosted.distanceToBottom > 300 && timeline.told.last == false }
            case .paged:
                XCTAssertEqual(requests, 0)
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: NSPoint(x: Self.size.width / 2, y: 24),
                        modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: hosted.window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                    hosted.window.sendEvent(event)
                }
                waitFor("Load newer button dispatched") { requests == 1 }
            case .unread:
                XCTAssertEqual(timeline.told.last, true, "The detached bottom belongs to m24")
            }
            let previous = try XCTUnwrap(hosted.scroll.documentView).frame.height
            timeline.hasNewer = false
            timeline.messages = (1...36).map { Self.message($0) }
            waitFor("Reader remains above m36 after \(reading)") {
                (hosted.scroll.documentView?.frame.height ?? 0) > previous &&
                    hosted.distanceToBottom > FlareMessageListPaging.bottomWithin && timeline.told.last == false
            }
            XCTAssertFalse(timeline.visibleTails.contains("m36"), "The old bottom must not confirm m36 after \(reading)")
        }
    }
}
#endif
