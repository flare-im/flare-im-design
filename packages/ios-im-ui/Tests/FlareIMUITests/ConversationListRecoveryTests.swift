import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ConversationListRecoveryTests: XCTestCase {
    private let strings = FlareAppStrings.enUS
    private let retry = FlareStrings.english.retry

    @MainActor
    func testLoadingHidesPlaceholdersFromVoiceOverAndNeverDrawsEmptyActions() throws {
        let tree = try ConversationListContainerView(
            state: .init(status: .loading), retryLabel: retry, onRetry: { XCTFail() },
            placeholder: AnyView(EmptyStateView(title: strings.chatsWelcomeTitle))
        ) { Text(strings.chatsListLabel) }.inspect()
        XCTAssertTrue(try tree.find(SkeletonView.self).accessibilityHidden())
        XCTAssertThrowsError(try tree.find(EmptyStateView.self))
        XCTAssertThrowsError(try tree.find(text: strings.chatsListLabel))
        XCTAssertThrowsError(try tree.find(button: retry))
    }

    @MainActor
    func testRetryInTheFailurePlaceholderIsTheOnlyAvailableAction() throws {
        var requests = 0
        let failure = EmptyStateView(title: strings.chatsLoadFailed, tone: .error,
                                     actions: AnyView(ButtonView(label: retry, size: .lg) { requests += 1 }),
                                     focusTitleOnAppear: true)
        let tree = try ConversationListContainerView(
            state: .init(status: .error, error: strings.chatsLoadFailed), retryLabel: retry,
            onRetry: { XCTFail("a second action is not needed") }, placeholder: AnyView(failure)
        ) { Text(strings.chatsListLabel) }.inspect()
        XCTAssertNoThrow(try tree.find(text: strings.chatsLoadFailed))
        XCTAssertThrowsError(try tree.find(StatusBannerView.self))
        XCTAssertThrowsError(try tree.find(text: strings.chatsListLabel))
        XCTAssertEqual(tree.findAll(ViewType.Button.self).count, 1)
        try tree.find(button: retry).tap()
        XCTAssertEqual(requests, 1)
    }

    @MainActor
    func testARefreshFailureKeepsTheRowsAndOneRetryAboveThem() throws {
        var requests = 0
        let tree = try ConversationListContainerView(
            state: .init(status: .error, value: ["a"], error: strings.chatsUpdateFailed, stale: true),
            retryLabel: retry, onRetry: { requests += 1 },
            placeholder: AnyView(EmptyStateView(title: strings.chatsLoadFailed))
        ) { ConversationListView(items: [.init(id: "a", title: "A")]) }.inspect()
        XCTAssertNoThrow(try tree.find(text: strings.chatsUpdateFailed))
        XCTAssertNoThrow(try tree.find(text: "A"))
        XCTAssertThrowsError(try tree.find(EmptyStateView.self))
        XCTAssertThrowsError(try tree.find(SkeletonView.self))
        try tree.find(button: retry).tap()
        XCTAssertEqual(requests, 1)
    }
}
