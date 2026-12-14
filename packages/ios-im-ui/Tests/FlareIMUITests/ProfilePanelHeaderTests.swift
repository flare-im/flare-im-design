import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Identity and QR are separately named controls on the profile surface.
final class ProfilePanelHeaderTests: XCTestCase {
    private let s = FlareStrings()
    private let colors = FlareColors.of(.light, brand: .violet)
    private let user = UserProfile(id: "u_lin", name: "林夏", signature: "产品设计", flareId: "lin")

    @MainActor
    private func button(_ view: some View, _ name: String) throws -> InspectableView<ViewType.Button> {
        try view.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == name })
    }

    func testTheEditLabelComesFromTheStringsTable() {
        XCTAssertEqual(s.profilePanelEditProfile("林夏"), "林夏，编辑资料")
        XCTAssertEqual(FlareStrings { copy in
            copy.profilePanelEditProfile = { "\($0), edit profile" }
        }.profilePanelEditProfile("Lin"), "Lin, edit profile")
    }

    @MainActor
    func testTheIdentityRowAndTheQrKeyAreSeparateNamedControls() throws {
        var events: [String] = []
        let panel = ProfilePanelView(user: user, onEdit: { events.append("edit") }, onQr: { events.append("qr") })
        XCTAssertEqual(ProfilePanelView.avatarSize, FlareSizes.componentMeIdentityAvatarSize)
        let identity = try button(panel, "林夏，编辑资料")
        XCTAssertTrue(try identity.labelView().findAll(ViewType.Button.self).isEmpty, "the QR key is not nested inside the identity row")
        let identityText = try identity.labelView().find(ViewType.VStack.self, where: { (try? $0.find(text: "林夏")) != nil })
        XCTAssertNoThrow(try identityText.find(text: "产品设计"), "the name and signature share one text column")
        XCTAssertThrowsError(try identity.labelView().find(ViewType.Image.self, where: { try $0.actualImage().name() == "chevron.right" }))
        XCTAssertGreaterThanOrEqual(try identity.labelView().flexFrame().minHeight, FlareSizes.touchTargetMin)

        let qr = try button(panel, FlareAppStrings.zhCN.meMyQrCode)
        XCTAssertGreaterThanOrEqual(try qr.labelView().flexFrame().minWidth, FlareSizes.touchTargetMin)
        XCTAssertGreaterThanOrEqual(try qr.labelView().flexFrame().minHeight, FlareSizes.touchTargetMin)
        let wide = ProfilePanelView(user: user, onQr: {}, layout: .sidebar)
        let desktopQr = try button(wide, FlareAppStrings.zhCN.meMyQrCode).labelView().flexFrame()
        XCTAssertEqual(desktopQr.minWidth, 38)
        XCTAssertEqual(desktopQr.minHeight, 36)
        try qr.tap()
        try identity.tap()
        XCTAssertEqual(events, ["qr", "edit"])
    }

    @MainActor
    func testSignaturePlaceholderIsOnlyUsedForAnEmptyPhoneBio() throws {
        for copy in [FlareAppStrings.zhCN, .enUS] {
            let placeholder = copy.meSignaturePlaceholder
            for empty in [nil, "", "   "] as [String?] {
                let person = UserProfile(id: "1", name: "Lin", signature: empty)
                let panel = ProfilePanelView(user: person, signaturePlaceholder: placeholder)
                XCTAssertEqual(try panel.inspect().find(text: placeholder).attributes().foregroundColor(), colors.textTertiary)
                let sidebar = ProfilePanelView(user: person, signaturePlaceholder: placeholder, layout: .sidebar)
                XCTAssertThrowsError(try sidebar.inspect().find(text: placeholder))
            }
            let actual = try ProfilePanelView(user: user, signaturePlaceholder: placeholder).inspect()
            XCTAssertNoThrow(try actual.find(text: "产品设计"))
            XCTAssertThrowsError(try actual.find(text: placeholder))
        }
    }

    @MainActor
    func testTheIdentityUsesTheListTextColoursNotTheBrandBubbleColours() throws {
        let panel = ProfilePanelView(user: user, onEdit: {}, onQr: {})
        let view = try panel.inspect()
        XCTAssertEqual(try view.find(text: "林夏").attributes().foregroundColor(), colors.textPrimary)
        XCTAssertEqual(try view.find(text: "产品设计").attributes().foregroundColor(), colors.textSecondary)
        // Vue `.flare-profile__id`: the secondary text colour.
        XCTAssertEqual(try view.find(text: "Flare ID · lin").attributes().foregroundColor(), colors.textSecondary)
        XCTAssertNotEqual(colors.textPrimary, colors.messageOutgoingForeground)
        let sidebar = try ProfilePanelView(user: user, layout: .sidebar).inspect()
        XCTAssertThrowsError(try sidebar.find(AvatarView.self))
        XCTAssertThrowsError(try sidebar.find(text: "产品设计"))
        XCTAssertNoThrow(try sidebar.find(text: "Flare ID · lin"))
    }

    @MainActor
    func testWithoutHandlersTheIdentityIsContentAndThereIsNoQrKey() throws {
        let panel = ProfilePanelView(user: user)
        XCTAssertThrowsError(try button(panel, "林夏，编辑资料"), "no editor, no control")
        XCTAssertThrowsError(try button(panel, FlareAppStrings.zhCN.meMyQrCode), "no QR handler, no QR key")
        func chevrons(_ view: ProfilePanelView) throws -> Int {
            try view.inspect().findAll(ViewType.Image.self, where: { try $0.actualImage().name() == "chevron.right" }).count
        }
        XCTAssertEqual(try chevrons(panel), ProfilePanelView.entries(for: s).count)
        XCTAssertEqual(try chevrons(ProfilePanelView(user: user, onEdit: {})), try chevrons(panel))
        XCTAssertNoThrow(try panel.inspect().find(text: "林夏"))
    }
}
