import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Batch 4 P1 (X23, FR-089): the contact detail offers an intent only when the host handles it, so a host
/// without calls shows no call buttons and a stranger's profile shows no friend-only actions. P6: the Flare ID
/// in the identity only shows the public handle, never the account id.
final class ContactDetailIntentTests: XCTestCase {
    private let s = FlareStrings()
    private let stranger = Contact(id: "u_lin", name: "林夏", presence: .online)
    private let friend = Contact(id: "u_lin", name: "林夏", presence: .online, flareId: "linxia", remark: "设计评审")
    private var copy: FlareContactDetailLabels.Resolved { FlareContactDetailLabels().resolve(s) }

    @MainActor
    private func rowLabels(_ detail: FlareContactDetail) throws -> [String] {
        try detail.inspect().findAll(FlareSettingsRow.self).map { row in
            try row.find(ViewType.Text.self, where: { text in
                [FlareAppStrings.zhCN.contactDetailRemarkAndTags,
                 FlareAppStrings.zhCN.contactsFriendMoments].contains(try text.string())
            }).string()
        }
    }

    @MainActor
    private func hasButton(_ detail: FlareContactDetail, _ label: String) -> Bool {
        (try? detail.inspect().find(button: label)) != nil
    }

    @MainActor
    func testOnlyHandledIntentsAndRowsAreOffered() {
        XCTAssertEqual(FlareContactDetail.intents(message: true, call: false, video: false), [.message])
        XCTAssertEqual(FlareContactDetail.intents(message: true, call: true, video: true), [.message, .call, .video])
        XCTAssertTrue(FlareContactDetail.intents(message: false, call: false, video: false).isEmpty)

        let unhandled = FlareContactDetail(contact: friend)
        XCTAssertTrue(unhandled.rows.isEmpty, "private fields require the host's editor")
        let empty = FlareContactDetail(contact: stranger, onRemarkAndTags: {})
        XCTAssertEqual(empty.rows.map(\.key), ["remarkAndTags"])
        XCTAssertEqual(empty.rows.first?.kind, .navigation)
        XCTAssertEqual(empty.rows.first?.icon, "edit")
        XCTAssertNil(empty.rows.first?.detail, "only a saved remark is shown on the profile")
    }

    @MainActor
    func testStandaloneFriendHeaderHasOneMenuAndReturnsToTheDirectory() throws {
        var backs = 0
        let page = FlareContactDetail(contact: friend, onBack: { backs += 1 },
                                      onRemarkAndTags: {}, onRemove: {})
        let inspected = try page.inspect()
        let header = try inspected.find(ViewType.SafeAreaInset.self)
        XCTAssertNoThrow(try header.find(text: FlareAppStrings.zhCN.contactDetailFriendTitle))
        let controls = header.findAll(ViewType.Button.self)
        XCTAssertEqual(try controls.map { try $0.accessibilityLabel().string() }, [s.back, s.more])
        XCTAssertEqual(inspected.findAll(ActionMenuView<FlareHeaderIconLabel>.self).count, 1)
        try XCTUnwrap(controls.first).tap()
        XCTAssertEqual(backs, 1)
    }

    @MainActor
    func testFriendIdentityReservesThePrototypeLineHeights() throws {
        let detail = FlareContactDetail(contact: friend, onRemarkAndTags: {})
        let inspected = try detail.inspect()
        XCTAssertEqual(try inspected.find(text: friend.name).flexFrame().minHeight, 29)
        XCTAssertEqual(try inspected.find(text: "账号　linxia").flexFrame().minHeight, 23)
        XCTAssertEqual(try inspected.find(text: friend.name).attributes().font().size(), 19)
    }

    @MainActor
    func testAStrangerGetsOnlyTheMessageButtonAndNoFriendOnlyActions() throws {
        let detail = FlareContactDetail(contact: stranger, onMessage: {})
        XCTAssertTrue(hasButton(detail, copy.message))
        XCTAssertFalse(hasButton(detail, copy.voice), "no call UI without a call handler")
        XCTAssertFalse(hasButton(detail, copy.video))
        XCTAssertFalse(hasButton(detail, copy.block), "no danger zone without its handlers")
        XCTAssertFalse(hasButton(detail, copy.remove))
        XCTAssertThrowsError(try detail.inspect().find(text: copy.more))
        XCTAssertEqual(try rowLabels(detail), [], "no rows: no handle, no remark, no description, no star toggle")
        XCTAssertThrowsError(try detail.inspect().find(text: s.contactDetailInfo), "no empty 资料 card")
        XCTAssertThrowsError(try detail.inspect().find(text: "u_lin"), "the account id is never shown")
        XCTAssertThrowsError(try detail.inspect().find(ViewType.Toggle.self), "no star toggle without its handler")

        let nothing = FlareContactDetail(contact: stranger)
        XCTAssertFalse(hasButton(nothing, copy.message), "no action row without any handler")
    }

    @MainActor
    func testAFriendOpensOneRemarkPageAndKeepsTheMoreMenu() throws {
        var events: [String] = []
        let app = FlareAppStrings.zhCN
        let detail = FlareContactDetail(
            contact: friend,
            labels: .init(block: app.contactDetailBlockAction, more: app.contactsFriendMore),
            onMessage: { events.append("message") }, onCall: { events.append("call") },
            onRemarkAndTags: { events.append("remarkAndTags") }, onBlock: { events.append("block") },
            onRemove: { events.append("remove") },
            profileLinks: [.init(key: "moments", label: app.contactsFriendMoments, icon: "moments")],
            extraActions: [.init(id: "report", label: s.report)],
            onExtraAction: { events.append($0) })
        XCTAssertTrue(hasButton(detail, copy.voice))
        XCTAssertFalse(hasButton(detail, copy.video), "only the handled call kinds")
        XCTAssertEqual(try rowLabels(detail), [app.contactDetailRemarkAndTags, app.contactsFriendMoments])

        let rows = try detail.inspect().findAll(FlareSettingsRow.self)
        func chevron(_ row: InspectableView<ViewType.View<FlareSettingsRow>>) -> Bool {
            (try? row.find(ViewType.Image.self, where: { try $0.actualImage().name() == "chevron.right" })) != nil
        }
        XCTAssertNoThrow(try detail.inspect().find(text: "账号　linxia"))
        XCTAssertThrowsError(try detail.inspect().find(text: friend.id))
        XCTAssertTrue(chevron(rows[0]), "the organizer opens from one row")
        XCTAssertNil(detail.rows.first?.detail)
        XCTAssertThrowsError(try rows[0].find(text: "设计评审"))
        XCTAssertThrowsError(try detail.inspect().find(ViewType.Toggle.self))
        XCTAssertThrowsError(try detail.inspect().find(text: s.contactDetailDescription))
        try rows[0].find(ViewType.Button.self).tap()
        try rows[1].find(ViewType.Button.self).tap()
        try detail.inspect().find(button: copy.message).tap()
        let labels = [s.report, app.contactDetailBlockAction, copy.remove]
        for label in labels { XCTAssertThrowsError(try detail.inspect().find(text: label)) }
        let sections = ActionMenuRules.sections(detail.moreItems)
        XCTAssertEqual(sections.map { $0.map(\.label) }, [Array(labels.prefix(1)), Array(labels.suffix(2))])
        XCTAssertEqual(detail.moreItems.map(\.danger), [false, false, true])
        let menu = try detail.inspect().find(ActionMenuView<FlareHeaderIconLabel>.self).actualView()
        let surface = try menu.panel(.openActions).rows.inspect()
        for label in labels { try surface.find(button: label).tap() }
        XCTAssertEqual(events, ["remarkAndTags", "moments", "message", "report", "block", "remove"])

        let removeOnly = FlareContactDetail(contact: friend, onRemove: {})
        XCTAssertFalse(hasButton(removeOnly, copy.remove))
        XCTAssertEqual(removeOnly.moreItems.map(\.label), [copy.remove])
        XCTAssertFalse(hasButton(removeOnly, copy.block), "each danger action needs its own handler")
    }

    @MainActor
    func testProfileLinksMustBeHandledNonDestructiveNavigationRows() throws {
        let links: [FlareSettingsItem] = [
            .init(key: "moments", label: FlareAppStrings.zhCN.contactsFriendMoments, icon: "moments"),
            .init(key: "delete", label: copy.remove, danger: true),
            .init(key: "toggle", label: s.contactDetailStar, kind: .toggle),
        ]
        let unhandled = FlareContactDetail(contact: stranger, profileLinks: links)
        XCTAssertTrue(try rowLabels(unhandled).isEmpty)
        let handled = FlareContactDetail(contact: stranger, profileLinks: links, onExtraAction: { _ in })
        XCTAssertEqual(try rowLabels(handled), [FlareAppStrings.zhCN.contactsFriendMoments])
        XCTAssertThrowsError(try handled.inspect().find(text: copy.more))
    }

    @MainActor
    func testTheProfileCardShowsOnlyAPublicHandleAndHandledActions() throws {
        XCTAssertNil(ProfileCardView.meta(Contact(id: "u_lin", name: "林夏"), flareIdLabel: s.contactDetailFlareId),
                     "no handle and no region: no meta line, and never the account id")
        XCTAssertEqual(ProfileCardView.meta(Contact(id: "u_lin", name: "林夏", flareId: "linxia"), flareIdLabel: s.contactDetailFlareId),
                       "Flare ID · linxia")
        XCTAssertEqual(ProfileCardView.meta(Contact(id: "u_lin", name: "林夏", flareId: "linxia", region: "杭州"), flareIdLabel: s.contactDetailFlareId),
                       "Flare ID · linxia · 杭州")
        XCTAssertEqual(ProfileCardView.meta(Contact(id: "u_lin", name: "林夏", region: "杭州"), flareIdLabel: s.contactDetailFlareId), "杭州")

        let bare = ProfileCardView(user: Contact(id: "u_lin", name: "林夏"))
        XCTAssertTrue(try bare.inspect().findAll(ViewType.Button.self).isEmpty, "no handlers, no action keys")
        XCTAssertThrowsError(try bare.inspect().find(text: "Flare ID · u_lin"))
        var events: [String] = []
        let card = ProfileCardView(user: Contact(id: "u_lin", name: "林夏"), onMessage: { events.append("message") },
                                   onVideo: { events.append("video") })
        XCTAssertThrowsError(try card.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.copy.voice }))
        let video = try card.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.copy.video })
        XCTAssertGreaterThanOrEqual(try video.labelView().flexFrame().minHeight, FlareSizes.touchTargetMin)
        try video.tap()
        try card.inspect().find(button: s.sendMessage).tap()
        XCTAssertEqual(events, ["video", "message"])
    }

    @MainActor
    func testAProfileWithoutAnEditorDoesNotExposePrivateFields() throws {
        let detail = FlareContactDetail(contact: friend)
        XCTAssertTrue(try detail.inspect().findAll(FlareSettingsRow.self).isEmpty)
        XCTAssertThrowsError(try detail.inspect().find(text: "设计评审"))
    }
}
