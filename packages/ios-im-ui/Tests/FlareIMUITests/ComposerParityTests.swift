import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

@MainActor
final class ComposerParityTests: XCTestCase {
    private let s = FlareStrings()

    func testKeyboardReservesEnterForMarkedText() {
        XCTAssertEqual(ComposerReturn.intent(shift: false, composing: true), .composition)
        XCTAssertEqual(ComposerReturn.intent(shift: true, composing: true), .composition)
        XCTAssertEqual(ComposerReturn.intent(shift: true, composing: false), .newline)
        XCTAssertEqual(ComposerReturn.intent(shift: false, composing: false), .submit)
    }

    func testBlockedSendRetainsEditableDraft() throws {
        for editing in [false, true] {
            var input = "draft"
            let view = ComposerView(text: Binding(get: { input }, set: { input = $0 }),
                                    onSend: { _ in XCTFail("offline") }, editing: editing, sendBlocked: true)
            let button = try view.inspect().find(ViewType.Button.self, where: {
                try $0.accessibilityLabel().string() == (editing ? self.s.composerSaveEdit : self.s.send)
            })
            XCTAssertTrue(button.isDisabled())
            XCTAssertFalse(try view.inspect().find(FlareComposerEmojiTextEditor.self).isDisabled())
            XCTAssertEqual(input, "draft")
        }
    }

    func testFlutterRichSerializerWrapsEachNonemptyLineAndPreservesWhitespaceWithinLines() {
        let formats: Set<String> = ["bold", "italic", "strike", "underline", "heading"]
        for level in 1...6 {
            let prefix = String(repeating: "#", count: level) + " "
            XCTAssertEqual(ComposerView.formatted("one  \n\n two\n", formats: formats, headingLevel: level),
                           prefix + "<u>~~***one***~~</u>\n\n" + prefix + "<u>~~*** two***~~</u>")
        }
        XCTAssertEqual(ComposerView.formatted("甲\n乙", formats: [], headingLevel: 6), "甲\n乙")
        XCTAssertEqual(ComposerView.formatted("甲\n乙", formats: ["underline"], headingLevel: 1), "<u>甲</u>\n<u>乙</u>")
    }

    func testForwardPickerControlledSelectionAndBusyLock() throws {
        var selected: Set<String> = ["failed"]
        var sends: [[String]] = []
        func picker(busy: Bool) -> ForwardPickerView {
            ForwardPickerView(targets: [.init(id: "done", name: "Done"), .init(id: "failed", name: "Failed")],
                              selection: Binding(get: { selected }, set: { selected = $0 }), busy: busy,
                              onConfirm: { sends.append($0) })
        }
        try picker(busy: false).inspect().find(ButtonView.self).find(ViewType.Button.self).tap()
        XCTAssertEqual(sends, [["failed"]])
        XCTAssertTrue(try picker(busy: true).inspect().find(ButtonView.self).find(ViewType.Button.self).isDisabled())
    }

    func testForwardPickerUsesTheHostTitleAndCountedSendLabel() throws {
        let sheet = ForwardPickerView(targets: [.init(id: "c", name: "Ada")],
                                      title: "Merged", sendLabel: "Send (1)", selection: .constant(["c"]))
        XCTAssertNoThrow(try sheet.inspect().find(text: "Merged"))
        XCTAssertNoThrow(try sheet.inspect().find(text: "Send (1)"))
    }

    func testPreviewActionsAndCaptionVisibility() throws {
        let item = FlareMediaUploadItem(id: "one", name: "photo", state: .selected, thumbnail: Image(systemName: "photo"))
        var events: [String] = []
        func sheet(_ kind: ComposerMediaPreviewView.Kind, items: [FlareMediaUploadItem]) -> ComposerMediaPreviewView {
            ComposerMediaPreviewView(items: items, kind: kind, caption: .constant("text"), error: "try again",
                                     onRemove: { events.append("remove \($0)") }, onPreview: { events.append("open \($0)") },
                                     onCancel: { events.append("cancel") }, onSend: { events.append("send") })
        }
        let single = sheet(.images, items: [item])
        try single.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == "\(self.s.pluginFilePreview): photo"
        }).tap()
        try single.inspect().find(IconButtonView.self).find(ViewType.Button.self).tap()
        XCTAssertEqual(events, ["open one", "remove one"])
        XCTAssertNoThrow(try single.inspect().find(InputView.self))
        XCTAssertNoThrow(try single.inspect().find(StatusBannerView.self))
        XCTAssertNoThrow(try sheet(.video, items: [item]).inspect().find(InputView.self))
        XCTAssertThrowsError(try sheet(.file, items: [item]).inspect().find(InputView.self))
        let empty = sheet(.images, items: [])
        XCTAssertThrowsError(try empty.inspect().find(InputView.self))
        let actions = try empty.inspect().findAll(ButtonView.self)
        XCTAssertEqual(actions.count, 2)
        try actions[0].find(ViewType.Button.self).tap()
        XCTAssertEqual(events.last, "cancel")
        XCTAssertTrue(try actions[1].find(ViewType.Button.self).isDisabled())
    }
}
