import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

@MainActor
final class MePageViewTests: XCTestCase {
    func testOnlyMultipleServicesExposeTheDirectoryAndAllActionsWork() throws {
        let items = [
            FlareMeMenuItem(kind: .plugin, id: "one", title: "Notes"),
            FlareMeMenuItem(kind: .plugin, id: "two", title: "Calendar", upgrade: .init())
        ]
        var opened: [String] = []
        let strings = FlareAppStrings.zhCN
        func section(_ items: [FlareMeMenuItem]) throws -> MeServicesView {
            let services = try XCTUnwrap(flareMePage(.init(items: items)).services)
            return MeServicesView(services: services, onSelect: { opened.append($0.key) },
                                  onAll: { opened.append("all") }, onManage: { opened.append("manage") })
        }
        let one = try section([items[0]]).inspect()
        XCTAssertThrowsError(try one.find(text: strings.meServicesHeading))
        XCTAssertThrowsError(try one.find(text: strings.meAllServices))
        try one.find(button: "Notes").tap()
        try one.find(IconButtonView.self).find(ViewType.Button.self).tap()
        let two = try section(items).inspect()
        XCTAssertNoThrow(try two.find(text: strings.meServicesHeading))
        XCTAssertNoThrow(try two.find(text: strings.meAllServices))
        XCTAssertNoThrow(try two.find(text: FlareStrings().pluginUpgradeBadge))
        for button in two.findAll(ViewType.Button.self) { try button.tap() }
        XCTAssertEqual(opened, ["one", "manage", "all", "one", "two"])
    }

    func testAccessibilitySizesStackAndTheSmallestWideWindowKeepsBothPanes() {
        XCTAssertFalse(MeServicesView.stacks(.large))
        XCTAssertTrue(MeServicesView.stacks(.xxxLarge))
        XCTAssertTrue(MeServicesView.stacks(.accessibility1))
        let width = FlareSizes.navigationRailMinWidth
        XCTAssertEqual(resolveApplicationResponsiveMode(width: width.nextDown), .mobile)
        XCTAssertEqual(resolveApplicationResponsiveMode(width: width), .tablet)
        let region = width - FlareSizes.navigationRailWidth
        XCTAssertEqual(WorkspaceDetailView.primaryWidth(available: region), region / 2)
        XCTAssertEqual(WorkspaceDetailView.primaryWidth(available: FlareSizes.appShellCompactMinWidth),
                       FlareSizes.primaryPaneDefaultWidth)
    }

    func testClearingKeptDraftRestoresBothFieldsWithoutRemountingTheEditor() {
        let user = UserProfile(id: "internal", name: "Lin", signature: "Hi")
        var draft: FlareProfileDraft?
        let editor = ProfileEditorView(user: user, draft: .init(get: { draft }, set: { draft = $0 }))
        editor.fields.name.wrappedValue = "Lou"
        editor.fields.signature.wrappedValue = ""
        XCTAssertEqual(draft, FlareProfileDraft(name: "Lou", signature: ""))
        draft = nil
        XCTAssertEqual(editor.fields.wrappedValue, FlareProfileDraft(name: "Lin", signature: "Hi"))
    }
}
