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
        @Published var hostWidth: CGFloat = 900
        @Published var height: CGFloat = 600
        @Published var hasOlder = false
        @Published var dockedMentionPresented = false
        @Published var roster = [MentionCandidate(id: "ann", name: "Ann")]
        @Published var draft = String(repeating: "W", count: 34)
        @Published var reply: FlareReplyTarget?
        @Published var offline = false
        var renderedOffline = false
        var composerMounted = false
        @Published var editID: String?
        var marker: CGRect = .zero
        var actions: [String] = []
        var sentText: [String] = []
        var sentRich: [String] = []
    }

    private struct Chat: View {
        @ObservedObject var model: Model
        let feedback: FlareFeedback

        var body: some View {
            VStack(spacing: 0) {
                if model.hasOlder {
                    Color.clear.frame(height: FlareSizes.headerHeightMobile)
                    let row = FlareMessageData(id: "m", senderId: "u", senderName: "Ann", content: FlareTextContent("Hi"))
                    MessageListView(messages: [row], currentUserId: "me", hasOlder: true, onLoadOlder: {})
                    // Match the app's selection wrapper, which keeps the editor mounted.
                    composer.id("chat").frame(height: nil)
                } else {
                    markerTimeline
                    composer
                }
            }
            .flareComposerPanelHost()
            .environment(\.flareFeedback, feedback)
            .environment(\.flareOverlayHostSize, CGSize(width: model.hostWidth, height: model.height))
            .frame(width: model.width, height: model.height)
            .frame(width: 900, height: 600, alignment: .bottomLeading)
        }

        private var markerTimeline: some View {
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
        }

        private var composer: some View {
            ComposerView(text: $model.draft, placeholder: String(repeating: "W", count: 100),
                         replyTo: model.reply, onSend: { model.sentText.append($0) }, onImage: {},
                         onSendRich: { model.sentRich.append($0) },
                         actions: FlareComposerActionPanel.defaultActions, onAction: { model.actions.append($0.id) },
                         mentionCandidates: model.roster,
                         dockedMentionPresented: $model.dockedMentionPresented,
                         editing: model.editID != nil, editPreview: "preview", editID: model.editID,
                         sendBlocked: model.offline)
                .onAppear { model.composerMounted = true }
                .onChange(of: model.offline) { model.renderedOffline = $0 }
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

    private func render(_ window: NSWindow, until ready: () -> Bool) {
        let deadline = Date().addingTimeInterval(2)
        while !ready() && Date() < deadline {
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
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

    func testDisconnectWhileThePanelIsOpenDisablesReturnUntilReconnect() throws {
        try withWindow { window, model, feedback in
            @MainActor func connectionChanged(offline: Bool) {
                model.offline = offline
                render(window) { model.renderedOffline == offline }
                XCTAssertEqual(model.renderedOffline, offline)
            }
            let x = model.width - FlareSizes.spacingMd - FlareSizes.componentComposerToolbarIcon * 1.5
            try click(NSPoint(x: x, y: 30), in: window)
            XCTAssertTrue(feedback.blocksDesktopShortcuts)
            connectionChanged(offline: true)
            try press("\r", code: 36, in: window)
            XCTAssertTrue(model.actions.isEmpty)
            XCTAssertTrue(feedback.blocksDesktopShortcuts)
            connectionChanged(offline: false)
            try press("\r", code: 36, in: window)
            XCTAssertEqual(model.actions, [FlareComposerActionPanel.defaultActions[0].id])
            XCTAssertFalse(feedback.blocksDesktopShortcuts)
        }
    }

    func testReplyFocusesTheEditorAndUpdatingItsPreviewDoesNotStealFocus() throws {
        try withWindow { window, model, _ in
            model.draft = ""
            model.offline = true
            settle(window)
            XCTAssertTrue(window.makeFirstResponder(nil))
            model.reply = FlareReplyTarget(senderName: "Ann", summary: "first", messageId: "one")
            settle(window)
            XCTAssertTrue(window.firstResponder is NSTextView)
            try press("x", code: 7, in: window)
            XCTAssertEqual(model.draft, "x")
            XCTAssertTrue(window.makeFirstResponder(nil))
            settle(window)
            model.reply = FlareReplyTarget(senderName: "Ann", summary: "edited", messageId: "one")
            settle(window)
            XCTAssertFalse(window.firstResponder is NSTextView)
            model.reply = FlareReplyTarget(senderName: "Ann", summary: "second", messageId: "two")
            settle(window)
            XCTAssertTrue(window.firstResponder is NSTextView)
        }
    }

    private func fields(in view: NSView) -> [NSTextField] {
        if let field = view as? NSTextField { return [field] }
        return view.subviews.flatMap { fields(in: $0) }
    }

    func testTypedMentionDocksSearchBelowTheEditorAtPhoneWidthAndReturnsTheCaret() throws {
        try withWindow { window, model, _ in
            model.width = 390
            model.hostWidth = model.width
            model.draft = "hi  later"
            model.roster = [MentionCandidate(id: "ann", name: "Ana")]
            settle(window)
            let root = try XCTUnwrap(window.contentView)
            let input = try XCTUnwrap(fields(in: root).first)
            XCTAssertTrue(window.makeFirstResponder(input))
            settle(window)
            let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
            editor.setSelectedRange(NSRange(location: 3, length: 0))
            let before = input.convert(input.bounds, to: nil)
            try press("@", code: 19, in: window)
            XCTAssertEqual(model.draft, "hi @ later")
            let search = try XCTUnwrap(fields(in: root).first { $0 !== input })
            XCTAssertTrue(model.dockedMentionPresented)
            let after = input.convert(input.bounds, to: nil)
            XCTAssertEqual(after.minY - before.minY, FlareSizes.componentEmojiPanelHeight, accuracy: 1)
            XCTAssertLessThan(search.convert(search.bounds, to: nil).maxY, after.minY)
            XCTAssertGreaterThan(search.bounds.width, 280)
            XCTAssertTrue(window.makeFirstResponder(search))
            model.height = 320
            settle(window)
            XCTAssertLessThan(input.convert(input.bounds, to: nil).maxY, model.height)
            XCTAssertGreaterThan(search.convert(search.bounds, to: nil).minY, 0)
            try press("a", code: 0, in: window)
            XCTAssertEqual(model.draft, "hi @ later")
            model.roster = [MentionCandidate(id: "ann", name: "Ann")]
            settle(window)
            try press("\r", code: 36, in: window)
            XCTAssertEqual(model.draft, "hi @Ann  later")
            XCTAssertEqual(fields(in: root).count, 1)
            XCTAssertFalse(model.dockedMentionPresented)
            try press("x", code: 7, in: window)
            XCTAssertEqual(model.draft, "hi @Ann x later")
        }
    }

    func testPhoneToolbarReplacesEmojiInPlaceAndEditingClosesThePicker() throws {
        try withWindow { window, model, _ in
            model.width = 390
            model.hostWidth = model.width
            model.draft = "draft"
            settle(window)
            let root = try XCTUnwrap(window.contentView)
            let input = try XCTUnwrap(fields(in: root).first)
            try click(NSPoint(x: 24, y: 22), in: window)
            XCTAssertEqual(fields(in: root).count, 1)
            let editorFrame = input.convert(input.bounds, to: nil)
            XCTAssertGreaterThanOrEqual(editorFrame.minY, FlareSizes.componentEmojiPanelHeight)
            try click(NSPoint(x: 90, y: FlareSizes.componentEmojiPanelHeight + 22), in: window)
            let search = try XCTUnwrap(fields(in: root).first { $0 !== input })
            XCTAssertTrue(model.dockedMentionPresented)
            XCTAssertLessThan(search.convert(search.bounds, to: nil).maxY, editorFrame.minY)
            XCTAssertEqual(input.convert(input.bounds, to: nil), editorFrame)
            XCTAssertTrue(window.makeFirstResponder(search))
            try press("z", code: 6, in: window)
            // AppKit tracks a text-field mouse-down synchronously until the matching mouse-up.
            XCTAssertTrue(window.makeFirstResponder(input))
            settle(window)
            XCTAssertFalse(model.dockedMentionPresented)
            XCTAssertEqual(fields(in: root).count, 1)
            XCTAssertEqual(model.draft, "draft")
        }
    }

    func testDockedPickersKeepResultsAboveTheKeyboardWithPaging() throws {
        for x in [90, 24] {
            try withWindow { window, model, _ in
                model.width = 402
                model.hostWidth = model.width
                model.draft = ""
                model.hasOlder = true
                model.roster = (1...5).map { MentionCandidate(id: "\($0)", name: "User \($0)") }
                settle(window)
                let root = try XCTUnwrap(window.contentView)
                let input = try XCTUnwrap(fields(in: root).first)
                try click(NSPoint(x: x, y: 22), in: window)
                let search = fields(in: root).first { $0 !== input }
                if x == 90 {
                    XCTAssertTrue(window.makeFirstResponder(try XCTUnwrap(search)))
                } else {
                    XCTAssertNil(search)
                }
                model.height = 422 + FlareSizes.headerHeightMobile
                settle(window)
                for draft in ["", String(repeating: "line\n", count: 16)] {
                    model.draft = draft
                    settle(window)
                    let editor = input.convert(input.bounds, to: nil)
                    XCTAssertLessThan(editor.maxY, 422)
                    let controlsTop = editor.minY - FlareSizes.componentComposerToolbarIcon
                    let searchFrame = search.map { $0.convert($0.bounds, to: nil) }
                    if let searchFrame { XCTAssertLessThan(searchFrame.maxY, controlsTop) }
                    let frames = scrollViews(in: root).map { $0.convert($0.bounds, to: nil) }
                    let results = try XCTUnwrap(frames.first { $0.maxY < (searchFrame?.minY ?? controlsTop) })
                    XCTAssertGreaterThanOrEqual(results.minY, FlareSizes.spacing2md)
                    // Three padded avatars also fit two 44 pt emoji rows, both captions, gaps and divider.
                    XCTAssertGreaterThanOrEqual(results.height, 3 * (40 + 2 * FlareSizes.spacingSm))
                }
            }
        }
    }

    func testEmojiViewportOpensOnWholeRowsWithAndWithoutRecents() throws {
        _ = NSApplication.shared
        let catalogRows = (FlareEmojiStickerCatalog.shared.loadedEmojiKeys().count + 7) / 8
        for width in [CGFloat(320), FlareSizes.componentEmojiPanelWidth] {
            for recent in [[], ["two_hearts"]] {
                let picker = FlareEmojiStickerPicker(recentEmojiKeys: recent)
                let host = NSHostingView(rootView: picker.frame(width: width))
                let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                                      styleMask: .borderless, backing: .buffered, defer: false)
                window.contentView = host
                host.layoutSubtreeIfNeeded()
                let scroll = try XCTUnwrap(scrollViews(in: host).first)
                let content = try XCTUnwrap(scroll.documentView).bounds.height
                let viewport = scroll.contentView.bounds.height
                let caption = FlareTextRoles.caption
                let heading = caption.fontSize * caption.lineHeight + FlareSizes.spacingXs
                let labels = recent.isEmpty ? heading : 2 * heading + 2 * FlareSizes.spacingXs + 1
                let rows = catalogRows + (recent.isEmpty ? 0 : 1)
                let rowHeight = (content - labels) / CGFloat(rows)
                XCTAssertGreaterThanOrEqual(rowHeight, FlareSizes.touchTargetMin - 0.1)
                let hiddenRows = (content - viewport) / rowHeight
                XCTAssertGreaterThan(hiddenRows, 0)
                XCTAssertEqual(hiddenRows, hiddenRows.rounded(), accuracy: 0.03)
            }
        }
    }

    private func scrollViews(in view: NSView) -> [NSScrollView] {
        if let scroll = view as? NSScrollView { return [scroll] }
        return view.subviews.flatMap { scrollViews(in: $0) }
    }

    func testShortTimelineScrollsPagingButtonAboveEditor() throws {
        try withWindow { window, model, _ in
            model.width = 402
            model.hostWidth = model.width
            model.hasOlder = true
            model.draft = "Hi"
            model.height = 120 + FlareSizes.headerHeightMobile
            settle(window)
            let root = try XCTUnwrap(window.contentView)
            let paging = try XCTUnwrap(scrollViews(in: root).first { $0.bounds.height > 0 })
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(paging.documentView).frame.height, 48)
            XCTAssertLessThan(paging.bounds.height, FlareSizes.touchTargetMin)
            XCTAssertEqual(paging.convert(paging.bounds, to: nil).maxY, 120, accuracy: 1)
        }
    }

    func testBackDismissesDockedSearchAndPreservesTheTypedAt() throws {
        try withWindow { window, model, _ in
            model.width = 390
            model.hostWidth = model.width
            model.draft = ""
            settle(window)
            let root = try XCTUnwrap(window.contentView)
            let input = try XCTUnwrap(fields(in: root).first)
            XCTAssertTrue(window.makeFirstResponder(input))
            settle(window)
            try press("@", code: 19, in: window)
            XCTAssertTrue(model.dockedMentionPresented)
            model.dockedMentionPresented = false
            render(window) { self.fields(in: root).count == 1 }
            XCTAssertEqual(fields(in: root).count, 1)
            XCTAssertEqual(model.draft, "@")
        }
    }

    func testLongDraftLeavesRoomForMembersWhenTheKeyboardReducesHeight() throws {
        try withWindow { window, model, _ in
            model.width = 390
            model.hostWidth = model.width
            model.height = 320
            let draft = String(repeating: "line\n", count: 16)
            model.draft = draft
            settle(window)
            let root = try XCTUnwrap(window.contentView)
            let input = try XCTUnwrap(fields(in: root).first)
            try click(NSPoint(x: 90, y: 22), in: window)
            let search = try XCTUnwrap(fields(in: root).first { $0 !== input })
            XCTAssertGreaterThan(search.convert(search.bounds, to: nil).minY, 2 * FlareSizes.touchTargetMin)
            XCTAssertEqual(model.draft, draft)
        }
    }

    func testRevokedRosterDismissesPhoneSearchWithoutChangingTheDraft() throws {
        try withWindow { window, model, _ in
            model.width = 390
            model.hostWidth = model.width
            model.draft = "keep"
            settle(window)
            try click(NSPoint(x: 90, y: 22), in: window)
            XCTAssertTrue(model.dockedMentionPresented)
            model.roster = []
            render(window) { !model.dockedMentionPresented }
            XCTAssertFalse(model.dockedMentionPresented)
            XCTAssertEqual(model.draft, "keep")
        }
    }

    func testMentionToolHandsKeyboardBackToTheComposerWhileOffline() throws {
        try withWindow { window, model, _ in
            model.draft = ""
            model.offline = true
            settle(window)
            let x = model.width - FlareSizes.spacingMd - FlareSizes.componentComposerToolbarIcon * 4.5
            try click(NSPoint(x: x, y: 30), in: window)
            let fields = fields(in: try XCTUnwrap(window.contentView))
            XCTAssertEqual(fields.count, 2)
            let search = try XCTUnwrap(fields.first { $0.currentEditor() != nil })
            XCTAssertLessThan(search.bounds.width, 280, "Wide toolbar search stays inside the existing popover")
            XCTAssertFalse(model.dockedMentionPresented)
            let input = try XCTUnwrap(fields.first { $0 !== search })
            XCTAssertLessThan(input.convert(input.bounds, to: nil).minY, FlareSizes.touchTargetMin)
            try press("a", code: 0, in: window)
            try press("\r", code: 36, in: window)
            XCTAssertEqual(model.draft, "@Ann ")
            XCTAssertTrue(window.firstResponder is NSTextView)
            try press("x", code: 7, in: window)
            XCTAssertEqual(model.draft, "@Ann x")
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

    func testChoosingEditSelectsTheFullSourceEvenWhenAnotherEditHasTheSamePreview() throws {
        try withWindow { window, model, _ in
            // Let SwiftUI install the editor before changing its identity. Focus
            // and AppKit's field-editor selection arrive on separate main turns.
            render(window) { model.composerMounted }
            XCTAssertTrue(model.composerMounted)
            for id in ["a", "b"] {
                let source = "  **\(id) 👋**\n[link](https://example.com)  \n"
                let selection = NSRange(location: 0, length: source.utf16.count)
                model.draft = source
                model.editID = id
                render(window) {
                    guard let editor = window.firstResponder as? NSTextView else { return false }
                    return editor.string == source && editor.selectedRange() == selection
                }
                let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
                XCTAssertEqual(model.draft, source)
                XCTAssertEqual(editor.string, source)
                XCTAssertEqual(editor.selectedRange(), selection)
                try press("x", code: 7, in: window)
                render(window) { model.draft == "x" }
                XCTAssertEqual(model.draft, "x")
            }
        }
    }

    func testDraftFormattingResumesAfterSavingAnUnformattedEdit() throws {
        try withWindow { window, model, _ in
            model.draft = "draft"
            settle(window)
            let side = FlareSizes.componentComposerToolbarIcon
            let trailing = model.width - FlareSizes.spacingMd
            let send = NSPoint(x: trailing - side * 0.5, y: 30)
            try click(NSPoint(x: trailing - side * 2.5, y: 30), in: window)
            let stripY = FlareSizes.spacingSm + FlareSizes.touchTargetMin + FlareSizes.controlHeightSm / 2
            try click(NSPoint(x: FlareSizes.spacingMd + side * 1.5, y: stripY), in: window)
            model.editID = "one"
            model.draft = "  <p>source</p>  "
            settle(window)
            try click(send, in: window)
            XCTAssertEqual(model.sentText, ["  <p>source</p>  "])
            XCTAssertTrue(model.sentRich.isEmpty)
            model.editID = nil
            model.draft = "draft"
            settle(window)
            try click(send, in: window)
            XCTAssertEqual(model.sentRich, ["**draft**"])
        }
    }
}
#endif

#if os(macOS)
    extension ComposerHostedTests {
        @MainActor
        func testMicTapKeepsFieldFocusAndDraftAndNeverRequestsAudio() throws {
            _ = NSApplication.shared
            let model = Model()
            let composer = ComposerView(
                text: Binding(get: { model.draft }, set: { model.draft = $0 }),
                enableVoice: true,
                onVoiceSend: { _, _ in
                    XCTFail("Tap sent voice")
                    return false
                })
            let host = NSHostingView(
                rootView: VStack {
                    Spacer()
                    composer
                }.frame(width: 640, height: 320))
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 640, height: 320),
                styleMask: [.titled], backing: .buffered, defer: false)
            window.contentView = host
            window.makeKeyAndOrderFront(nil)
            defer { window.orderOut(nil) }
            settle(window)
            func descendant<T: NSView>(_ type: T.Type, in parent: NSView) -> T? {
                if let child = parent as? T { return child }
                return parent.subviews.compactMap { descendant(type, in: $0) }.first
            }
            let field = try XCTUnwrap(descendant(NSTextField.self, in: host))
            XCTAssertTrue(window.makeFirstResponder(field))
            settle(window)
            let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
            let text = model.draft
            let surface = try XCTUnwrap(descendant(VoicePressSurface.Surface.self, in: host))
            let voice = try XCTUnwrap(surface.input?.voice)
            voice.restore(
                InlineVoiceCapture(requestAccess: {
                    XCTFail("Tap requested permission")
                    return false
                }))
            settle(window)
            XCTAssertGreaterThanOrEqual(surface.bounds.width, 44)
            XCTAssertGreaterThanOrEqual(surface.bounds.height, 44)
            let point = surface.convert(NSPoint(x: surface.bounds.midX, y: surface.bounds.midY), to: nil)
            let hit = host.hitTest(host.superview?.convert(point, from: nil) ?? point)
            let target = try XCTUnwrap(hit as? VoicePressSurface.Surface)
            XCTAssertTrue(target === surface)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try XCTUnwrap(
                    NSEvent.mouseEvent(
                        with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                        windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                // XCTest has no active app window. Dispatch to the actual hit-tested native responder.
                if type == .leftMouseDown { target.mouseDown(with: event) } else { target.mouseUp(with: event) }
                XCTAssertEqual(voice.mode, type == .leftMouseDown ? .pending : .idle)
            }
            XCTAssertEqual(voice.mode, .idle)
            XCTAssertEqual(voice.tip, .hold(true))
            XCTAssertTrue(window.firstResponder === editor)
            XCTAssertEqual(model.draft, text)
            editor.insertText("!", replacementRange: NSRange(location: text.utf16.count, length: 0))
            render(window, until: { voice.tip == nil })
            XCTAssertNil(voice.tip)
            XCTAssertEqual(model.draft, text + "!")
        }
    }
#endif
