import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class MessageActionSheetTests: XCTestCase {
    private let reply = FlareMessageMenuEntry(id: "reply", label: "回复", icon: "reply")
    private let pin = FlareMessageMenuEntry(id: "pin", label: "置顶", icon: "pin")
    private let delete = FlareMessageMenuEntry(id: "deleteSelf", label: "为自己删除", icon: "delete", enabled: false)

    func testGroupsRenderInContractOrderAndDropEmptyGroups() {
        let sections = MessageMenuSections([delete, pin, reply])
        XCTAssertEqual(sections.quick, [reply, pin])
        XCTAssertEqual(sections.list, [])
        XCTAssertEqual(sections.danger, [delete])
        XCTAssertEqual(MessageMenuSections([pin]).quick, [pin])
        XCTAssertEqual(flareLayoutMessageMenu([]), .init(quick: [], list: [], danger: []))
    }

    func testEntryDefaultsAndStrings() {
        XCTAssertTrue(pin.enabled)
        XCTAssertFalse(delete.enabled)
        XCTAssertEqual(FlareStrings().messageActionSheetLabel, "消息操作")
        XCTAssertEqual(FlareStrings().messageActionSheetEmpty, "暂无可用操作")
        _ = MessageActionSheetView(actions: [reply, pin, delete], reactions: ["👍", "❤️"]).body
        _ = MessageActionSheetView().body
        _ = MessageActionSheetView(availability: everything, hiddenActions: ["preview"]).body
    }

    private let everything = FlareMessageActionAvailability(
        canReply: true, canForward: true, canCopy: true, canEdit: true, canDelete: true, canRecall: true,
        canPin: true, canUnpin: true, canReact: true, canMultiSelect: true, canSave: true, canResend: true)

    /// Every availability check below is read on a text message, the body copy applies to; K2 covers
    /// the bodies that have no text.
    private func ids(_ availability: FlareMessageActionAvailability, hidden: Set<String> = [],
                     content: FlareMessageContent? = FlareTextContent("周五评审挪到三点")) -> [String] {
        messageMenuActions(availability, strings: FlareStrings(), hidden: hidden, content: content).map(\.id)
    }

    func testStandardActionsFollowTheCoreFlagsInContractOrder() {
        let legal = ids(everything)
        XCTAssertEqual(Set(legal), ["reply", "forward", "recall", "resend", "multiSelect", "mark", "pin",
                                    "pinSelf", "unpin", "copy", "preview", "save", "edit", "deleteSelf"])
        XCTAssertEqual(legal.count, Set(legal).count)
        let layout = flareLayoutMessageMenu(legal)
        XCTAssertEqual(layout.quick, ["resend", "reply", "forward", "save"])
        XCTAssertEqual(layout.list, ["edit", "copy", "multiSelect", "preview", "mark", "pin", "pinSelf", "unpin"])
        XCTAssertEqual(layout.danger, ["recall", "deleteSelf"])
        XCTAssertTrue(ids(FlareMessageActionAvailability()).isEmpty)
    }

    func testEachStandardActionHangsOnItsCoreFlag() {
        XCTAssertEqual(ids(.init(canDelete: true)), ["mark", "deleteSelf"])
        XCTAssertEqual(ids(.init(canPin: true)), ["pin", "pinSelf"])
        XCTAssertEqual(ids(.init(canMultiSelect: true)), ["multiSelect", "preview"])
        XCTAssertEqual(ids(.init(canUnpin: true)), ["unpin"])
        XCTAssertEqual(ids(.init(canResend: true)), ["resend"])
        XCTAssertTrue(ids(.init(canReact: true)).isEmpty)
    }

    func testGroupsAndLabelsBelongToTheKit() {
        let entries = messageMenuActions(everything, strings: FlareStrings(), content: FlareTextContent("hi"))
        let sections = MessageMenuSections(entries)
        XCTAssertEqual(sections.quick.map(\.id), ["resend", "reply", "forward", "save"])
        XCTAssertEqual(sections.danger.map(\.id), ["recall", "deleteSelf"])
        XCTAssertEqual(sections.danger.map(\.label), ["撤回", "为自己删除"])
        var english = FlareStrings()
        english.messageActionRecall = "Recall"
        XCTAssertEqual(messageMenuActions(everything, strings: english).first { $0.id == "recall" }?.label, "Recall")
    }

    func testSavedMediaReplacesSaveWithLocateAndRespectsFiltering() {
        let availability = FlareMessageActionAvailability(canSave: true)
        let strings = FlareStrings.english
        let saved = messageMenuActions(availability, strings: strings, mediaSaved: true)
        XCTAssertEqual(saved.map(\.id), ["locate"])
        XCTAssertEqual(saved.first?.icon, "folder")
        XCTAssertEqual(saved.first?.label, strings.messageActionLocate)
        XCTAssertTrue(messageMenuActions(availability, strings: strings, hidden: ["locate"], mediaSaved: true).isEmpty)
        XCTAssertTrue(messageMenuActions(.init(), strings: strings, mediaSaved: true).isEmpty)
    }

    @MainActor
    func testQuickGridAndRowsUseTheSameActionsAndKeepDisabledItemsInert() throws {
        var chosen: [String] = []
        let strings = FlareStrings()
        let report = FlareMessageMenuEntry(id: "report", label: strings.report, icon: "report")
        let sheet = MessageActionSheetView(availability: .init(canRecall: true),
                                           actions: [report, delete, reply], onAction: { chosen.append($0) })
        let view = try sheet.inspect()
        let buttons = view.findAll(ViewType.Button.self)
        XCTAssertEqual(try buttons.map { try $0.accessibilityLabel().string() },
                       [reply.label, report.label, strings.messageActionRecall, delete.label])
        XCTAssertEqual(view.findAll(ViewType.Divider.self).count, 2)
        let row = try view.find(button: report.label)
        XCTAssertEqual(try row.labelView().flexFrame().minHeight, FlareSizes.componentMessageListRowMinHeight)
        try view.find(button: reply.label).tap()
        try row.tap()
        try view.find(button: strings.messageActionRecall).tap()
        XCTAssertTrue(try view.find(button: delete.label).isDisabled())
        XCTAssertThrowsError(try view.find(button: delete.label).tap())
        XCTAssertEqual(chosen, ["reply", "report", "recall"])
    }

    @MainActor
    func testReactionStripRequiresPermissionAndDispatchesSelectedEmoji() throws {
        var toggled: [String] = []
        let selected = try XCTUnwrap(flareQuickReactions.first)
        let sheet = MessageActionSheetView(availability: .init(canReact: true), selectedReactions: [selected],
                                           onReact: { toggled.append($0) })
        let strip = try sheet.inspect().find(MessageReactionStrip.self)
        let view = try strip.actualView()
        XCTAssertEqual(view.reactions, flareQuickReactions)
        XCTAssertEqual(view.reactions.count, 6)
        XCTAssertEqual(view.selectedReactions, [selected])
        XCTAssertEqual(view.slotWidth(available: 180), FlareSizes.touchTargetMin)
        XCTAssertEqual(view.slotWidth(available: 480), 80)
        try strip.find(button: selected).tap()
        XCTAssertEqual(toggled, [selected])
        let denied = MessageActionSheetView(reactions: [selected], onReact: { _ in XCTFail() })
        XCTAssertThrowsError(try denied.inspect().find(MessageReactionStrip.self))
        let unhandled = MessageActionSheetView(availability: .init(canReact: true))
        XCTAssertNoThrow(try unhandled.inspect().find(text: FlareStrings().messageActionSheetEmpty))
    }

    @MainActor
    func testPanelKeepsTheHandleOutsideTheScrollerAndClosesFromTheScrim() throws {
        var dismissed = 0
        let overlay = MessageSheetOverlay(onDismiss: { dismissed += 1 }) {
            MessageActionSheetView(actions: [reply], onAction: { _ in })
        }
        let tree = try overlay.inspect()
        let scroller = try tree.find(ViewType.ScrollView.self)
        XCTAssertNoThrow(try scroller.find(button: reply.label))
        XCTAssertThrowsError(try scroller.find(viewWithAccessibilityLabel: FlareStrings().close))
        XCTAssertNoThrow(try tree.find(viewWithAccessibilityLabel: FlareStrings().close))
        let scrim = try tree.find(FlareOverlayScrim.self).actualView()
        scrim.onTap?()
        XCTAssertEqual(dismissed, 1)
    }

    @MainActor
    func testSheetCapsAndLargeTypeReflow() {
        typealias Sheet = MessageSheetOverlay<EmptyView>
        XCTAssertEqual(Sheet.panelLimit(available: CGSize(width: 375, height: 800)), CGSize(width: 375, height: 576))
        XCTAssertEqual(Sheet.panelLimit(available: CGSize(width: 1200, height: 500)), CGSize(width: 520, height: 360))
        for count in 1...4 {
            XCTAssertEqual(MessageActionSheetView.quickColumns(count: count, typeSize: .large), count)
            XCTAssertEqual(MessageActionSheetView.quickColumns(count: count, typeSize: .xxxLarge), min(2, count))
            XCTAssertEqual(MessageActionSheetView.quickColumns(count: count, typeSize: .accessibility3), min(2, count))
        }
    }

    func testHiddenActionsAreLeftOut() {
        let shown = ids(everything, hidden: ["multiSelect", "preview"])
        XCTAssertFalse(shown.contains("multiSelect"))
        XCTAssertFalse(shown.contains("preview"))
        XCTAssertEqual(shown.count, 12)
    }

    // K2: the core sets canCopy from its preview text, which falls back to "[图片]" for media, so the
    // sheet reads the body instead — an image message must not offer a copy that copies nothing.
    func testCopyNeedsABodyWithText() {
        XCTAssertFalse(ids(everything, content: FlareImageContent(url: "https://flare.im/a.png")).contains("copy"))
        XCTAssertFalse(ids(everything, content: FlareAudioContent(url: "https://flare.im/a.m4a", durationSec: 3)).contains("copy"))
        XCTAssertFalse(ids(everything, content: FlareFileContent(name: "a.pdf", url: "https://flare.im/a.pdf")).contains("copy"))
        XCTAssertFalse(ids(everything, content: nil).contains("copy"))
        XCTAssertFalse(ids(everything, content: FlareTextContent("   ")).contains("copy"))
        XCTAssertTrue(ids(everything, content: FlareTextContent("周五评审挪到三点")).contains("copy"))
        // A body with text still needs the core's permission.
        XCTAssertFalse(ids(.init(canCopy: false), content: FlareTextContent("hi")).contains("copy"))
    }

    func testCopyableTextKeepsTheBodyAsWritten() {
        XCTAssertEqual(flareCopyableText(FlareTextContent(" 周五评审 ")), " 周五评审 ")
        XCTAssertNil(flareCopyableText(FlareTextContent("\n ")))
        XCTAssertNil(flareCopyableText(nil))
        XCTAssertNil(flareCopyableText(FlareImageContent(url: "https://flare.im/a.png")))
    }

    func testAvailabilityReadsTheCoreJson() {
        let parsed = FlareMessageActionAvailability(json: ["canReply": true, "canPin": false, "canCopy": "true", "unknown": true])
        XCTAssertEqual(parsed, FlareMessageActionAvailability(canReply: true))
        XCTAssertEqual(FlareMessageActionAvailability(json: [:]), FlareMessageActionAvailability())
    }
}
