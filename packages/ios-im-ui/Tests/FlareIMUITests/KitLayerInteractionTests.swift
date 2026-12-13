import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class KitLayerInteractionTests: XCTestCase {
    @MainActor
    func testGeneralSheetReusesMessagePanelAndRespectsTheLock() throws {
        var closes = 0
        for allowed in [false, true] {
            let frame = FlareBottomSheetFrame(title: FlareStrings().more, titleHidden: false, size: .fitted,
                                              fill: false, maxHeight: nil, dismissible: allowed,
                                              onDismiss: { closes += 1 }) { Text("body") }
            let panel = try frame.inspect()
            XCTAssertNoThrow(try panel.find(ViewType.ScrollView.self).find(text: "body"))
            let scrim = try panel.find(FlareOverlayScrim.self).actualView()
            let escape = try panel.find(FlareOverlayEscapeKey.self).actualView()
            XCTAssertEqual(escape.escape, allowed ? .close : .none)
            XCTAssertEqual(scrim.onTap != nil, allowed)
            scrim.onTap?()
            escape.perform()
            XCTAssertEqual(closes, allowed ? 2 : 0)
        }
    }

    @MainActor
    func testFilledPanelHandsScrollingToBody() throws {
        let panel = MessageSheetOverlay(fill: true, onDismiss: {}) { Text("body") }
        let tree = try panel.inspect()
        XCTAssertNoThrow(try tree.find(text: "body"))
        XCTAssertThrowsError(try tree.find(ViewType.ScrollView.self))
    }

    @MainActor
    func testConfirmDefaultsAndCancelFirstOnPhoneAndWideScreen() throws {
        var heights: [CGFloat] = []
        for compact in [true, false] {
            var events: [Bool] = []
            let strings = FlareStrings()
            let view = DangerConfirmView(title: strings.more, description: "", target: "",
                                         onConfirm: { events.append(true) }, onCancel: { events.append(false) })
                .environment(\.flareModalSheetBody, !compact)
            let tree = try view.inspect()
            let buttons = tree.findAll(ButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            try buttons[0].find(button: strings.cancel).tap()
            try buttons[1].find(button: strings.confirm).tap()
            XCTAssertEqual(events, [false, true])
            #if os(macOS)
            // ViewInspector evaluates detached bodies with the default environment.
            // Measure mounted layouts at the same width to isolate the axis change.
            let host = NSHostingView(rootView: view.frame(width: 390).fixedSize(horizontal: false, vertical: true))
            heights.append(host.fittingSize.height)
            #endif
        }
        #if os(macOS)
        XCTAssertGreaterThanOrEqual(heights[0] - heights[1], FlareSizes.touchTargetMin)
        #endif
    }

    @MainActor
    func testNotificationAndConversationSwitchesAreKitDrawn() throws {
        let details = ConversationDetailsView(conversation: .init(id: "c", title: "T", kind: .group),
                                              onMute: { _ in }, onPin: { _ in })
        let rows = NotificationPreferencesView(items: [
            .init(id: "a", title: "A", detail: "", value: true, enabled: true)
        ], permission: .available, permissionText: "", onChange: { _, _ in })
        let toggles = try details.inspect().findAll(ViewType.Toggle.self) + rows.inspect().findAll(ViewType.Toggle.self)
        XCTAssertEqual(toggles.count, 3)
        for toggle in toggles {
            let style = try XCTUnwrap(try toggle.toggleStyle() as? FlareSwitchStyle)
            XCTAssertTrue(style.fillsRow)
        }
    }

    #if os(macOS)
    private final class Model: ObservableObject {
        @Published var open = false
        @Published var nested = false
        @Published var busy = false
        @Published var active = true
        @Published var title = "before"
        var measured: CGFloat = .zero
        var lastTitle = ""
        var ended = 0
        var nestedEnded = 0
        var nestedAppeared = false
        var blocked = false
        var dismiss: (() -> Void)?
        weak var trigger: NSView?
    }

    private final class Trigger: NSView {
        override var acceptsFirstResponder: Bool { true }
    }

    private struct FocusProbe: NSViewRepresentable {
        let model: Model
        func makeNSView(context: Context) -> NSView {
            let view = Trigger()
            model.trigger = view
            return view
        }
        func updateNSView(_ nsView: NSView, context: Context) { model.blocked = !context.environment.isEnabled }
    }

    private struct Panel: View {
        let model: Model
        let title: String
        @Environment(\.flareLayerDismiss) var dismiss

        var body: some View {
            GeometryReader { proxy in
                Text(title)
                    .onAppear {
                        model.measured = proxy.size.width
                        model.lastTitle = title
                        model.dismiss = dismiss
                    }
                    .task(id: title) { model.lastTitle = title }
            }
            .frame(height: FlareSizes.touchTarget)
        }
    }

    private struct Host: View {
        @ObservedObject var model: Model
        let feedback: FlareFeedback

        var body: some View {
            NavigationStack {
                ScrollView {
                    FocusProbe(model: model)
                        .frame(width: FlareSizes.touchTarget, height: FlareSizes.touchTarget)
                        .flareBottomSheet(isPresented: $model.open, presentation: .sheet,
                                          onDismiss: { model.ended += 1 }) {
                            Panel(model: model, title: model.title)
                                .flareLayerDismissDisabled(model.busy)
                                .flareBottomSheet(isPresented: $model.nested, presentation: .sheet,
                                                  onDismiss: { model.nestedEnded += 1 }) {
                                    Text("nested").onAppear { model.nestedAppeared = true }
                                }
                        }
                }
            }
            .environment(\.flareDestinationActive, model.active)
            .flareFeedbackHost(feedback)
        }
    }

    private final class Window: NSWindow {
        override var canBecomeKey: Bool { true }
    }

    @MainActor
    private func mount(_ view: some View, width: CGFloat = 390) -> NSWindow {
        _ = NSApplication.shared
        let rect = NSRect(x: 0, y: 0, width: width, height: 800)
        let window = Window(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view.frame(width: rect.width, height: rect.height))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        window.makeKeyAndOrderFront(nil)
        return window
    }

    @MainActor
    private func waitFor(_ condition: () -> Bool, line: UInt = #line) {
        let end = Date().addingTimeInterval(2)
        while !condition() && Date() < end {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertTrue(condition(), line: line)
    }

    @MainActor
    private func escape(_ window: NSWindow) throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
        if !window.performKeyEquivalent(with: event) { window.sendEvent(event) }
    }

    @MainActor
    func testSmallScrollTriggerOpensLiveSheetAndReturnsFocusAfterEscape() throws {
        let feedback = FlareFeedback(announce: { _ in })
        let model = Model()
        let window = mount(Host(model: model, feedback: feedback))
        defer { window.close() }
        waitFor { model.trigger?.window === window }
        let trigger = try XCTUnwrap(model.trigger)
        XCTAssertTrue(window.makeFirstResponder(trigger))
        XCTAssertTrue(window.firstResponder === trigger)
        model.open = true
        waitFor { model.measured > FlareSizes.touchTarget }
        XCTAssertEqual(model.measured, window.contentView?.bounds.width)
        XCTAssertTrue(window.sheets.isEmpty)
        XCTAssertEqual(feedback.layers.map(\.kind), [.sheet])
        model.title = "after"
        waitFor { model.lastTitle == "after" }
        window.makeFirstResponder(nil)
        try escape(window)
        waitFor { model.ended == 1 && window.firstResponder === trigger }
        XCTAssertEqual(model.ended, 1)
        XCTAssertFalse(model.open)
        XCTAssertTrue(feedback.layers.isEmpty)
    }

    @MainActor
    func testConfirmationEscapeCancelsAndRestoresTheTrigger() throws {
        let feedback = FlareFeedback(announce: { _ in })
        let model = Model()
        let window = mount(Host(model: model, feedback: feedback))
        defer { window.close() }
        waitFor { model.trigger?.window === window }
        let trigger = try XCTUnwrap(model.trigger)
        XCTAssertTrue(window.makeFirstResponder(trigger))
        var answer: Bool?
        Task { @MainActor in
            answer = await feedback.confirm(.init(title: "title", description: "details"))
        }
        waitFor { feedback.confirmRequest != nil && model.blocked }
        // Wait for the next presentation turn before the Escape key is delivered.
        DispatchQueue.main.async {
            window.makeFirstResponder(nil)
            do { try self.escape(window) } catch { XCTFail(String(describing: error)) }
        }
        waitFor { answer == false && window.firstResponder === trigger }
        XCTAssertFalse(feedback.blocksDesktopShortcuts)
        XCTAssertTrue(window.sheets.isEmpty)
    }

    private struct Ask: View {
        @Environment(\.flareFeedback) private var feedback
        let model: Model
        let appear: (FlareFeedback?) -> Void
        var body: some View {
            FocusProbe(model: model).frame(height: FlareSizes.touchTarget).onAppear { appear(feedback) }
        }
    }

    @MainActor
    func testLocalQuestionCancelsOrConfirmsWithoutClosingPhoneOrWideForm() throws {
        for width: CGFloat in [390, 1024] {
            let root = FlareFeedback(announce: { _ in })
            let model = Model()
            var local: FlareFeedback?
            var closed = false
            var result: Bool?
            let window = mount(Color.clear
                .flareBottomSheet(isPresented: .constant(true), onDismiss: { closed = true }) {
                    Ask(model: model) { local = $0 }.flareLayerFeedback()
                }
                .flareFeedbackHost(root), width: width)
            defer { window.close() }
            waitFor { local != nil }
            let feedback = try XCTUnwrap(local)
            XCTAssertFalse(feedback === root)
            XCTAssertEqual(root.confirmPresenter, .waiting)
            Task { @MainActor in result = await feedback.confirm(.init(title: "title", description: "")) }
            waitFor { feedback.confirmRequest != nil }
            waitFor { model.blocked }
            try escape(window)
            waitFor { result == false }
            XCTAssertFalse(closed)
            XCTAssertEqual(root.layers.count, 1)
            result = nil
            Task { @MainActor in result = await feedback.confirm(.init(title: "title", description: "")) }
            waitFor { feedback.confirmRequest != nil }
            Task { @MainActor in await feedback.accept() }
            waitFor { result == true }
            XCTAssertFalse(closed)
            XCTAssertEqual(root.layers.count, 1)
        }
    }

    @MainActor
    func testVideoEscapeClosesOnlyTheKitPreviewAndRestoresFocus() throws {
        let feedback = FlareFeedback(announce: { _ in })
        let model = Model()
        let session = FlareMediaSession()
        let window = mount(FocusProbe(model: model)
            .flareMediaDefaults(session)
            .flareImagePreviewHost()
            .flareFeedbackHost(feedback))
        defer { window.close() }
        let trigger = try XCTUnwrap(model.trigger)
        XCTAssertTrue(window.makeFirstResponder(trigger))
        session.viewer.presentation = .init(.video(url: "", poster: nil))
        waitFor { feedback.layers.count == 1 }
        XCTAssertTrue(window.sheets.isEmpty)
        window.makeFirstResponder(nil)
        try escape(window)
        waitFor { session.viewer.presentation == nil && window.firstResponder === trigger }
        XCTAssertTrue(feedback.layers.isEmpty)
    }

    @MainActor
    func testForwardedPreviewEscapesBeforeItsDrawer() throws {
        let feedback = FlareFeedback(announce: { _ in })
        let model = Model()
        let session = FlareMediaSession()
        var drawer = true
        let presented = Binding(get: { drawer }, set: { drawer = $0 })
        let window = mount(Color.clear
            .flareDrawer(isPresented: presented, title: "record") {
                FocusProbe(model: model).flareMediaDefaults(session)
            }
            .flareImagePreviewHost()
            .flareFeedbackHost(feedback))
        defer { window.close() }
        waitFor { model.trigger?.window === window }
        session.viewer.presentation = .init(.image(url: "", alt: nil))
        waitFor { feedback.layers.count == 2 && model.blocked }
        try escape(window)
        waitFor { session.viewer.presentation == nil && feedback.layers.count == 1 }
        XCTAssertTrue(drawer)
        XCTAssertFalse(model.blocked)
        try escape(window)
        waitFor { !drawer }
    }

    @MainActor
    func testInactiveTabKeepsItsFormButDoesNotCoverTheDestination() throws {
        let feedback = FlareFeedback(announce: { _ in })
        let model = Model()
        let window = mount(Host(model: model, feedback: feedback))
        defer { window.close() }
        model.open = true
        waitFor { model.dismiss != nil && model.blocked }
        model.active = false
        waitFor { !model.blocked && !feedback.blocksDesktopShortcuts }
        XCTAssertTrue(model.open)
        XCTAssertEqual(model.ended, 0)
        model.active = true
        waitFor { model.blocked && feedback.layers.count == 1 }
        try escape(window)
        waitFor { model.ended == 1 && !model.open }
    }

    @MainActor
    func testNestedSheetEscapesOneLevelThenProgrammaticCloseRunsOnce() throws {
        let feedback = FlareFeedback(announce: { _ in })
        let model = Model()
        let window = mount(Host(model: model, feedback: feedback))
        defer { window.close() }
        model.open = true
        waitFor { model.dismiss != nil }
        model.nested = true
        waitFor { feedback.layers.count == 2 && model.nestedAppeared }
        try escape(window)
        waitFor { model.nestedEnded == 1 }
        XCTAssertTrue(model.open)
        XCTAssertEqual(model.ended, 0)
        XCTAssertEqual(feedback.layers.count, 1)
        try XCTUnwrap(model.dismiss)()
        waitFor { model.ended == 1 }
        XCTAssertTrue(feedback.layers.isEmpty)
    }
    #endif
}

