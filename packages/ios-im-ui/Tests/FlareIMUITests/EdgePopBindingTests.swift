import SwiftUI
import XCTest
@testable import FlareIMUI

final class EdgePopBindingTests: XCTestCase {
    private final class SystemDelegate: NSObject, FlarePopDelegate {}

    @MainActor
    private func pan() -> FlarePopRecognizer {
        #if os(iOS)
        UIPanGestureRecognizer()
        #else
        NSPanGestureRecognizer()
        #endif
    }

    @MainActor
    func testHiddenBarRefreshReenablesOnlyEdgeAndRestoresOriginalSettings() {
        let system = SystemDelegate()
        let edge = pan(), content = pan()
        edge.delegate = system
        edge.isEnabled = false
        var enabled = true
        let page = FlareEdgePopBinding { enabled }
        page.install(edge: edge, content: content)
        XCTAssertTrue(edge.delegate === page)
        XCTAssertTrue(edge.isEnabled)
        XCTAssertFalse(content.isEnabled)
        XCTAssertTrue(page.gestureRecognizerShouldBegin(edge))
        XCTAssertFalse(page.gestureRecognizerShouldBegin(content))

        edge.isEnabled = false
        content.isEnabled = true
        enabled = false
        page.install(edge: edge, content: content)
        XCTAssertTrue(edge.isEnabled)
        XCTAssertFalse(content.isEnabled)
        XCTAssertFalse(page.gestureRecognizerShouldBegin(edge))
        page.releaseGesture()
        XCTAssertTrue(edge.delegate === system)
        XCTAssertFalse(edge.isEnabled)
        XCTAssertTrue(content.isEnabled)
    }

    @MainActor
    func testToolbarDelegateResetDoesNotBecomeTheNewBaseline() {
        let system = SystemDelegate()
        let edge = pan(), content = pan()
        edge.delegate = system
        edge.isEnabled = false
        let page = FlareEdgePopBinding { true }
        page.install(edge: edge, content: content)
        edge.delegate = system
        page.install(edge: edge, content: content)
        XCTAssertTrue(edge.delegate === page)
        XCTAssertTrue(edge.isEnabled)
        XCTAssertFalse(content.isEnabled)
        page.releaseGesture()
        XCTAssertTrue(edge.delegate === system)
        XCTAssertFalse(edge.isEnabled)
        XCTAssertTrue(content.isEnabled)
    }

    @MainActor
    func testDelayedDisappearanceCannotTakeTheGestureBackFromANewPage() {
        let system = SystemDelegate()
        let edge = pan()
        edge.delegate = system
        edge.isEnabled = false
        let chat = FlareEdgePopBinding { true }
        let detail = FlareEdgePopBinding { true }
        chat.install(edge: edge, content: nil)
        detail.install(edge: edge, content: nil)
        chat.releaseGesture()
        XCTAssertTrue(edge.delegate === detail)
        XCTAssertFalse(chat.gestureRecognizerShouldBegin(edge))
        XCTAssertTrue(detail.gestureRecognizerShouldBegin(edge))
        detail.releaseGesture()
        XCTAssertTrue(edge.delegate === system)
        XCTAssertFalse(edge.isEnabled)
    }

    #if os(iOS)
    @MainActor
    func testHiddenBarPushesUseTheNavigationControllersOwnEdgeGesture() throws {
        final class Model: ObservableObject {
            @Published var path = [1]
            @Published var detail: String?
            @Published var saving = false
        }
        struct Host: View {
            @ObservedObject var model: Model
            var body: some View {
                NavigationStack(path: $model.path) {
                    Text("Root").flareStackPage()
                        .navigationDestination(for: Int.self) { _ in
                            ScrollView { Text("Chat") }
                                .flareStackPage()
                                .flareNavigationDestination(item: $model.detail) { title in
                                    Text(title).flareScreenHeader(title, backDisabled: model.saving)
                                }
                        }
                }
            }
        }

        let model = Model()
        let host = UIHostingController(rootView: Host(model: model))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 740))
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }
        waitFor { self.stack(in: host)?.interactivePopGestureRecognizer?.delegate is FlareEdgePopBinding }
        let stack = try XCTUnwrap(stack(in: host))
        let edge = try XCTUnwrap(stack.interactivePopGestureRecognizer)
        let chat = try XCTUnwrap(edge.delegate as? FlareEdgePopBinding)
        XCTAssertTrue(stack.isNavigationBarHidden)
        XCTAssertTrue(edge.isEnabled)
        XCTAssertTrue(chat.gestureRecognizerShouldBegin(edge))
        XCTAssertTrue(chat.gestureRecognizer(edge, shouldBeRequiredToFailBy: UIScrollView().panGestureRecognizer))
        if #available(iOS 26, *) { XCTAssertNotEqual(stack.interactiveContentPopGestureRecognizer?.isEnabled, true) }

        model.detail = "Details"
        waitFor { edge.delegate is FlareEdgePopBinding && edge.delegate !== chat }
        let detail = try XCTUnwrap(edge.delegate as? FlareEdgePopBinding)
        XCTAssertTrue(detail.gestureRecognizerShouldBegin(edge))
        XCTAssertEqual(model.detail, "Details", "Beginning an interactive pop must leave the route intact")
        edge.isEnabled = false
        model.saving = true
        waitFor { edge.isEnabled && !detail.gestureRecognizerShouldBegin(edge) }
        model.saving = false
        waitFor { detail.gestureRecognizerShouldBegin(edge) }
        model.detail = nil
        waitFor { stack.viewControllers.count == 2 && edge.delegate is FlareEdgePopBinding && edge.delegate !== detail }
        XCTAssertEqual(model.path, [1])
        model.path = []
        waitFor { stack.viewControllers.count == 1 && !(edge.delegate is FlareEdgePopBinding) }
    }

    @MainActor
    private func stack(in controller: UIViewController) -> UINavigationController? {
        if let stack = controller as? UINavigationController { return stack }
        return controller.children.compactMap { stack(in: $0) }.first
    }

    @MainActor
    private func waitFor(_ ready: () -> Bool, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(3)
        while !ready(), Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertTrue(ready(), line: line)
    }
    #endif
}
