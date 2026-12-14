import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ScreenHeaderNavigationTests: XCTestCase {
    @MainActor
    func testMixedTitlesRetainOnlySpacesInTheName() {
        func width(_ name: String) -> CGFloat {
            let title = Text.flareTitle(name).font(.system(size: 48, weight: .semibold))
                .environment(\.locale, Locale(identifier: "zh-Hans"))
            #if os(iOS)
            let host = UIHostingController(rootView: title)
            #else
            let host = NSHostingController(rootView: title)
            #endif
            return host.sizeThatFits(in: CGSize(width: 700, height: 150)).width
        }
        XCTAssertEqual(width("群2"), width("群") + width("2"), accuracy: 2)
        XCTAssertLessThan(width("QA 测试群2"), width("QA 测试群 2"))
    }

    @MainActor
    func testPageHeaderBackAndTrailingActionAreKitButtons() throws {
        let labels = FlareStrings()
        var reached: [String] = []
        let page = FlarePageHeader(
            title: labels.settings, back: { reached.append("back") }, backDisabled: false,
            actions: IconButtonView(icon: "refresh", accessibilityLabel: labels.retry) { reached.append("refresh") }
        )
        let title = try page.inspect().find(text: labels.settings)
        XCTAssertEqual(try title.attributes().font().size(), FlareTextRoles.subPageTitleMobile.fontSize)
        XCTAssertEqual(try page.inspect().hStack().flexFrame().minHeight, FlareSizes.headerHeightMobile)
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

    #if os(macOS)
    @MainActor
    func testStackHeaderReturnsOneLevelThroughCompactDrawerAndTypedPages() throws {
        final class Model: ObservableObject {
            @Published var path = [1]
            @Published var drawer = false
            var dismissals = 0
            var back: [Int: () -> Void] = [:]
        }
        struct Host: View {
            @ObservedObject var model: Model
            @State private var sibling = false

            var body: some View {
                NavigationStack(path: $model.path) {
                    Text("Root")
                        .navigationDestination(for: Int.self) { level in
                            if level == 2 {
                                page(level)
                                    .flareDrawer(isPresented: $sibling, compactFallback: .push) { Text("Sibling") }
                                    .flareDrawer(isPresented: $model.drawer, navigable: true, compactFallback: .push,
                                                 onDismiss: { model.dismissals += 1 }) { page(3) }
                            } else {
                                page(level)
                            }
                        }
                }
            }

            func page(_ level: Int) -> some View {
                Text("Body").flareScreenHeader("Page \(level)")
                    .onPreferenceChange(FlareSurfaceHeaderKey.self) { claim in model.back[level] = claim?.back }
            }
        }
        _ = NSApplication.shared
        let model = Model()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 390, height: 740),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: Host(model: model))
        window.orderFront(nil)
        defer { window.close() }
        func waitFor(_ condition: () -> Bool, line: UInt = #line) {
            let deadline = Date().addingTimeInterval(3)
            while !condition(), Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            XCTAssertTrue(condition(), line: line)
        }
        waitFor { model.back[1] != nil }
        model.path.append(2)
        waitFor { model.back[2] != nil }
        model.drawer = true
        waitFor { model.back[3] != nil }
        try XCTUnwrap(model.back[3])()
        waitFor { !model.drawer && model.dismissals == 1 }
        XCTAssertEqual(model.path, [1, 2])
        try XCTUnwrap(model.back[2])()
        waitFor { model.path == [1] }
        try XCTUnwrap(model.back[1])()
        waitFor { model.path.isEmpty }
        XCTAssertEqual(model.dismissals, 1)
    }
    #endif
}
