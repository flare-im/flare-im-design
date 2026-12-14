import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The preview stays bounded and the group heading opens the searchable roster.
final class GroupDetailMembersTests: XCTestCase {
    private let strings = FlareStrings()
    private let members = (1...30).map { Contact(id: "u\($0)", name: $0 == 7 ? "Ann Lee" : "成员\($0)") }

    func testThePreviewHoldsTwentyCellsWithTheAddTileCounted() {
        XCTAssertEqual(FlareGroupDetail.memberPreviewCells, 20)
        XCTAssertEqual(FlareGroupDetail.previewMembers(members, addTile: true).map(\.id), (1...19).map { "u\($0)" },
                       "19 people and the add tile")
        XCTAssertEqual(FlareGroupDetail.previewMembers(members, addTile: false).count, 20)
        XCTAssertEqual(FlareGroupDetail.previewMembers(Array(members.prefix(5)), addTile: true).count, 5)
    }

    func testSearchMatchesNamesInAnyCaseAndBlankShowsEveryone() {
        XCTAssertEqual(FlareGroupDetail.matchingMembers(members, query: "  ann ").map(\.id), ["u7"])
        XCTAssertEqual(FlareGroupDetail.matchingMembers(members, query: "成员1").map(\.id),
                       ["u1", "u10", "u11", "u12", "u13", "u14", "u15", "u16", "u17", "u18", "u19"])
        XCTAssertEqual(FlareGroupDetail.matchingMembers(members, query: " ").count, 30)
        XCTAssertTrue(FlareGroupDetail.matchingMembers(members, query: "nobody").isEmpty)
    }

    func testRemoteMemberSearchResultsReplaceLocalFilteringOnlyWhenSupplied() {
        let remote = [Contact(id: "remote", name: "Remote Ann")]
        XCTAssertEqual(
            FlareGroupDetail.visibleMembers(members, query: "ann", searched: remote, remoteEnabled: true).map(\.id),
            ["remote"]
        )
        XCTAssertEqual(
            FlareGroupDetail.visibleMembers(members, query: "ann", searched: nil, remoteEnabled: true).map(\.id),
            [],
            "while a host-backed query is pending no local fallback rows are displayed"
        )
        XCTAssertEqual(
            FlareGroupDetail.visibleMembers(members, query: "ann", searched: remote, remoteEnabled: false).map(\.id),
            ["u7"]
        )
    }

    func testTheMembersSheetSpeaksTheStringsTable() {
        XCTAssertEqual(strings.groupDetailMembersTitle(30), "群成员（30）")
        XCTAssertEqual(strings.groupDetailSearchMembers, "搜索群成员")
        XCTAssertEqual(strings.groupDetailNoMatchingMembers, "没有匹配的群成员")
    }

    @MainActor
    func testTheGridDrawsOneGroupLabelAndOneLineOfKeys() throws {
        let model = FlareGroupDetailModel(groupId: "g1", name: "Design", memberCount: 30, members: members,
                                          ownerId: "u1", capabilities: FlareGroupCapabilities(canInvite: true))
        let grid = try FlareGroupDetail(model: model).inspect().find(GroupMemberGridView.self)
        let names = grid.findAll(ViewType.Text.self).compactMap { try? $0.string() }
        XCTAssertEqual(names.filter { $0 == model.name }.count, 1)
        XCTAssertFalse(names.contains(strings.memberCount(30)))
        XCTAssertFalse(names.contains(strings.groupMembers))
        XCTAssertTrue(names.contains(strings.addMember))
        // A 375 phone line (339 inside the insets) holds six 55-wide keys: five members and the add key.
        XCTAssertEqual(GroupMemberGridView.shownCount(width: 339, members: 19, showAdd: true), 5)
        XCTAssertEqual(GroupMemberGridView.shownCount(width: 339, members: 19, showAdd: false), 6)
        XCTAssertEqual(GroupMemberGridView.shownCount(width: 339, members: 3, showAdd: true), 3)
        XCTAssertEqual(GroupMemberGridView.shownCount(width: 0, members: 3, showAdd: true), 0)
    }

    @MainActor
    func testRosterOpensFromGroupNameWithoutAnExtraMembersRow() throws {
        let model = FlareGroupDetailModel(groupId: "g1", name: "Design", memberCount: 103,
                                          members: Array(members.prefix(3)), ownerId: "u1")
        let detail = try FlareGroupDetail(model: model).inspect()
        let grid = try detail.find(GroupMemberGridView.self)
        XCTAssertThrowsError(try grid.find(text: strings.memberCount(103)))
        XCTAssertThrowsError(try grid.find(ViewType.Image.self, where: {
            try $0.actualImage().name() == flareIconSymbol("chevron-right")
        }))
        XCTAssertThrowsError(try detail.find(button: strings.groupMembers))
        let row = try grid.find(button: model.name)
        XCTAssertFalse(row.isDisabled())
        try row.tap()
    }
}
