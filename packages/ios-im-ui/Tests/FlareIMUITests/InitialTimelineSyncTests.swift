import XCTest
@testable import FlareIMUI

final class InitialTimelineSyncTests: XCTestCase {
    private func page(_ last: Int, detached: Bool, window: String = "team", follow: Bool = true) -> TimelinePagingRows {
        let rows = (0..<last).map { TimelineFollow.Row(id: "m\($0)", own: false) }
        return TimelinePagingRows(rows: rows, detached: detached, windowId: window, followInitialSync: follow)
    }

    func testInitialRepairConsumesOnlyTheFirstAttachmentEvenIfItsRowsAreUnchanged() {
        let first = page(12, detached: true)
        var paging = TimelinePaging(awaitingInitialLatest: true)
        var follow = TimelineFollow()
        paging.appeared(first)
        let cached = first.rows.map(\.id)
        XCTAssertEqual(paging.rowsChanged(from: cached, to: page(12, detached: false), follow: &follow), .latest)
        XCTAssertFalse(paging.awaitingInitialLatest)
        XCTAssertFalse(paging.detachedSinceRows)
        XCTAssertEqual(paging.rowsChanged(from: cached, to: page(24, detached: false), follow: &follow), .latest)
        let attached = page(24, detached: false).rows.map(\.id)
        XCTAssertEqual(paging.rowsChanged(from: attached, to: page(24, detached: true), follow: &follow), .keep)
        XCTAssertEqual(paging.rowsChanged(from: attached, to: page(36, detached: false), follow: &follow), .newerPage)
    }

    func testReaderLocateUnreadAndIntentChangeKeepTheHistoryWindow() {
        let first = page(12, detached: true)
        let initial = first.rows.map(\.id)
        let cancellations: [(inout TimelinePaging) -> Void] = [
            { $0.readerMoved() },
            { $0.located("m4") },
            { $0.appeared(self.page(12, detached: true, follow: false)) }
        ]
        for cancel in cancellations {
            var follow = TimelineFollow()
            var paging = TimelinePaging(awaitingInitialLatest: true)
            paging.appeared(first)
            cancel(&paging)
            XCTAssertFalse(paging.awaitingInitialLatest)
            XCTAssertEqual(paging.rowsChanged(from: initial, to: page(24, detached: false), follow: &follow), .newerPage)
        }
        var follow = TimelineFollow()
        var paging = TimelinePaging(awaitingInitialLatest: true)
        paging.appeared(first)
        let unread = page(24, detached: false, follow: false)
        XCTAssertEqual(paging.rowsChanged(from: initial, to: unread, follow: &follow), .newerPage)
        XCTAssertFalse(paging.awaitingInitialLatest)
    }

    func testAReplacementWindowNeverInheritsTheOldOpeningIntent() {
        let first = page(12, detached: true)
        var follow = TimelineFollow()
        var paging = TimelinePaging(awaitingInitialLatest: true)
        paging.appeared(first)
        let replacement = page(12, detached: true, window: "search")
        XCTAssertEqual(paging.rowsChanged(from: first.rows.map(\.id), to: replacement, follow: &follow), .latest)
        XCTAssertEqual(paging.bottomStep, .replaced)
        XCTAssertFalse(paging.awaitingInitialLatest)
        XCTAssertFalse(paging.mayAsk)
        let more = page(24, detached: false, window: "search")
        XCTAssertEqual(paging.rowsChanged(from: replacement.rows.map(\.id), to: more, follow: &follow), .newerPage)
    }
}
