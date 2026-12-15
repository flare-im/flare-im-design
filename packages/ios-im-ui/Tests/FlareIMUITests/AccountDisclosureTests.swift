import XCTest
import ViewInspector
@testable import FlareIMUI

final class AccountDisclosureTests: XCTestCase {
    private let display = PluginViewModel(available: true, title: "Wallet", fields: [.init(label: "Balance", value: "123.45")])

    func testX136MaskRevokesBothVisibleAndPendingResults() throws {
        var state = FlareAccountDisclosure()
        let cancelled = try XCTUnwrap(state.begin())
        XCTAssertNil(state.begin())
        state.finish(cancelled, result: nil)
        XCTAssertFalse(state.verifying)
        XCTAssertNil(state.document)
        let pending = try XCTUnwrap(state.begin())
        state.mask()
        let fresh = try XCTUnwrap(state.begin())
        state.finish(pending, result: display)
        XCTAssertNil(state.document)
        XCTAssertTrue(state.verifying)
        state.finish(fresh, result: display)
        XCTAssertEqual(state.document, display)
        XCTAssertNil(state.begin())
        state.mask()
        XCTAssertNil(state.document)
        state.finish(fresh, result: display)
        XCTAssertNil(state.document)
        let denied = try XCTUnwrap(state.begin())
        state.finish(denied, result: .init(available: false, title: "Unavailable"))
        XCTAssertNil(state.document)
    }

    @MainActor
    func testX136RevealIsNotAServiceOrAQuickActionAndNeedsAHost() throws {
        let reveal = PluginViewAction(id: "revealBalance", label: "Verify PIN", target: .init(kind: "operation"))
        let settings = PluginViewAction(id: "settings", label: "Settings", target: .init(kind: "page"))
        let wallet = PluginViewModel(available: true, title: "Wallet", fields: display.fields, actions: [reveal, settings],
            blocks: [.rows(.init(columns: [.init(label: "Amount"), .init(label: "Name")], rows: [
                .init(key: "w1", cells: [.init(text: "123.45"), .init(text: "Cash")])
            ]))],
            presentation: .init(renderer: "account", props: ["layout": "wallet"], actions: ["primary": "revealBalance"]))
        let presentation = FlareAccountPresentation(wallet)
        XCTAssertTrue(presentation.primary.isEmpty)
        XCTAssertTrue(presentation.shortcuts.isEmpty)
        XCTAssertEqual(presentation.services.map(\.id), ["settings"])
        let tree = try FlareAccountView(view: wallet).accountPhoneForm(true).inspect()
        let eye = try tree.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == FlareStrings().accountShowBalance })
        XCTAssertTrue(eye.isDisabled())
        XCTAssertThrowsError(try tree.find(text: "123.45"))
        XCTAssertThrowsError(try tree.find(text: "Verify PIN"))
    }
}
