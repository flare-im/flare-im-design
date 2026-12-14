import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class PeopleParityKitTests: XCTestCase {
    private let strings = FlareStrings()
    private let copy = FlareGroupDetailLabels().resolve(FlareStrings())

    @MainActor
    func testGroupRemarkIsIndependentOfNicknameAndRequiresReadableSettings() throws {
        for remark in [nil, "", "Private name"] as [String?] {
            let model = FlareGroupDetailModel(groupId: "g", name: "Team", myNickname: "Sam", myRemarkName: remark)
            let detail = FlareGroupDetail(model: model, submitEdit: { _, _ in })
            let items = detail.settingsSections(model).flatMap(\.items)
            XCTAssertEqual(items.first { $0.key == "myNickname" }?.detail, "Sam")
            let row = items.first { $0.key == "myRemarkName" }
            guard let remark else { XCTAssertNil(row); continue }
            let visible = try XCTUnwrap(row)
            XCTAssertEqual(visible.label, strings.groupDetailMyRemarkName)
            XCTAssertEqual(visible.detail, remark.isEmpty ? copy.notSet : remark)
            XCTAssertNotEqual(visible.label, copy.myNickname)
            XCTAssertEqual(visible.kind, .navigation)
        }
    }

    @MainActor
    func testInviteSheetCopiesOnlyCodeAndDrawsTheGroupQRWhenEncodingSucceeds() throws {
        let model = FlareGroupDetailModel(groupId: "g", name: "Team")
        for url in [nil, "https://example.test/g/ABC"] as [String?] {
            let detail = FlareGroupDetail(model: model, inviteCode: "ABC", inviteUrl: url)
            let sheet = try detail.inviteLinkSheet.inspect()
            let controls = try sheet.findAll(InviteCodeCopyView.self).map { try $0.actualView() }
            XCTAssertEqual(controls.map(\.code), ["ABC"])
            XCTAssertNotNil(controls.first?.onCopied)
            XCTAssertEqual(try sheet.findAll(QRCardView.self).count, url == nil ? 0 : 1)
            XCTAssertNoThrow(try sheet.find(text: copy.inviteLinkHint))
            XCTAssertThrowsError(try sheet.find(text: strings.scanToAddMe))
        }
        let empty = try FlareGroupDetail(model: model).inviteLinkSheet.inspect()
        XCTAssertNoThrow(try empty.find(text: copy.cannotGenerate))
        XCTAssertThrowsError(try empty.find(InviteCodeCopyView.self))
    }

    @MainActor
    func testFailedCodeOffersRetryAndNeverExportsStaleData() throws {
        var retried = false
        let card = try QRCardView(name: "Sam", qrPayload: "stale", phase: "failed",
                                  onRefresh: { retried = true }, onSave: { XCTFail() }, onShare: { XCTFail() }).inspect()
        try card.find(button: strings.retry).tap()
        XCTAssertTrue(retried)
        XCTAssertThrowsError(try card.find(text: strings.myInviteShare))
        XCTAssertThrowsError(try card.find(text: strings.messageActionSave))
    }

    @MainActor
    func testProfileRetryReplacesOnlyIdentityInBothLayouts() throws {
        for layout in [FlareProfilePanelLayout.page, .sidebar] {
            var retried = false
            let retry = EmptyStateView(title: "Failed", actionText: strings.retry, onAction: { retried = true })
            let panel = try ProfilePanelView(user: .init(id: "id", name: "Sam"), identity: AnyView(retry),
                                             onEdit: { XCTFail() }, onQr: { XCTFail() }, layout: layout).inspect()
            XCTAssertThrowsError(try panel.find(text: "Sam"))
            XCTAssertNoThrow(try panel.find(text: strings.settings))
            try panel.find(button: strings.retry).tap()
            XCTAssertTrue(retried)
        }
    }
}
