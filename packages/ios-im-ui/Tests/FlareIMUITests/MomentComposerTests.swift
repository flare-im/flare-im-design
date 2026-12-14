import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class MomentComposerTests: XCTestCase {
    func testTextOrCompletedImagesEnablePostingExceptWhenLocked() {
        var draft = MomentComposerDraft()
        draft.text = "  \n "
        XCTAssertFalse(draft.canPost(hasImages: false, busy: false, submitDisabled: false))
        XCTAssertTrue(draft.canPost(hasImages: true, busy: false, submitDisabled: false))
        draft.text = " hello \n"
        XCTAssertEqual(draft.body, "hello")
        XCTAssertTrue(draft.canPost(hasImages: false, busy: false, submitDisabled: false))
        XCTAssertFalse(draft.canPost(hasImages: true, busy: true, submitDisabled: false))
        XCTAssertFalse(draft.canPost(hasImages: true, busy: false, submitDisabled: true))
    }

    func testInlineLocationConfirmClearsAndCancelKeepsTheOriginalValue() {
        var draft = MomentComposerDraft()
        draft.edit("old")
        draft.location = "new"
        draft.editingLocation = false
        XCTAssertNil(draft.confirmLocation())
        draft.edit("old")
        XCTAssertEqual(draft.location, "old")
        draft.location = " here \n"
        XCTAssertEqual(draft.confirmLocation(), "here")
        XCTAssertNil(draft.confirmLocation())
        draft.edit("here")
        draft.location = " "
        XCTAssertEqual(draft.confirmLocation(), "")
    }

    @MainActor
    func testInlineLocationUsesTheBoundValueOrThePickerLabel() throws {
        let named = MomentComposerView(maxImages: 0, locationInput: .constant("Bay"))
        XCTAssertNoThrow(try named.inspect().find(text: "Bay"))
        let empty = MomentComposerView(maxImages: 0, locationInput: .constant(""))
        XCTAssertNoThrow(try empty.inspect().find(text: FlareStrings().pickLocation))
    }

    @MainActor
    func testPageHasVisibleTitleNamedMultilineFieldAndBackAndSubmitKeys() throws {
        let copy = FlareStrings()
        for busy in [true, false] {
            var posted: [String] = []
            var closed = 0
            let composer = MomentComposerView(images: ["image"], busy: busy, onSubmit: { posted.append($0) },
                                              onCancel: { closed += 1 }, imageUpload: AnyView(EmptyView()), layout: .page)
            let view = try composer.inspect()
            XCTAssertNoThrow(try view.find(text: "发表动态"))
            let field = try view.find(ViewType.TextField.self)
            XCTAssertEqual(try field.accessibilityLabel().string(), copy.momentContentLabel)
            XCTAssertEqual(try field.prompt().string(), "分享新鲜事…")
            XCTAssertEqual(try field.flexFrame().minHeight, 104)
            XCTAssertEqual(field.isDisabled(), busy)
            let back = try view.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == copy.back })
            let post = try view.find(button: copy.post)
            XCTAssertEqual(back.isDisabled(), busy)
            XCTAssertEqual(post.isDisabled(), busy)
            if busy {
                XCTAssertThrowsError(try post.tap())
                XCTAssertThrowsError(try back.tap())
            } else {
                try post.tap()
                try back.tap()
            }
            XCTAssertEqual(posted, busy ? [] : [""])
            XCTAssertEqual(closed, busy ? 0 : 1)
        }
    }

    @MainActor
    func testPageRetryPostsImageOnlyDraftAndDisappearsWhileBusy() throws {
        var attempts: [String] = []
        let strings = FlareStrings()
        let composer = MomentComposerView(images: ["image"], onSubmit: { attempts.append($0) },
                                          imageUpload: AnyView(Text("grid")), layout: .page, submitError: "failure")
        let view = try composer.inspect()
        XCTAssertNoThrow(try view.find(text: "grid"))
        XCTAssertNoThrow(try view.find(text: "failure"))
        let retry = try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: strings.retry)) != nil })
        try retry.tap()
        XCTAssertEqual(attempts, [""])
        let locked = MomentComposerView(images: ["image"], busy: true, layout: .page, submitError: "failure")
        XCTAssertThrowsError(try locked.inspect().find(text: "failure"))
    }
}
