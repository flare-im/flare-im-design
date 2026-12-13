import Foundation
import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ConversationSearchTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testOrderedFiltersAndElapsedRanges() {
        let s = FlareAppStrings.enUS
        let options = FlareConversationSearch(anchor: now, strings: s, kit: .english)
        XCTAssertEqual(options.filterOrder, ["all", "text", "media", "image", "video", "audio", "file"])
        XCTAssertEqual(options.filterOrder.compactMap { options.filters[$0] }, [
            s.chatSearchFilterAll, s.chatSearchFilterText, s.chatSearchFilterMedia,
            s.chatSearchFilterImage, s.chatSearchFilterVideo, s.chatSearchFilterAudio, s.chatSearchFilterFile
        ])
        let end: Int64 = 1_800_000_000_000
        XCTAssertEqual(options.ranges.map(\.id), ["all", "week", "month"])
        XCTAssertEqual(options.ranges.map(\.label), [
            FlareStrings.english.searchDateRangeFilterUnlimited, s.chatSearchRangeWeek, s.chatSearchRangeMonth
        ])
        XCTAssertEqual(options.ranges.map(\.fromTime), [nil, end - 604_800_000, end - 2_592_000_000])
        XCTAssertEqual(options.ranges.map(\.toTime), [nil, end, end])
    }

    func testReopeningReanchorsTheRangeButKeepsTheLastAnswer() {
        let initial = FlareConversationSearch(anchor: now, strings: .enUS, kit: .english)
        let later = FlareConversationSearch(anchor: now.addingTimeInterval(3600), strings: .enUS, kit: .english)
        let group = SearchResultGroup(kind: .message, label: "messages",
                                      items: [.init(id: "m1", kind: .message, title: "Bo")])
        for (prior, next) in zip(initial.ranges, later.ranges) {
            let criteria = FlareSearchCriteria(query: "x", filterId: "text",
                                               fromTime: prior.fromTime, toTime: prior.toTime)
            let answer = later.restoring(.init(criteria: criteria, state: .success, groups: [group]))
            XCTAssertEqual(answer.criteria, .init(query: "x", filterId: "text",
                                                  fromTime: next.fromTime, toTime: next.toTime))
            XCTAssertEqual(answer.groups.first?.items.first?.id, "m1")
            XCTAssertEqual(answer.state, .success)
        }
    }

    @MainActor
    func testACustomPageBackActionDoesNotDuplicateTheCancelButton() throws {
        let panel = SearchPanelView(snapshot: .init(criteria: .init(query: "", filterId: "all"), state: .idle),
                                    filters: [:], onSearch: { _ in }, showsCancel: false, onCancel: {})
        XCTAssertThrowsError(try panel.inspect().find(text: FlareStrings().cancel))
        let modal = SearchPanelView(snapshot: .init(criteria: .init(query: "", filterId: "all"), state: .idle),
                                    filters: [:], onSearch: { _ in }, onCancel: {})
        XCTAssertNoThrow(try modal.inspect().find(text: FlareStrings().cancel))
    }

    @MainActor
    func testTypeOnlyAndRangeOnlyShowResultsAndRetryWithUnchangedCriteria() throws {
        let options = FlareConversationSearch(anchor: now, strings: .enUS, kit: .english)
        let group = SearchResultGroup(kind: .message, label: "messages",
                                      items: [.init(id: "m1", kind: .message, title: "Bo")])
        let strings = FlareStrings()
        for criteria in [FlareSearchCriteria(query: "", filterId: "media"),
                         FlareSearchCriteria(query: "", filterId: "all", fromTime: 1, toTime: 2)] {
            var retries: [FlareSearchCriteria] = []
            func panel(_ state: FlareSearchState) -> SearchPanelView {
                SearchPanelView(snapshot: .init(criteria: criteria, state: state, groups: [group], error: "error"),
                                filters: options.filters, onSearch: { retries.append($0) },
                                timeRanges: options.ranges, filterOrder: options.filterOrder)
            }
            XCTAssertNoThrow(try panel(.success).inspect().find(text: "Bo"))
            XCTAssertNoThrow(try panel(.loading).inspect().find(text: "Bo"))
            try panel(.failure).inspect().find(button: strings.retry).tap()
            XCTAssertEqual(retries, [criteria])
        }
    }
}
