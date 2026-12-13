import XCTest
@testable import FlareIMUI

final class ConversationBatchToolbarTests: XCTestCase {
    private let caps = ConversationBatchCapabilities(markRead: true, mute: true, delete: true)

    func testAvailableActionsFollowCapabilitiesInCanonicalOrder() {
        XCTAssertEqual(batchActionsAvailable(["a", "b"], caps, false), [.markRead, .mute, .delete])
        XCTAssertEqual(batchActionsAvailable(["a"], ConversationBatchCapabilities(archive: true, delete: true), false), [.archive, .delete])
    }

    func testAvailableActionsEmptyWhenIdleBusyUncapableOrOverLimit() {
        XCTAssertEqual(batchActionsAvailable([], caps, false), [])
        XCTAssertEqual(batchActionsAvailable(["a"], caps, true), [])
        XCTAssertEqual(batchActionsAvailable(["a"], ConversationBatchCapabilities(), false), [])
        XCTAssertEqual(batchActionsAvailable(["a"], nil, false), [])
        XCTAssertEqual(batchActionsAvailable(["a", "b", "c"], caps, false, 2), [])
        XCTAssertEqual(batchActionsAvailable(["a", "b"], caps, false, 2).count, 3)
        XCTAssertEqual(batchActionsAvailable(["a", "b", "c"], caps, false, 0).count, 3)
        XCTAssertTrue(batchSelectionExceeded(3, 2))
        XCTAssertFalse(batchSelectionExceeded(2, 2))
        XCTAssertFalse(batchSelectionExceeded(3, nil))
    }

    func testSummaryKeepsSuccessesAndDeduplicatesRetryIds() {
        let result = ConversationBatchResult(succeeded: ["a", "b"], failed: [
            ConversationBatchFailure(id: "d", title: "设计群", reason: "无权限"),
            ConversationBatchFailure(id: "d", title: "设计群", reason: "再次失败"),
            ConversationBatchFailure(id: "", title: "未知", reason: "无 ID"),
            ConversationBatchFailure(id: "e", title: "客服", reason: "网络中断"),
        ])
        XCTAssertEqual(summarizeBatchResult(result), ConversationBatchSummary(succeededCount: 2, failedCount: 4, retryIds: ["d", "e"]))
        XCTAssertEqual(summarizeBatchResult(nil), ConversationBatchSummary(succeededCount: 0, failedCount: 0, retryIds: []))
    }

    func testLocalizedSelectionLimitAndResultLabels() {
        let toolbar = ConversationBatchToolbarView(selectedIds: ["a", "b"], capabilities: caps)
        let summary = ConversationBatchSummary(succeededCount: 3, failedCount: 2, retryIds: [])
        let zh = FlareStrings()
        XCTAssertEqual(toolbar.selectionLimitLabel(1, strings: zh, locale: Locale(identifier: "zh-Hans")), "最多可选 1 项")
        let chinese = toolbar.resultLabels(summary, strings: zh)
        XCTAssertEqual(chinese.succeeded, "成功 3 项")
        XCTAssertEqual(chinese.failed, "2 项失败")

        let en = Locale(identifier: "en-US")
        XCTAssertEqual(toolbar.selectionLimitLabel(1, strings: .english, locale: en), "Select up to 1 item")
        XCTAssertEqual(toolbar.selectionLimitLabel(50, strings: .english, locale: en), "Select up to 50 items")
        let english = toolbar.resultLabels(summary, strings: .english)
        XCTAssertEqual(english.succeeded, "3 succeeded")
        XCTAssertEqual(english.failed, "2 failed")
    }

    func testHostBatchTemplatesUseTheComponentPlaceholder() {
        let toolbar = ConversationBatchToolbarView(selectedIds: ["a", "b"], capabilities: caps,
                                                   succeededSummaryText: "OK {n}", failedSummaryText: "Error {n}",
                                                   maxSelectionText: "Limit {n}")
        let summary = ConversationBatchSummary(succeededCount: 3, failedCount: 2, retryIds: [])
        let labels = toolbar.resultLabels(summary, strings: .english)
        XCTAssertEqual(labels.succeeded, "OK 3")
        XCTAssertEqual(labels.failed, "Error 2")
        XCTAssertEqual(toolbar.selectionLimitLabel(1, strings: .english, locale: Locale(identifier: "en")), "Limit 1")
    }

    func testViewConstructsWithAllStates() {
        let result = ConversationBatchResult(succeeded: ["a"], failed: [ConversationBatchFailure(id: "b", title: "b", reason: "r")])
        _ = ConversationBatchToolbarView(selectedIds: [], capabilities: caps).body
        _ = ConversationBatchToolbarView(selectedIds: ["a", "b"], capabilities: caps, busy: true, result: result, maxSelection: 1,
                                         onAction: { _, _ in }, onRetryFailed: { _ in }, onClearSelection: {}, onDismissResult: {}).body
    }
}
