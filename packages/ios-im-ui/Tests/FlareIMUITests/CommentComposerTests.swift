import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class CommentComposerTests: XCTestCase {
    private let strings = FlareStrings()

    @MainActor
    func testReplyErrorAndRetryKeepTheHostsDraft() throws {
        var text = "ack!"
        var cancelled = false
        var submissions = 0
        let comment = MomentComment(id: "c", author: .init(id: "u", name: "Bo"), text: "source")
        let composer = CommentComposerView(text: Binding(get: { text }, set: { text = $0 }), replyTo: comment,
                                           error: "offline", maxLength: 5, placeholder: strings.comment,
                                           onCancelReply: { cancelled = true }, onSubmit: { submissions += 1 })
        let view = try composer.inspect()
        XCTAssertNoThrow(try view.find(text: "source"))
        XCTAssertNoThrow(try view.find(text: "offline"))
        XCTAssertNoThrow(try view.find(text: "4 / 5"))
        try view.find(button: strings.retry).tap()
        XCTAssertEqual(submissions, 1)
        XCTAssertEqual(text, "ack!")
        try view.find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.cancelReply
        }).tap()
        XCTAssertTrue(cancelled)
        XCTAssertEqual(text, "ack!")
    }

    @MainActor
    func testSheetKeepsTheReplyTargetAndDraftOnRetryAndCancelsTheWholeForm() throws {
        var text = "body"
        var cancelled = false
        var submissions = 0
        let composer = CommentComposerView(text: Binding(get: { text }, set: { text = $0 }),
                                           replyDescription: "Reply to Bo", error: "offline", maxLength: 5,
                                           placeholder: strings.comment, onCancel: { cancelled = true },
                                           onSubmit: { submissions += 1 })
        let view = try composer.inspect()
        XCTAssertNoThrow(try view.find(text: "Reply to Bo"))
        XCTAssertNoThrow(try view.find(text: "offline"))
        XCTAssertNoThrow(try view.find(text: "4 / 5"))
        XCTAssertTrue(view.findAll(FlareComposerReplyStrip.self).isEmpty)
        try view.find(button: strings.retry).tap()
        XCTAssertEqual(submissions, 1)
        XCTAssertEqual(text, "body")
        XCTAssertFalse(cancelled)
        try view.find(button: strings.cancel).tap()
        XCTAssertTrue(cancelled)
    }

    @MainActor
    func testSheetCounterUsesTheSameCharactersAsTheLengthLimit() throws {
        let draft = "👩‍🚀"
        let composer = CommentComposerView(text: .constant(draft), maxLength: 5, placeholder: strings.comment,
                                           onCancel: {}, onSubmit: {})
        let view = try composer.inspect()
        XCTAssertThrowsError(try view.find(text: "1 / 5"))
        XCTAssertFalse(try view.find(button: strings.send).isDisabled())
    }

    @MainActor
    func testSheetLocksCancelAndSubmissionOnlyWhileBusyOrDisabled() throws {
        for (draft, busy, disabled) in [("ok", true, false), ("ok", false, true), ("  ", false, false)] {
            let composer = CommentComposerView(text: .constant(draft), busy: busy, disabled: disabled,
                                               placeholder: strings.comment, onCancel: {}, onSubmit: { XCTFail() })
            let tree = try composer.inspect()
            XCTAssertEqual(try tree.find(button: strings.cancel).isDisabled(), busy || disabled)
            XCTAssertTrue(try tree.find(button: strings.send).isDisabled())
        }
    }

    @MainActor
    func testSubmitRequiresAnEditableNonemptyDraftWithinTheLimit() throws {
        var submissions = 0
        for (draft, busy, disabled, allowed) in [
            (" \n", false, false, false), ("123456", false, false, false),
            ("ok", true, false, false), ("ok", false, true, false), ("ok", false, false, true)
        ] {
            let composer = CommentComposerView(text: .constant(draft), busy: busy, disabled: disabled,
                                               maxLength: 5, placeholder: strings.comment,
                                               onCancelReply: {}, onSubmit: { submissions += 1 })
            let button = try composer.inspect().find(button: strings.send)
            XCTAssertEqual(button.isDisabled(), !allowed)
            if allowed { try button.tap() }
        }
        XCTAssertEqual(submissions, 1)
    }
}
