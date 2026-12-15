import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// FlareGroupDetail's host slots and the message button rule (FR-028).
final class GroupDetailSlotsTests: XCTestCase {
    private let copy = FlareGroupDetailLabels().resolve(FlareStrings())
    private let model = FlareGroupDetailModel(groupId: "g1", name: "Design", memberCount: 2,
                                              members: [Contact(id: "me", name: "Me"), Contact(id: "u2", name: "Ann")],
                                              ownerId: "me",
                                              capabilities: FlareGroupCapabilities(canManageInfo: true, canInvite: true))

    private func texts(_ detail: FlareGroupDetail) throws -> [String] {
        try detail.inspect().findAll(ViewType.Text.self).map { try $0.string() }
    }

    @MainActor
    func testSlotsSitAfterTheInfoSectionAndAfterTheButtons() throws {
        let detail = FlareGroupDetail(model: model,
                                      afterInfo: AnyView(Text("READ BAR")), footer: AnyView(Text("REPORT")),
                                      onOpenChat: { _, _ in })
        let order = try texts(detail)
        func index(_ text: String) throws -> Int { try XCTUnwrap(order.firstIndex(of: text), "\(text) is drawn") }
        XCTAssertLessThan(try index(model.name), try index(copy.announcement))
        XCTAssertLessThan(try index(copy.announcement), try index("READ BAR"))
        XCTAssertLessThan(try index("READ BAR"), try index(copy.myNickname))
        XCTAssertLessThan(try index(copy.myNickname), try index(copy.editName))
        XCTAssertLessThan(try index(copy.editName), try index(FlareAppStrings.zhCN.groupDetailNotifyMode))
        XCTAssertLessThan(try index(FlareAppStrings.zhCN.groupDetailNotifyMode), try index(copy.pinGroup))
        XCTAssertEqual(copy.pinGroup, "置顶该群")
        XCTAssertFalse(order.contains(copy.members))
        XCTAssertTrue(try detail.inspect().findAll(FlareSectionTitle.self).isEmpty)
        XCTAssertEqual(try detail.inspect().findAll(FlareSectionBand.self).count, 1, "only leaving has a band")
        // The footer slot follows the management actions in the scrollable content.
        XCTAssertLessThan(try index(copy.leave), try index("REPORT"))
        XCTAssertLessThan(try index("REPORT"), try index(copy.message))
        XCTAssertEqual(order.last, copy.message)
    }

    @MainActor
    func testAnnouncementAlwaysNavigatesAndKeepsTheFullTextForReaders() throws {
        for canEdit in [false, true] {
            for announcement in ["", "First line\nSecond line"] {
                let group = FlareGroupDetailModel(groupId: "g", name: "Team", announcement: announcement,
                                                  capabilities: .init(canManageInfo: canEdit))
                let detail = FlareGroupDetail(model: group)
                let row = try detail.inspect().find(button: copy.announcement)
                let symbols = try row.labelView().findAll(ViewType.Image.self).map { try $0.actualImage().name() }
                XCTAssertEqual(symbols, [flareIconSymbol("announcement"), flareIconSymbol("chevron-right")])
                XCTAssertEqual(detail.announcementText, announcement.isEmpty ? copy.notSet : announcement)
                try row.tap()
            }
        }
    }

    @MainActor
    func testReportRowPrecedesBandedCenteredLeaveAndEachEmitsItsOwnIntent() throws {
        var taps = [String]()
        let report = FlareAppStrings.zhCN.groupDetailReportGroup
        let detail = FlareGroupDetail(model: model, onLeave: { taps.append("leave") },
                                      extraActions: [.init(id: "report", label: report, icon: "report")],
                                      onExtraAction: { taps.append($0) })
        let tree = try detail.inspect()
        XCTAssertEqual(try texts(detail).suffix(2), [report, copy.leave])
        let flag = try tree.find(button: report)
        XCTAssertEqual(try flag.labelView().find(ViewType.Image.self).actualImage().name(), "flag")
        let band = try tree.find(FlareSectionBand.self).color()
        XCTAssertEqual(try band.fixedHeight(), 8)
        XCTAssertEqual(try band.value(), FlareColors.of(.light).bgSecondary)
        let leave = try tree.find(button: copy.leave)
        XCTAssertTrue(try leave.labelView().findAll(ViewType.Image.self).isEmpty)
        let title = try leave.find(text: copy.leave)
        XCTAssertEqual(try title.attributes().foregroundColor(), FlareColors.of(.light).errorText)
        XCTAssertEqual(try title.flexFrame().alignment, .center)
        try flag.tap()
        try leave.tap()
        XCTAssertEqual(taps, ["report", "leave"])
    }

    @MainActor
    func testSlotsKeepThePageInset() throws {
        let detail = FlareGroupDetail(model: model,
                                      afterInfo: AnyView(Text("READ BAR")), footer: AnyView(Text("REPORT")))
        let afterInfo = try detail.inspect().find(ViewType.AnyView.self, where: { try $0.text().string() == "READ BAR" })
        XCTAssertEqual(try afterInfo.padding(), EdgeInsets(top: 0, leading: FlareSizes.controlPadXMd,
                                                            bottom: FlareSizes.spacingSm, trailing: FlareSizes.controlPadXMd))
        let footer = try detail.inspect().find(ViewType.AnyView.self, where: { try $0.text().string() == "REPORT" })
        // Both slots line up with the section cards' edge.
        XCTAssertEqual(try footer.padding(), EdgeInsets(top: 0, leading: FlareSizes.controlPadXMd,
                                                         bottom: 0, trailing: FlareSizes.controlPadXMd))
    }

    @MainActor
    func testNothingIsDrawnWithoutSlots() throws {
        let detail = FlareGroupDetail(model: model, onOpenChat: { _, _ in })
        XCTAssertThrowsError(try detail.inspect().find(ViewType.AnyView.self))
        let order = try texts(detail)
        XCTAssertEqual(Array(order.suffix(2)), [copy.leave, copy.message])
    }

    @MainActor
    func testTheMessageButtonNeedsAnOpenChatHandler() throws {
        XCTAssertThrowsError(try FlareGroupDetail(model: model).inspect().find(button: copy.message),
                             "no handler, no message button")
        XCTAssertNoThrow(try FlareGroupDetail(model: model).inspect().find(button: copy.leave),
                         "leaving keeps its own rule")

        var opened: [([String], String)] = []
        let detail = FlareGroupDetail(model: model, onOpenChat: { ids, name in opened.append((ids, name)) })
        try detail.inspect().find(button: copy.message).tap()
        XCTAssertEqual(opened.map(\.0), [["me", "u2"]])
        XCTAssertEqual(opened.map(\.1), ["Design"])
    }
}
