import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class MomentOptionsTests: XCTestCase {
    private let author = MomentAuthor(id: "me", name: "林夏")
    private let copy = FlareStrings()

    @MainActor
    func testCompactMenuHasTitleCloseAndOnlySeparatesDestructiveActions() throws {
        let colors = FlareColors.of(.light)
        for mine in [true, false] {
            let card = MomentCardView(moment: .init(id: "p", author: author, text: "A walk"),
                                      canDelete: mine, canReport: !mine, onShare: {}, onDelete: {}, onReport: {},
                                      appearance: .feed)
            let feed = try card.inspect()
            XCTAssertThrowsError(try feed.find(text: copy.momentShare))
            XCTAssertThrowsError(try feed.vStack().shadow())
            let options = try feed.find(MomentActionPopoverView.self).actualView()
            let menu = try XCTUnwrap(options.menu(compact: true, strings: copy))
            XCTAssertEqual(menu.presentation, .options)
            let sheet = try menu.sheetRows.inspect()
            XCTAssertNoThrow(try sheet.find(text: "动态选项"))
            XCTAssertNoThrow(try sheet.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.copy.close }))
            let secondary = mine ? copy.delete : copy.report
            let labels = sheet.findAll(ViewType.Text.self).compactMap { try? $0.string() }
            XCTAssertEqual(labels, [copy.momentOptionsTitle, copy.momentShare, secondary])
            let separators = sheet.findAll(ViewType.Shape.self).filter { (try? $0.fixedHeight()) == 1 }
            XCTAssertEqual(separators.count, mine ? 1 : 0)
            XCTAssertEqual(try sheet.find(text: secondary).attributes().foregroundColor(),
                           mine ? colors.errorText : colors.textPrimary)
        }
    }

    @MainActor
    func testWideMenuAnchorsToTheTriggerAndDispatchesOnlyOfferedActions() throws {
        let strings = FlareStrings.english
        for mine in [true, false] {
            var actions: [String] = []
            let options = MomentActionPopoverView(onShare: { actions.append("share") },
                                                   onDelete: mine ? { actions.append("delete") } : nil,
                                                   onReport: { actions.append("report") })
            let menu = try XCTUnwrap(options.menu(compact: false, strings: strings))
            XCTAssertEqual(menu.presentation, .anchored)
            let panel = menu.panel(.openActions)
            let rows = try panel.rows.inspect()
            XCTAssertEqual(try rows.accessibilityLabel().string(), "Moment options")
            XCTAssertEqual(panel.items.map(\.id), ["share", mine ? "delete" : "report"])
            XCTAssertEqual(ActionMenuRules.sections(panel.items).count, mine ? 2 : 1)
            let trigger = CGRect(x: 980, y: 40, width: 44, height: 44)
            let frame = AnchoredMenuPlacement(target: .actions, trigger: trigger, size: .init(width: 1040, height: 840),
                                              ideal: .init(width: panel.preferredWidth, height: panel.idealHeight),
                                              direction: .leftToRight).frame
            XCTAssertEqual(frame.maxX, trigger.maxX)
            XCTAssertEqual(frame.minY, trigger.maxY + FlareSizes.spacingXs)
            try rows.find(button: "Share").tap()
            try rows.find(button: mine ? strings.delete : strings.report).tap()
            XCTAssertEqual(actions, ["share", mine ? "delete" : "report"])
        }
    }

    @MainActor
    func testNoActionsForReadOnlyPostsAndNoReportWhenAnOwnerCannotDelete() throws {
        XCTAssertNil(MomentActionPopoverView().menu(compact: true, strings: copy))
        let card = MomentCardView(moment: .init(id: "p", author: author), canDelete: true, canReport: true,
                                  onShare: {}, onReport: { XCTFail("Owner cannot report their own post") })
        let menu = try card.inspect().find(MomentActionPopoverView.self).actualView()
        XCTAssertEqual(menu.items(copy).map(\.id), ["share"])
    }

    @MainActor
    func testLikedRemainsReversibleAndBodyCommentAndReplyHaveIndependentTargets() throws {
        let comment = MomentComment(id: "reply", author: author, text: "Nice")
        let moment = Moment(id: "p", author: author, text: "A walk", time: "10:00", comments: [comment], likedBySelf: true)
        var events: [String] = []
        let card = MomentCardView(moment: moment, onOpen: { events.append("open") }, onLike: { events.append("unlike") },
                                  onComment: { events.append("comment") }, onSelectComment: { events.append($0.id) },
                                  appearance: .feed)
        let view = try card.inspect()
        let liked = try view.find(button: "已赞")
        let brand = FlareColors.of(.light, brand: .violet).primaryText
        XCTAssertEqual(try liked.find(text: copy.momentLiked).attributes().foregroundColor(), brand)
        let heart = try liked.find(ViewType.Image.self)
        XCTAssertEqual(try heart.actualImage().name(), flareIconSymbol("heart"))
        XCTAssertEqual(try heart.foregroundColor(), brand)
        XCTAssertEqual(try liked.accessibilityHint().string(), copy.unlike)
        XCTAssertThrowsError(try view.find(text: copy.unlike))
        XCTAssertThrowsError(try view.find(button: "10:00"))
        try liked.tap()
        let commentButton = try view.find(button: copy.comment)
        XCTAssertNoThrow(try commentButton.find(ViewType.Shape.self))
        try commentButton.tap()
        try view.find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.copy.momentReplyToComment(self.author.name, comment.text)
        }).tap()
        try view.find(button: "A walk").tap()
        XCTAssertEqual(events, ["unlike", "comment", "reply", "open"])
    }

    @MainActor
    func testImageOnlyPostUsesTimeForDetailAndImageForPreview() throws {
        let moment = Moment(id: "p", author: author, images: [GridImage(alt: "View")], time: "Yesterday")
        var events: [String] = []
        let card = MomentCardView(moment: moment, onOpen: { events.append("open") },
                                  onOpenImage: { events.append("preview \($0)") }, appearance: .feed)
        let view = try card.inspect()
        try view.find(button: "Yesterday").tap()
        try view.find(ImageGridView.self).find(ViewType.Color.self).callOnTapGesture()
        XCTAssertEqual(events, ["open", "preview 0"])
    }
}
