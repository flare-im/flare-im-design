#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import FlareIMUI

/// Exercise the mounted composer with real AppKit responders, not a separately
/// maintained "hasFocus" flag. The shipping text adapter is UIKit.
@MainActor
final class ComposerHostedTests: XCTestCase {
    private final class Model: ObservableObject {
        @Published var width: CGFloat = 900
        @Published var draft = String(repeating: "W", count: 34)
        var marker: CGRect = .zero
        var actions: [String] = []
    }

    private struct Chat: View {
        @ObservedObject var model: Model
        let feedback: FlareFeedback

        var body: some View {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            Color.clear.frame(height: 850)
                            Color.clear.frame(height: 60).id("marker")
                                .background(GeometryReader { geo in
                                    let frame = geo.frame(in: .global)
                                    Color.clear.onAppear { model.marker = frame }
                                        .onChange(of: frame) { model.marker = $0 }
                                })
                            Color.clear.frame(height: 900)
                        }
                    }
                    .onAppear { proxy.scrollTo("marker", anchor: .center) }
                }
                ComposerView(text: $model.draft, placeholder: String(repeating: "W", count: 100),
                             onSend: { _ in }, onImage: {},
                             actions: FlareComposerActionPanel.defaultActions, onAction: { model.actions.append($0.id) })
            }
            .flareComposerPanelHost()
            .environment(\.flareFeedback, feedback)
            .environment(\.flareOverlayHostSize, CGSize(width: 900, height: 600))
            .frame(width: model.width, height: 600)
            .frame(width: 900, height: 600, alignment: .leading)
        }
    }

    private func withWindow(_ run: (NSWindow, Model, FlareFeedback) throws -> Void) throws {
        _ = NSApplication.shared
        let model = Model()
        let feedback = FlareFeedback(announce: { _ in })
        let host = NSHostingView(rootView: Chat(model: model, feedback: feedback))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 600),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        settle(window)
        try run(window, model, feedback)
    }

    private func settle(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        window.contentView?.layoutSubtreeIfNeeded()
    }

    private func click(_ point: NSPoint, in window: NSWindow) throws {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            NSApp.sendEvent(event)
            RunLoop.main.run(until: Date().addingTimeInterval(0.04))
        }
        settle(window)
    }

    func testResizingAcrossBothLayoutsPreservesTheRealResponderAndSelection() throws {
        try withWindow { window, model, _ in
            @MainActor func field(in view: NSView) -> NSTextField? {
                if let field = view as? NSTextField { return field }
                return view.subviews.compactMap { field(in: $0) }.first
            }
            let input = try XCTUnwrap(field(in: XCTUnwrap(window.contentView)))
            XCTAssertTrue(window.makeFirstResponder(input))
            settle(window)
            let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
            let selection = NSRange(location: 4, length: 5)
            editor.setSelectedRange(selection)
            let draft = model.draft
            let original = editor.convert(editor.bounds, to: nil)
            XCTAssertLessThan(original.minY, FlareSizes.touchTargetMin)
            model.width = 490
            settle(window)
            XCTAssertGreaterThan(editor.convert(editor.bounds, to: nil).minY, original.minY + 20)
            XCTAssertTrue(window.firstResponder === editor)
            XCTAssertEqual(editor.selectedRange(), selection)
            XCTAssertEqual(model.draft, draft)
            model.width = 900
            settle(window)
            XCTAssertEqual(editor.convert(editor.bounds, to: nil).minY, original.minY, accuracy: 1)
            XCTAssertTrue(window.firstResponder === editor)
            XCTAssertEqual(editor.selectedRange(), selection)
            XCTAssertEqual(editor.string, draft)
            XCTAssertEqual(model.draft, draft)

            editor.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0), replacementRange: selection)
            let marked = editor.markedRange()
            XCTAssertTrue(editor.hasMarkedText())
            model.width = 490
            settle(window)
            XCTAssertGreaterThan(editor.convert(editor.bounds, to: nil).minY, original.minY + 20)
            XCTAssertTrue(window.firstResponder === editor)
            XCTAssertTrue(editor.hasMarkedText())
            XCTAssertEqual(editor.markedRange(), marked)
            editor.unmarkText()
        }
    }

    private func press(_ characters: String, code: UInt16, in window: NSWindow) throws {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            let event = try XCTUnwrap(NSEvent.keyEvent(
                with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
            NSApp.sendEvent(event)
        }
        settle(window)
    }

    func testEscapeClosesOnlyTheTopLayerAndLeavesTheDraftAndScrollAnchor() throws {
        try withWindow { window, model, feedback in
            let draft = model.draft
            let marker = model.marker
            for keyFromEnd: CGFloat in [1.5, 5.5] {
                let x = model.width - FlareSizes.spacingMd - FlareSizes.componentComposerToolbarIcon * keyFromEnd
                try click(NSPoint(x: x, y: 30), in: window)
                XCTAssertTrue(feedback.blocksDesktopShortcuts)
                XCTAssertEqual(model.marker, marker)
                try press("\u{1b}", code: 53, in: window)
                XCTAssertFalse(feedback.blocksDesktopShortcuts)
                XCTAssertEqual(model.marker, marker)
                XCTAssertEqual(model.draft, draft)
                XCTAssertTrue(model.actions.isEmpty)
                try press(" ", code: 49, in: window)
                XCTAssertTrue(feedback.blocksDesktopShortcuts, "Space reopens the panel from the restored trigger")
                try press("\u{1b}", code: 53, in: window)
                XCTAssertFalse(feedback.blocksDesktopShortcuts)
            }
        }
    }

    func testKeyboardSelectsTheNextToolAndReturnExecutesItOnce() throws {
        try withWindow { window, model, feedback in
            let x = model.width - FlareSizes.spacingMd - FlareSizes.componentComposerToolbarIcon * 1.5
            try click(NSPoint(x: x, y: 30), in: window)
            XCTAssertTrue(feedback.blocksDesktopShortcuts)
            try press("\u{f703}", code: 124, in: window)
            try press("\r", code: 36, in: window)
            XCTAssertEqual(model.actions, [FlareComposerActionPanel.defaultActions[1].id])
            XCTAssertFalse(feedback.blocksDesktopShortcuts)
        }
    }

    func testOpeningAndDismissingTheToolsLeavesTheScrolledMarkerFixed() throws {
        try withWindow { window, model, feedback in
            let marker = model.marker
            XCTAssertTrue((0...600).contains(marker.midY))
            XCTAssertGreaterThan(marker.height, 0)
            XCTAssertFalse(feedback.blocksDesktopShortcuts)
            let x = model.width - FlareSizes.spacingMd - FlareSizes.componentComposerToolbarIcon * 1.5
            try click(NSPoint(x: x, y: 30), in: window)
            XCTAssertTrue(feedback.blocksDesktopShortcuts)
            XCTAssertEqual(model.marker, marker)
            try click(NSPoint(x: 40, y: 500), in: window)
            XCTAssertFalse(feedback.blocksDesktopShortcuts)
            XCTAssertEqual(model.marker, marker)
            XCTAssertTrue(model.actions.isEmpty)
        }
    }
}
#endif
