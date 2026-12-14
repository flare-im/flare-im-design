import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Batch 2b K8: with a roster the composer's mention key and a typed "@" open the kit mention picker, and a
/// pick writes "@label " into the text. The send stays plain text: the core finds the mentions in it.
final class ComposerMentionTests: XCTestCase {
    private let s = FlareStrings()
    private let ann = MentionCandidate(id: "u-ann", name: "Ann")
    private let bob = MentionCandidate(id: "u-bob", name: "张伟")
    private let everyone = MentionCandidate(id: "__all__", name: "所有人", isEveryone: true)

    func testAnAtTypedAtTheStartOfAWordOpensThePickerAndAnEmailDoesNot() {
        XCTAssertEqual(ComposerView.typedMentionTrigger(previous: "", next: "@"), 0)
        XCTAssertEqual(ComposerView.typedMentionTrigger(previous: "hi ", next: "hi @"), 3)
        XCTAssertEqual(ComposerView.typedMentionTrigger(previous: "你好 ", next: "你好 @"), 3, "offsets count characters")
        XCTAssertEqual(ComposerView.typedMentionTrigger(previous: "hi  there", next: "hi @ there"), 3, "typed in the middle")
        XCTAssertNil(ComposerView.typedMentionTrigger(previous: "mail", next: "mail@"), "inside a word")
        XCTAssertNil(ComposerView.typedMentionTrigger(previous: "hi @", next: "hi "), "a deletion")
        XCTAssertNil(ComposerView.typedMentionTrigger(previous: "abc", next: "xyz@"), "a replacement, not an insertion")
        XCTAssertEqual(ComposerView.typedMentionTrigger(previous: "👍🏽 ", next: "👍🏽 @"), 2, "an emoji is one character")
        XCTAssertNil(ComposerView.typedMentionTrigger(previous: "a ", next: "a 👍🏽@"), "an @ right after an emoji is inside a word")
    }

    func testPickingPutsTheNameOverTheTypedAtOrAtTheEnd() {
        XCTAssertEqual(ComposerView.insertingMention("Ann", into: "hi @ there", at: 3), "hi @Ann  there")
        XCTAssertEqual(ComposerView.insertingMention("Ann", into: "hi", at: nil), "hi @Ann ")
        XCTAssertEqual(ComposerView.insertingMention("Ann", into: "hi ", at: nil), "hi @Ann ")
        XCTAssertEqual(ComposerView.insertingMention("Ann", into: "", at: nil), "@Ann ")
        XCTAssertEqual(ComposerView.insertingMention("Ann", into: "hi x", at: 3), "hi x @Ann ",
                       "the typed @ is gone: the name goes at the end")
    }

    func testTheFlowOpensOnATypedAtOrTheKeyAndAPickWritesTheLabel() {
        var flow = ComposerPanelFlow()
        XCTAssertTrue(flow.textChanged(previous: "hi ", next: "hi @"))
        XCTAssertEqual(flow.active, .mention)
        var text = flow.pick(ann, into: "hi @", everyoneLabel: s.everyone)
        XCTAssertEqual(text, "hi @Ann ")
        XCTAssertNil(flow.active, "picking closes the picker")

        flow.toggle(.mention)
        XCTAssertEqual(flow.active, .mention)
        text = flow.pick(bob, into: text + "and", everyoneLabel: s.everyone)
        XCTAssertEqual(text, "hi @Ann and @张伟 ", "the key's pick goes at the end")
    }

    func testTheEveryoneMentionIsWrittenWithTheStringsTableWord() {
        var flow = ComposerPanelFlow()
        flow.toggle(.mention)
        XCTAssertEqual(flow.pick(everyone, into: "", everyoneLabel: s.everyone), "@\(s.everyone) ")
        XCTAssertEqual(s.everyone, "所有人", "a token the core's mention parser recognises")
    }

    func testAnOpenPickerIsNotReopenedByAnotherAt() {
        var flow = ComposerPanelFlow()
        flow.toggle(.mention)
        XCTAssertFalse(flow.textChanged(previous: "", next: "@"))
        XCTAssertNil(flow.mentionTrigger, "the key opened it, so a pick goes at the end")
        flow.close()
        XCTAssertNil(flow.active)
    }

    func testComposerPanelsReplaceEachOtherAndResetTypedMentionOffsets() {
        var flow = ComposerPanelFlow()
        flow.toggle(.emoji)
        XCTAssertEqual(flow.active, .emoji)
        flow.toggle(.actions)
        XCTAssertEqual(flow.active, .actions)
        XCTAssertTrue(flow.textChanged(previous: "hi ", next: "hi @"))
        XCTAssertEqual(flow.active, .mention)
        XCTAssertEqual(flow.mentionTrigger, 3)
        flow.close(.emoji)
        XCTAssertEqual(flow.active, .mention)
        flow.toggle(.emoji)
        XCTAssertEqual(flow.active, .emoji)
        XCTAssertNil(flow.mentionTrigger)
        flow.toggle(.emoji)
        XCTAssertNil(flow.active)
    }

    func testTypedMentionTracksTheQueryAndReplacesItBeforeExistingText() {
        var flow = ComposerPanelFlow()
        XCTAssertTrue(flow.textChanged(previous: "👍🏽  later", next: "👍🏽 @ later"))
        XCTAssertEqual(flow.mentionQuery(in: "👍🏽 @ later"), "")
        let draft = "👍🏽 @张 later"
        XCTAssertFalse(flow.textChanged(previous: "👍🏽 @ later", next: draft))
        XCTAssertEqual(flow.mentionQuery(in: draft), "张")
        XCTAssertEqual(flow.pick(bob, into: draft, everyoneLabel: s.everyone), "👍🏽 @张伟  later")
        XCTAssertNil(flow.active)
    }

    func testRemovingTheTypedTriggerClosesThePicker() {
        var flow = ComposerPanelFlow()
        XCTAssertTrue(flow.textChanged(previous: "hi ", next: "hi @"))
        XCTAssertFalse(flow.textChanged(previous: "hi @", next: "hi "))
        XCTAssertNil(flow.active)
    }

    @MainActor
    func testDockedPickerUsesCompactSearchNamedCloseAndTheAuthorizedRows() throws {
        var closed = false
        var selected: String?
        let picker = MentionPickerView(candidates: [ann, bob], allowEveryone: true, docked: true,
                                       onSelect: { selected = $0.id }, onClose: { closed = true })
        let panel = try picker.inspect()
        XCTAssertNoThrow(try panel.find(text: s.composerMention))
        XCTAssertNoThrow(try panel.find(SearchBarView.self))
        XCTAssertNoThrow(try panel.find(text: s.notifyEveryone))
        let avatar = try panel.find(AvatarView.self).actualView()
        XCTAssertEqual(try avatar.inspect().zStack().fixedWidth(), 40)
        XCTAssertEqual(try avatar.inspect().zStack().fixedHeight(), 40)
        try panel.find(button: ann.name).tap()
        XCTAssertEqual(selected, ann.id)
        try panel.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.collapse }).tap()
        XCTAssertTrue(closed)

        let members = MentionPickerView(candidates: [ann], docked: true)
        XCTAssertThrowsError(try members.inspect().find(text: s.everyone))
        XCTAssertNoThrow(try members.inspect().find(text: ann.name))
        let empty = MentionPickerView(candidates: [], docked: true)
        XCTAssertNoThrow(try empty.inspect().find(text: s.noMatchingMembers))
    }

    @MainActor
    func testMentionButtonAnnouncesCollapsedWhenPickerIsAvailable() throws {
        let composer = ComposerView(mentionCandidates: [ann])
        let button = try composer.inspect().find(ViewType.Button.self,
                                                  where: { try $0.accessibilityLabel().string() == self.s.composerMention })
        XCTAssertEqual(try button.accessibilityValue().string(), s.collapse)
        let disabled = ComposerView(disabled: true, mentionCandidates: [ann])
        XCTAssertTrue(try disabled.inspect().find(ViewType.Button.self,
                      where: { try $0.accessibilityLabel().string() == self.s.composerMention }).isDisabled())
    }

    func testAuthorizedEveryoneIsFirstAndNeverDuplicated() {
        let explicit = MentionCandidate(id: "all", name: s.everyone, isEveryone: true)
        let rows = MentionPickerView.results([ann, explicit, bob], allowEveryone: true,
                                             everyoneLabel: s.everyone, query: "")
        XCTAssertEqual(rows.map(\.id), ["all", ann.id, bob.id])
    }

    @MainActor
    func testEditorQueryFiltersTheRosterWithoutAnIndependentSearchField() throws {
        let typed = MentionPickerView(candidates: [ann, bob], allowEveryone: true, editorQuery: "aN")
        XCTAssertNoThrow(try typed.inspect().find(text: ann.name))
        XCTAssertThrowsError(try typed.inspect().find(text: bob.name))
        XCTAssertThrowsError(try typed.inspect().find(ViewType.TextField.self))

        let toolbar = MentionPickerView(candidates: [ann, bob], allowEveryone: true)
        XCTAssertNoThrow(try toolbar.inspect().find(ViewType.TextField.self))
        XCTAssertThrowsError(try toolbar.inspect().find(SearchBarView.self))
        XCTAssertEqual(try toolbar.inspect().find(ViewType.VStack.self).fixedWidth(), 280)
    }

    @MainActor
    func testWithoutCandidatesTheMentionKeyTypesAnAt() throws {
        var text = "hi"
        let binding = Binding(get: { text }, set: { text = $0 })
        let composer = ComposerView(text: binding, onSend: { _ in })
        try composer.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.composerMention }).tap()
        XCTAssertEqual(text, "hi@")
        XCTAssertThrowsError(try composer.inspect().find(MentionPickerView.self))
    }

    @MainActor
    func testWithCandidatesTheMentionKeyDoesNotTypeAndTheSendIsPlainText() throws {
        var text = "@Ann hello"
        var sent: [String] = []
        let binding = Binding(get: { text }, set: { text = $0 })
        let composer = ComposerView(text: binding, onSend: { sent.append($0) }, mentionCandidates: [ann])
        try composer.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.composerMention }).tap()
        XCTAssertEqual(text, "@Ann hello", "the key opens the picker instead of typing")
        try composer.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.send }).tap()
        XCTAssertEqual(sent, ["@Ann hello"], "the text carries the mention")
    }
}
