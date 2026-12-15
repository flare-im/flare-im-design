import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ComposerEditTests: XCTestCase {
    private let strings = FlareStrings()

    @MainActor
    func testSaveDispatchesExactSourceAndLeavesTheEditInPlaceUntilTheHostFinishes() throws {
        let revised = "    code 👋\n\n**新版**  \n"
        var text = revised
        var edits: [String] = []
        var cancelled = false
        let view = ComposerView(text: Binding(get: { text }, set: { text = $0 }), rich: true,
                                replyTo: .init(senderName: "Ann", summary: "reply"),
                                onSend: { edits.append($0) }, onSendRich: { _ in XCTFail("Edit cannot send a new post") },
                                enableVoice: true, onVoiceSend: { _, _ in XCTFail("Editing"); return false },
                                editing: true, editPreview: "original", onClearEdit: { cancelled = true })
        XCTAssertNoThrow(try view.inspect().find(text: strings.composerEditingMessage))
        XCTAssertNoThrow(try view.inspect().find(text: "original"))
        XCTAssertThrowsError(try view.inspect().find(text: "reply"))
        let names = try view.inspect().findAll(ViewType.Button.self).compactMap { try? $0.accessibilityLabel().string() }
        XCTAssertFalse(names.contains(strings.composerRichText))
        XCTAssertTrue(names.contains(strings.composerVoice), "The mic explains why editing blocks voice")
        XCTAssertFalse(names.contains(strings.send))
        try view.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.composerSaveEdit
        }).tap()
        XCTAssertEqual(edits, [revised])
        XCTAssertEqual(text, revised)
        try view.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.composerCancelEdit
        }).tap()
        XCTAssertTrue(cancelled)
    }

    func testRichEditRequiresPermissionAndOriginalSourceWhileCopyUsesPlainText() {
        for allowed in [true, false] {
            for restorable in [true, false] {
                let body = FlareRichTextContent(docJson: "{}", plainText: "summary", hasEditableSource: restorable)
                let ids = messageMenuActions(.init(canCopy: true, canEdit: allowed), strings: strings,
                                             content: body).map(\.id)
                XCTAssertEqual(ids, allowed && restorable ? ["copy", "edit"] : ["copy"])
                XCTAssertEqual(flareCopyableText(body), "summary")
            }
        }
    }

    @MainActor
    func testNormalSendStillClearsItsText() throws {
        var text = " message "
        var sent: [String] = []
        let view = ComposerView(text: Binding(get: { text }, set: { text = $0 }), onSend: { sent.append($0) })
        try view.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.send
        }).tap()
        XCTAssertEqual(text, "")
        XCTAssertEqual(sent, ["message"])
    }
}
