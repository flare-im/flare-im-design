import XCTest
@testable import FlareIMUI

final class FeedbackDismissalTests: XCTestCase {
    @MainActor
    func testLeavingTheAccountClearsAllFeedbackAndCancelsTheWaiters() async throws {
        let feedback = FlareFeedback(announce: { _ in })
        let text = FlareStrings.english.retry
        feedback.toast(text, actionLabel: text, action: { XCTFail() }, duration: .zero)
        let id = try XCTUnwrap(feedback.toasts.first?.id)
        let confirm = Task { await feedback.confirm(.init(title: text, description: text, action: { XCTFail() })) }
        let prompt = Task { await feedback.prompt(.init(title: text, initialValue: text)) }
        for _ in 0..<1_000 where feedback.promptRequest == nil || feedback.confirmRequest == nil { await Task.yield() }
        XCTAssertNotNil(feedback.promptRequest)
        XCTAssertNotNil(feedback.confirmRequest)
        feedback.dismissAll()
        XCTAssertTrue(feedback.toasts.isEmpty)
        XCTAssertFalse(feedback.blocksDesktopShortcuts)
        feedback.runToastAction(id)
        let answer = await confirm.value
        let value = await prompt.value
        XCTAssertFalse(answer)
        XCTAssertNil(value)
    }

    @MainActor
    func testCancellingTheOwnerOnlyClosesItsOwnConfirmation() async {
        let feedback = FlareFeedback(announce: { _ in })
        let text = FlareStrings.english.retry
        let confirmation = Task { await feedback.confirm(.init(title: text, description: text)) }
        let prompt = Task { await feedback.prompt(.init(title: text)) }
        for _ in 0..<1_000 where feedback.confirmRequest == nil || feedback.promptRequest == nil { await Task.yield() }
        XCTAssertNotNil(feedback.confirmRequest)
        confirmation.cancel()
        for _ in 0..<1_000 where feedback.confirmRequest != nil { await Task.yield() }
        XCTAssertNil(feedback.confirmRequest)
        XCTAssertNotNil(feedback.promptRequest)
        feedback.dismissAll()
        let result = await confirmation.value
        XCTAssertFalse(result)
        _ = await prompt.value
    }

    @MainActor
    func testAnOldConfirmationCanNeitherResurfaceNorCloseANewRequest() async throws {
        let feedback = FlareFeedback(announce: { _ in })
        for fail in [true, false] {
            let title = FlareStrings.english.retry
            var replacement: Task<Bool, Never>?
            let first = Task {
                await feedback.confirm(.init(title: title, description: title) {
                    feedback.dismissAll()
                    replacement = Task { await feedback.confirm(.init(title: title, description: "")) }
                    for _ in 0..<1_000 where feedback.confirmRequest == nil { await Task.yield() }
                    if fail { throw CancellationError() }
                })
            }
            for _ in 0..<1_000 where feedback.confirmRequest == nil { await Task.yield() }
            let oldID = try XCTUnwrap(feedback.confirmRequest?.id)
            await feedback.accept()
            let oldResult = await first.value
            XCTAssertFalse(oldResult)
            XCTAssertNotEqual(try XCTUnwrap(feedback.confirmRequest?.id), oldID)
            XCTAssertNil(feedback.confirmRequest?.error)
            await feedback.accept()
            let next = try XCTUnwrap(replacement)
            let newResult = await next.value
            XCTAssertTrue(newResult)
        }
    }
}
