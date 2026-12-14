import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The contact picker: tab names, the user's own row, search, the empty state, a single pick handing one entry to the
/// host, and the order a multiple pick keeps.
final class ContactPickerTests: XCTestCase {
    private let s = FlareStrings()
    private let ada = FlareContactPickerEntry(userId: "u-ada", name: "Ada", subtitle: "Design")
    private let me = FlareContactPickerEntry(userId: "u-me", name: "Hugo", isSelf: true)
    private let bob = FlareContactPickerEntry(userId: "u-bob", name: "Bob", subtitle: "Ops")

    private var groups: [FlareContactPickerGroup] {
        [FlareContactPickerGroup(id: FlareContactPickerGroup.friends, entries: [ada, bob]),
         FlareContactPickerGroup(id: FlareContactPickerGroup.groupMembers, entries: [me, ada])]
    }

    func testTabsTakeTheKitsNamesForTheKnownGroups() {
        XCTAssertEqual(groups.map { $0.resolvedLabel(s) }, [s.contactPickerFriends, s.contactPickerGroupMembers])
        XCTAssertEqual(groups.map { $0.resolvedLabel(.english) }, ["Friends", "Group members"])
        XCTAssertEqual(FlareContactPickerGroup(id: "team", label: "Team", entries: []).resolvedLabel(s), "Team")
        XCTAssertEqual(FlareContactPickerGroup(id: "team", entries: []).resolvedLabel(s), "team")
    }

    func testTheUsersOwnRowIsMarked() {
        XCTAssertEqual(ContactPickerView.displayName(me, s), "Hugo（我）")
        XCTAssertEqual(ContactPickerView.displayName(me, .english), "Hugo (me)")
        XCTAssertEqual(ContactPickerView.displayName(ada, s), "Ada")
    }

    func testSearchMatchesNamesAndSubtitlesIgnoringCase() {
        let all = [ada, me, bob]
        XCTAssertEqual(ContactPickerView.filter(all, query: "  ").map(\.userId), ["u-ada", "u-me", "u-bob"])
        XCTAssertEqual(ContactPickerView.filter(all, query: "ADA").map(\.userId), ["u-ada"])
        XCTAssertEqual(ContactPickerView.filter(all, query: "ops").map(\.userId), ["u-bob"])
        XCTAssertTrue(ContactPickerView.filter(all, query: "zz").isEmpty)
    }

    func testAMultiplePickKeepsItsOrderAndEachPersonOnce() {
        var ids: [String] = []
        ids = ContactPickerView.toggled(ids, "u-bob")
        ids = ContactPickerView.toggled(ids, "u-ada")
        ids = ContactPickerView.toggled(ids, "u-me")
        ids = ContactPickerView.toggled(ids, "u-bob")
        XCTAssertEqual(ids, ["u-ada", "u-me"])
        XCTAssertEqual(ContactPickerView.pickedEntries(ids, in: groups), [ada, me],
                       "an entry in two groups is handed over once")
    }

    @MainActor
    func testASinglePickHandsTheRowToTheHost() throws {
        var picked: [[FlareContactPickerEntry]] = []
        let view = try ContactPickerView(groups: groups, onSelect: { picked.append($0) }).inspect()
        try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: "Bob")) != nil }).tap()
        XCTAssertEqual(picked, [[bob]])
        XCTAssertNoThrow(try view.find(text: s.contactPickerTitle))
        XCTAssertNoThrow(try view.find(FilterTabsView.self), "two groups: tabs")
        XCTAssertNoThrow(try view.find(SearchBarView.self))
        XCTAssertThrowsError(try view.find(text: s.confirm), "one person: no confirm key")
    }

    @MainActor
    func testOneGroupHasNoTabsAndTheEmptyStateSaysSo() throws {
        let one = try ContactPickerView(groups: [FlareContactPickerGroup(id: FlareContactPickerGroup.friends, entries: [])],
                                        searchable: false, title: "Share a card").inspect()
        XCTAssertThrowsError(try one.find(FilterTabsView.self))
        XCTAssertThrowsError(try one.find(SearchBarView.self))
        XCTAssertNoThrow(try one.find(text: s.contactPickerEmpty))
        XCTAssertNoThrow(try one.find(text: "Share a card"))
    }

    @MainActor
    func testMultiplePickerShowsItsLimitAndKeepsAFullListFromSelectingMore() throws {
        XCTAssertEqual(ContactPickerView.confirmLabel("Confirm", count: 0, limit: 11), "Confirm")
        XCTAssertEqual(ContactPickerView.confirmLabel("Confirm", count: 2, limit: 11), "Confirm (2/11)")
        XCTAssertEqual(ContactPickerView.confirmLabel("Confirm", count: 2, limit: nil), "Confirm (2)")
        let sheet = ContactPickerView(groups: groups, multiple: true, maxSelected: 0)
        let bob = try sheet.inspect().find(ViewType.Button.self, where: { (try? $0.labelView().find(text: "Bob")) != nil })
        XCTAssertTrue(bob.isDisabled())
    }

    @MainActor
    func testMultipleRowsAreCheckboxesWithAConfirmKey() throws {
        var cancelled = 0
        let view = try ContactPickerView(groups: groups, multiple: true, onCancel: { cancelled += 1 }).inspect()
        let confirm = try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.confirm)) != nil })
        XCTAssertTrue(confirm.isDisabled(), "nothing picked yet")
        XCTAssertNoThrow(try view.find(CheckboxView.self))
        try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.cancel)) != nil }).tap()
        XCTAssertEqual(cancelled, 1)
    }

    // MARK: Sending

    func testOnlyTheTappedRowSpinsAndOnlyWhileTheHostSends() {
        XCTAssertTrue(ContactPickerView.isPending("u-bob", pending: "u-bob", sending: true, multiple: false))
        XCTAssertFalse(ContactPickerView.isPending("u-ada", pending: "u-bob", sending: true, multiple: false))
        XCTAssertFalse(ContactPickerView.isPending("u-bob", pending: "u-bob", sending: false, multiple: false),
                       "cleared: the row is forgotten")
        XCTAssertFalse(ContactPickerView.isPending("u-bob", pending: "u-bob", sending: true, multiple: true),
                       "multiple mode spins the confirm key instead")
        XCTAssertFalse(ContactPickerView.isPending("u-bob", pending: nil, sending: true, multiple: false))
    }

    @MainActor
    func testWhileSendingTheRowsTakeNoTapAndCancelStaysWithTheHost() throws {
        var picked: [[FlareContactPickerEntry]] = []
        var cancelled = 0
        let view = try ContactPickerView(groups: groups, sending: true, onSelect: { picked.append($0) },
                                         onCancel: { cancelled += 1 }).inspect()
        let row = try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: "Bob")) != nil })
        XCTAssertTrue(row.isDisabled())
        XCTAssertThrowsError(try row.tap())
        XCTAssertEqual(picked, [])
        try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.cancel)) != nil }).tap()
        XCTAssertEqual(cancelled, 1)

        let idle = try ContactPickerView(groups: groups, onSelect: { picked.append($0) }).inspect()
        let again = try idle.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: "Bob")) != nil })
        XCTAssertFalse(again.isDisabled())
        try again.tap()
        XCTAssertEqual(picked, [[bob]])
    }

    @MainActor
    func testWhileSendingSeveralTheConfirmKeySpins() throws {
        let view = try ContactPickerView(groups: groups, multiple: true, sending: true).inspect()
        let confirm = try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.confirm)) != nil })
        XCTAssertTrue(confirm.isDisabled())
        XCTAssertNoThrow(try confirm.labelView().find(ViewType.ProgressView.self), "the confirm key spins")
        let rowToggle = try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: "Ada")) != nil })
        XCTAssertTrue(rowToggle.isDisabled())
    }
    @MainActor
    func testRemoteLoadingDoesNotShowAnEmptyGroupOrStaleSelectableRows() throws {
        let view = try ContactPickerView(groups: groups, loading: true, onSearch: { _ in }).inspect()
        XCTAssertNoThrow(try view.find(ViewType.ProgressView.self))
        XCTAssertNoThrow(try view.find(text: s.loading))
        XCTAssertThrowsError(try view.find(text: s.contactPickerEmpty))
        XCTAssertThrowsError(try view.find(ContactItemView.self))
        XCTAssertNoThrow(try view.find(SearchBarView.self), "a new query can replace a pending one")
    }

    @MainActor
    func testRemoteFailureShowsItsRetryInsteadOfAnEmptyOrStaleList() throws {
        var retried = 0
        let view = try ContactPickerView(groups: groups, error: "Members unavailable", onSearch: { _ in },
                                         onRetry: { retried += 1 }).inspect()
        XCTAssertNoThrow(try view.find(text: "Members unavailable"))
        XCTAssertThrowsError(try view.find(text: s.contactPickerEmpty))
        XCTAssertThrowsError(try view.find(ContactItemView.self))
        try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.retry)) != nil }).tap()
        XCTAssertEqual(retried, 1)
    }

}
