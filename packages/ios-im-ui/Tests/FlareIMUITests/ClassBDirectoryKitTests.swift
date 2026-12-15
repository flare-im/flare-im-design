import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ClassBDirectoryKitTests: XCTestCase {
    @MainActor
    func testP006P063GroupInfoButtonsDoNotOpenChat() throws {
        let group = GroupSummary(id: "g", name: "Room")
        var actions: [String] = []
        let trailing: (GroupSummary) -> AnyView = { item in
            AnyView(Button("Info") { actions.append("info-\(item.id)") })
        }
        let chat: (GroupSummary) -> Void = { actions.append("chat-\($0.id)") }
        let contacts = ContactListView(items: [], matchingGroups: [group], onSelectGroup: chat, groupTrailing: trailing)
        try contacts.inspect().find(button: "Room").tap()
        try contacts.inspect().find(button: "Info").tap()
        let list = GroupListView(items: [group], onSelect: chat, trailing: trailing)
        try list.inspect().find(button: "Info").tap()
        try list.inspect().find(button: "Room").tap()
        XCTAssertEqual(actions, ["chat-g", "info-g", "info-g", "chat-g"])
    }

    @MainActor
    func testP060HeaderSurvivesAnEmptyGroupDirectory() throws {
        let list = GroupListView(items: [], header: AnyView(Text("Create")), sectionTitle: "Joined")
        XCTAssertNoThrow(try list.inspect().find(text: "Create"))
        XCTAssertNoThrow(try list.inspect().find(text: "Joined"))
        XCTAssertNoThrow(try list.inspect().find(EmptyStateView.self))
    }

    func testP033ProcessedStatusIncludesUnknownAndNoWithdrawal() {
        let strings = FlareStrings()
        XCTAssertEqual(NewFriendRequestsView.outgoingStatus(.pending, strings: strings), strings.newFriendRequestsPending)
        for status in [FlareFriendRequestStatus.accepted, .expired, .rejected, .cancelled, .unknown] {
            XCTAssertEqual(NewFriendRequestsView.outgoingStatus(status, strings: strings), strings.newFriendRequestsProcessed)
        }
    }

    func testP206ReplacingMarkedWordsKeepsThePreviousFilterUntilCommitted() {
        var input = SearchInputState()
        var filter = "previous"
        for draft in ["a", "ab"] {
            input.update(draft, marked: true, committedOnly: true, write: { filter = $0 }, notify: { _ in })
            XCTAssertEqual(filter, "previous")
        }
        input.update("ab", marked: false, committedOnly: true, write: { filter = $0 }, notify: { _ in })
        XCTAssertEqual(filter, "ab")
    }
}
