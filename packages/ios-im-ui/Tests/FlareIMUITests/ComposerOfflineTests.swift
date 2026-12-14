import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

@MainActor
final class ComposerOfflineTests: XCTestCase {
    func testComposerExplainsOfflineWithoutBlockingLocalToolsOrEdits() throws {
        let s = FlareStrings()
        var draft = "draft"
        var saved = ""
        let view = ComposerView(
            text: Binding(get: { draft }, set: { draft = $0 }),
            onSend: { _ in XCTFail("Offline") }, onUserInput: { saved = $0 },
            onImage: { XCTFail("Offline") }, onAction: { _ in XCTFail("Offline") },
            enableVoice: true, onVoiceSend: { _, _ in XCTFail("Offline"); return false }, sendBlocked: true)
        let tree = try view.inspect()
        XCTAssertNoThrow(try tree.find(text: "网络已断开，恢复连接后可发送"))
        XCTAssertEqual(FlareStrings.english.composerOffline, "Offline. Reconnect to send.")
        for name in [s.composerEmoji, s.composerMention, s.composerRichText, s.composerMore, s.composerVoice] {
            let button = try tree.find(ViewType.Button.self) { try $0.accessibilityLabel().string() == name }
            XCTAssertFalse(button.isDisabled(), name)
        }
        for name in [s.actionImage, s.send] {
            let button = try tree.find(ViewType.Button.self) { try $0.accessibilityLabel().string() == name }
            XCTAssertTrue(button.isDisabled(), name)
            XCTAssertThrowsError(try button.tap())
        }
        let editor = try tree.find(FlareComposerEmojiTextEditor.self).actualView()
        editor.text = "draft [smiling_face] @Ann "
        editor.onSubmit()
        XCTAssertEqual(draft, "draft [smiling_face] @Ann ")
        XCTAssertEqual(saved, draft)
        let readOnly = ComposerView(disabled: true, statusHint: "Read only", sendBlocked: true)
        XCTAssertNoThrow(try readOnly.inspect().find(text: "Read only"))
        XCTAssertThrowsError(try readOnly.inspect().find(text: s.composerOffline))
    }

    func testPanelRetainsEveryTileAndHostReasonAndDisablesKeyboard() throws {
        let s = FlareStrings.english
        let actions = FlareComposerActionPanel.actions(for: s) + [
            FlareComposerAction(id: "plugin:poll", label: "Poll", icon: "plugin", kind: .plugin),
            FlareComposerAction(id: "restricted", icon: "plugin", enabled: false, disabledReason: "Members only"),
        ]
        let view = ComposerView(actions: actions, onAction: { _ in XCTFail("Offline") }, sendBlocked: true)
        let tiles = view.panelActions(s)
        XCTAssertEqual(tiles.map(\.id), actions.map(\.id))
        XCTAssertTrue(tiles.dropLast().allSatisfy { !$0.enabled && $0.disabledReason == s.composerOffline })
        XCTAssertEqual(tiles.last?.disabledReason, "Members only")
        let keyboard = ComposerPanelKeyboard(actions: tiles, columns: 4, rowsPerPage: 2)
        XCTAssertNil(keyboard.command(.enter, active: "image", page: 0))
        let panel = FlareComposerActionPanel(actions: tiles, formFactor: .desktop)
        let buttons = try panel.inspect().findAll(ViewType.Button.self)
        XCTAssertEqual(buttons.count, tiles.count)
        for button in buttons {
            XCTAssertTrue(button.isDisabled())
            XCTAssertThrowsError(try button.tap())
        }
        XCTAssertEqual(try buttons.first?.accessibilityHint().string(), s.composerOffline)
        let online = ComposerView(actions: actions, sendBlocked: false).panelActions(s)
        XCTAssertTrue(online.dropLast().allSatisfy(\.enabled))
        XCTAssertFalse(try XCTUnwrap(online.last).enabled)
    }

    func testOfflineStickerPageReplacesTapToSendWithReasonAndDimsTiles() throws {
        let pack = try XCTUnwrap(FlareEmojiStickerCatalog.shared.loadedStickerPacks().first)
        let reason = FlareStrings.english.composerOffline
        let page = FlareEmojiStickerPicker.StickerPage(pack: pack, catalog: .shared, disabledReason: reason) { _, _ in
            XCTFail("Offline")
        }
        let tree = try page.inspect()
        XCTAssertThrowsError(try tree.find(text: FlareStrings().stickerTapToSend))
        let tile = try tree.find(ViewType.Button.self)
        XCTAssertTrue(tile.isDisabled())
        XCTAssertEqual(try tile.opacity(), FlareOpacity.disabled)
        XCTAssertEqual(try tile.accessibilityHint().string(), reason)
        XCTAssertThrowsError(try tile.tap())
    }

    func testStickerActionFollowsSendBlockWithoutChangingDraft() {
        var sent: [String] = []
        var draft = "draft"
        func composer(_ blocked: Bool, disabled: Bool = false) -> ComposerView {
            ComposerView(text: Binding(get: { draft }, set: { draft = $0 }), disabled: disabled,
                         onSendSticker: { sent.append("\($0)/\($1)") }, sendBlocked: blocked)
        }
        composer(true).stickerAction?("offline", "wave")
        composer(false, disabled: true).stickerAction?("disabled", "wave")
        XCTAssertTrue(sent.isEmpty)
        composer(false).stickerAction?("online", "wave")
        XCTAssertEqual(sent, ["online/wave"])
        XCTAssertEqual(draft, "draft")
    }

    private final class Take: InlineVoiceSegment {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        let currentTime = InlineVoiceCapture.limit
        let amplitude = 0.5
        func stop() {}
    }

    func testOfflineAtVoiceLimitBlocksAutomaticAndManualSendAndKeepsTake() async throws {
        let capture = InlineVoiceCapture(requestAccess: { true }) { _, _ in Take() }
        defer { capture.cancel() }
        var submission: Task<Void, Never>?
        let deliver: (URL, Int) async -> Bool = { _, _ in XCTFail("Offline"); return false }
        let bar = InlineVoiceBar(capture: capture, disabled: false, sendBlocked: true, sendAtLimit: true,
                                 onKeyboard: {}, onSend: deliver)
        XCTAssertNoThrow(try bar.inspect().find(text: "离线时录音会保留，恢复连接后可发送"))
        XCTAssertEqual(FlareStrings.english.inlineVoiceComposerOffline, "Your recording stays here. Reconnect to send.")
        await capture.start {
            submission = capture.submit(deliver, onAccepted: { XCTFail("Offline") })
        }
        capture.sendBlocked = true
        capture.tick()
        let autoSend = try XCTUnwrap(submission)
        await autoSend.value
        let manual = await capture.send(deliver)
        XCTAssertFalse(manual)
        XCTAssertFalse(capture.canSend)
        XCTAssertNil(capture.failure, "No audio assembly attempted offline")
        XCTAssertEqual(capture.state, .paused)
        XCTAssertEqual(capture.elapsed, InlineVoiceCapture.limit)
        XCTAssertNoThrow(try bar.inspect().find(text: FlareStrings().inlineVoiceComposerOffline))
        capture.sendBlocked = false
        XCTAssertTrue(capture.canSend)
    }
}
