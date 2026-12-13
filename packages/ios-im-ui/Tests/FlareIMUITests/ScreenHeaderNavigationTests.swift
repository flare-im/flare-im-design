import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ScreenHeaderNavigationTests: XCTestCase {
    @MainActor
    func testPageHeaderBackAndTrailingActionAreKitButtons() throws {
        let labels = FlareStrings()
        var reached: [String] = []
        let page = FlarePageHeader(
            title: labels.settings, back: { reached.append("back") }, backDisabled: false,
            actions: IconButtonView(icon: "refresh", accessibilityLabel: labels.retry) { reached.append("refresh") }
        )
        XCTAssertTrue(String(reflecting: type(of: page.body)).contains("ScreenHeaderView<"))
        XCTAssertNoThrow(try page.inspect().find(text: labels.settings))
        let buttons = try page.inspect().findAll(ViewType.Button.self)
        XCTAssertEqual(try buttons.map { try $0.accessibilityLabel().string() }, [labels.back, labels.retry])
        for button in buttons { try button.tap() }
        XCTAssertEqual(reached, ["back", "refresh"])
    }

    @MainActor
    func testRootAndSavingEditorDoNotOfferAnActiveReturn() throws {
        let root = FlarePageHeader(title: "Root", back: nil, backDisabled: false, actions: EmptyView())
        XCTAssertTrue(try root.inspect().findAll(ViewType.Button.self).isEmpty)
        let editor = FlarePageHeader(title: "Edit", back: { XCTFail("Saving") }, backDisabled: true, actions: EmptyView())
        XCTAssertTrue(try editor.inspect().find(ViewType.Button.self).isDisabled())
    }

    @MainActor
    func testEdgePopLeavesOnePageOrDelegatesToTheEditorExactlyOnce() {
        var decisions = 0
        let request = { decisions += 1 }
        XCTAssertFalse(FlareEdgeBack.begin(depth: 1, disabled: false, feedback: nil, inLayer: false, intercept: request))
        XCTAssertFalse(FlareEdgeBack.begin(depth: 2, disabled: true, feedback: nil, inLayer: false, intercept: request))
        XCTAssertEqual(decisions, 0)
        XCTAssertTrue(FlareEdgeBack.begin(depth: 2, disabled: false, feedback: nil, inLayer: false, intercept: nil))
        XCTAssertFalse(FlareEdgeBack.begin(depth: 2, disabled: false, feedback: nil, inLayer: false, intercept: request))
        XCTAssertEqual(decisions, 1, "an unsaved draft requests confirmation before any system pop")
    }

    @MainActor
    func testSheetBlocksTheStackUnderItAndTheDrawerOwningItsOwnStack() {
        let feedback = FlareFeedback()
        let drawer = UUID()
        let sheet = UUID()
        func allowsPop(inLayer: Bool) -> Bool {
            FlareEdgeBack.begin(depth: 2, disabled: false, feedback: feedback, inLayer: inLayer, intercept: nil)
        }
        feedback.layerPresented(drawer, kind: .drawer)
        XCTAssertFalse(allowsPop(inLayer: false))
        XCTAssertTrue(allowsPop(inLayer: true))
        feedback.layerPresented(sheet, kind: .sheet)
        XCTAssertFalse(allowsPop(inLayer: true))
        feedback.layerDismissed(sheet)
        XCTAssertTrue(allowsPop(inLayer: true))
        feedback.layerClosing(drawer)
        XCTAssertFalse(allowsPop(inLayer: true))
        feedback.layerDismissed(drawer)
        XCTAssertTrue(allowsPop(inLayer: false))
    }

    func testFocusReturnsToTheSourceOnceAndOnlyAfterReturningFromAChild() {
        var restored: [String] = []
        var page = FlarePageFocus()
        page.appeared(depth: 1)
        page.disappearing(nextDepth: 2) { { restored.append("source") } }
        XCTAssertTrue(restored.isEmpty)
        page.appeared(depth: 1)
        page.appeared(depth: 1)
        XCTAssertEqual(restored, ["source"])
        page.disappearing(nextDepth: 1) { XCTFail("No push"); return nil }
        page.appeared(depth: 1)
        page.disappearing(nextDepth: 2) { { restored.append("stale") } }
        page.appeared(depth: 3)
        XCTAssertEqual(restored, ["source"])
    }
}
