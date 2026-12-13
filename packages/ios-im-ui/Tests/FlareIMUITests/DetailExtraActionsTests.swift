import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// FR-046: a report action lived outside the kit's detail pages. The host declares it now and the
/// kit draws it in place, reporting the id back.
final class DetailExtraActionsTests: XCTestCase {
    @MainActor
    func testAContactDetailOffersHostActionsInMoreAndReportsTheId() throws {
        var reported: [String] = []
        let view = FlareContactDetail(
            contact: Contact(id: "u1", name: "Ada Chen"),
            extraActions: [
                FlareDetailExtraAction(id: "report", label: FlareStrings().report, danger: true),
                FlareDetailExtraAction(id: "share", label: FlareStrings().myInviteShare),
            ],
            onExtraAction: { reported.append($0) })

        XCTAssertThrowsError(try view.inspect().find(button: FlareStrings().report))
        XCTAssertThrowsError(try view.inspect().find(button: FlareStrings().myInviteShare))
        let menu = try view.inspect().find(ActionMenuView<FlareContactDetail.MoreLabel>.self).actualView()
        let surface = try menu.panel(.openActions).rows.inspect()
        try surface.find(button: FlareStrings().report).tap()
        XCTAssertNoThrow(try surface.find(button: FlareStrings().myInviteShare))
        XCTAssertEqual(reported, ["report"])
    }

    @MainActor
    func testAContactDetailWithoutThemDrawsNone() throws {
        let view = FlareContactDetail(contact: Contact(id: "u1", name: "Ada Chen"))
        XCTAssertThrowsError(try view.inspect().find(button: "举报"))
    }
}
