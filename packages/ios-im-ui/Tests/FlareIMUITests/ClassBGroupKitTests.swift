import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ClassBGroupKitTests: XCTestCase {
    @MainActor
    func testP076IndependentPagesAndRetry() async {
        let vm = GroupRosterViewModel(.init(members: [.init(id: "1", name: "One")], nextCursor: "members"))
        vm.more()
        await vm.fetch { term, cursor in
            XCTAssertEqual(term, "")
            XCTAssertEqual(cursor, "members")
            return .init(members: [.init(id: "1", name: "Latest"), .init(id: "2", name: "Two")], nextCursor: "more")
        }
        vm.update(" Ada ", remote: true)
        await vm.fetch { term, cursor in
            XCTAssertEqual(term, "Ada")
            XCTAssertEqual(cursor, "")
            return .init(members: [.init(id: "3", name: "Ada")], nextCursor: "search")
        }
        vm.more()
        await vm.fetch { _, cursor in
            XCTAssertEqual(cursor, "search")
            throw CancellationError()
        }
        XCTAssertTrue(vm.failed)
        XCTAssertEqual(vm.search.members.map(\.id), ["3"])
        vm.more()
        await vm.fetch { _, cursor in .init(members: [.init(id: "4", name: "Ada 2")], nextCursor: cursor) }
        XCTAssertEqual(vm.search.members.map(\.id), ["3", "4"])
        XCTAssertTrue(vm.cursor.isEmpty)
        vm.update("", remote: true)
        XCTAssertEqual(vm.roster.members.map(\.name), ["Latest", "Two"])
        XCTAssertEqual(vm.cursor, "more")
    }

    @MainActor
    func testP108CountsOnlyPanelDoesNotMountAnInviterReader() throws {
        for granted in [false, true] {
            let view = MyInvitePanelView(code: "", maxDepthShown: 0, showProfiles: granted,
                                         onLoadInviter: { .none })
            XCTAssertEqual(try view.inspect().findAll(InviteInviterView.self).count, granted ? 1 : 0)
        }
    }

    @MainActor
    func testP194NotificationDetailUsesAllThreeModes() throws {
        for mode in FlareGroupNotifyMode.allCases {
            let model = FlareGroupDetailModel(groupId: "g", name: "G", notifyMode: mode, savingNotifyMode: true)
            let detail = FlareGroupDetail(model: model, onSetNotifyMode: { _ in })
            let row = try XCTUnwrap(detail.settingsSections(model).flatMap(\.items).first { $0.key == "notifyMode" })
            XCTAssertEqual(row.kind, .navigation)
            XCTAssertEqual(row.detail, mode.label(.zhCN))
            XCTAssertTrue(row.disabled)
        }
    }
}
