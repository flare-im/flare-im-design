import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class MessagePointerTests: XCTestCase {
    private let strings = FlareStrings()
    private let message = FlareMessageData(id: "row", senderId: "other", senderName: "Pat",
                                         content: FlareTextContent("hello"), reactions: [
                                            ReactionGroup(emoji: "👍", count: 2, reactedBySelf: true),
                                            ReactionGroup(emoji: "🎉", count: 1),
                                         ])

    private func actions(canReact: Bool = true, handlesReactions: Bool = true) -> MessagePointerActions {
        let snapshot = FlareMessageActionAvailability(canReply: true, canForward: true, canCopy: true, canEdit: true,
                                                      canDelete: true, canRecall: true, canReact: canReact)
        let source = FlareMessageMenuSource(availability: { _ in snapshot }, hiddenActions: ["mark"],
                                            extraActions: { _ in [.init(id: "extra", label: "Extra",
                                                                        icon: "more", enabled: false)] },
                                            perform: { _, _ in XCTFail() })
        return MessagePointerActions(source: source, message: message, strings: strings, handlesReactions: handlesReactions)
    }

    func testReactionsRequireBothPermissionAndHandlerAndFollowTheQuickSection() {
        XCTAssertEqual(actions().sections.map { $0.map(\.id) },
                       [["reply", "forward", "copy", MessagePointerActions.reactionsID],
                        ["edit", "extra"], ["recall", "deleteSelf"]])
        XCTAssertEqual(message.selectedReactions, ["👍"])
        for restricted in [actions(canReact: false), actions(handlesReactions: false)] {
            XCTAssertFalse(restricted.canReact)
            XCTAssertTrue(restricted.canReply)
            XCTAssertEqual(restricted.sections.first?.map(\.id), ["reply", "forward", "copy"])
        }
    }

    func testPointerKeyboardOrderSkipsDisabledRowsAndWrapsAcrossDanger() {
        let items = actions().items
        XCTAssertEqual(NavigationRailMenuKey.down.resolve(items: items, active: "edit"), .focus("recall"))
        XCTAssertEqual(NavigationRailMenuKey.up.resolve(items: items, active: "recall"), .focus("edit"))
        XCTAssertEqual(NavigationRailMenuKey.down.resolve(items: items, active: "deleteSelf"), .focus("reply"))
        XCTAssertEqual(NavigationRailMenuKey.enter.resolve(items: items, active: "reply"), .select("reply"))
        XCTAssertEqual(NavigationRailMenuKey.escape.resolve(items: items, active: nil), .dismiss)
    }

    func testToolsStayOutsideTheBubbleAndKeepMoreOnEitherSide() {
        for width in [CGFloat(360), 600, 900] {
            for left in [true, false] {
                let room = width == 360 ? 52.0 : 200.0
                let rect = CGRect(x: left ? room : 0, y: 8, width: width - room, height: 44)
                let layout = MessageToolsLayout(bubble: rect, size: CGSize(width: width, height: 60),
                                                placeLeft: left, canReact: true, canReply: true)
                XCTAssertEqual(layout.expanded, width != 360)
                XCTAssertEqual(layout.side, 34)
                let half = layout.side * (layout.expanded ? 3 : 1) / 2 + 1
                XCTAssertEqual(left ? rect.minX - layout.center.x - half : layout.center.x - half - rect.maxX, 8)
                if left { XCTAssertLessThanOrEqual(layout.center.x + half, rect.minX) }
                else { XCTAssertGreaterThanOrEqual(layout.center.x - half, rect.maxX) }
                XCTAssertGreaterThanOrEqual(layout.center.x - half, 0)
                XCTAssertLessThanOrEqual(layout.center.x + half, width)
            }
        }
    }

    func testPointerSurfacesFitAtTheBottomOfAShortWindow() {
        let size = CGSize(width: 320, height: 220)
        let point = CGPoint(x: 310, y: 210)
        func surface(strip: Bool = false, picker: Bool = false) -> MessagePopupLayout {
            MessagePopupLayout(size: size, point: point, actions: actions(), strip: strip, picker: picker, scale: 1)
        }
        XCTAssertEqual(surface().width, FlareSizes.componentMessageContextMenuWidth)
        XCTAssertEqual(surface().height, size.height)
        XCTAssertEqual(surface(picker: true).width, FlareSizes.componentMessageReactionPickerWidth)
        XCTAssertEqual(surface(strip: true).width, FlareSizes.touchTargetMin * CGFloat(flareQuickReactions.count))
        for layout in [surface(), surface(picker: true), surface(strip: true)] {
            let frame = CGRect(x: layout.center.x - layout.width / 2, y: layout.center.y - layout.height / 2,
                               width: layout.width, height: layout.height)
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(frame))
        }
    }

    @MainActor
    func testReactionRowOpensPickerAndEscapeReturnsBeforeClosing() throws {
        var choosing = false
        var closed = 0
        var chosen: [String] = []
        let menu = MessagePointerMenu(actions: actions(), selectedReactions: message.selectedReactions,
                                      onAction: { chosen.append($0) }, onReact: { chosen.append($0) },
                                      dismiss: { closed += 1 }, width: FlareSizes.componentMessageContextMenuWidth,
                                      height: 500, choosingReaction: Binding(get: { choosing }, set: { choosing = $0 }))
        try menu.inspect().find(button: strings.messageActionReactions).tap()
        XCTAssertTrue(choosing)
        XCTAssertTrue(chosen.isEmpty)
        XCTAssertEqual(try menu.inspect().findAll(ViewType.Text.self).compactMap { try? $0.string() }, flareQuickReactions)
        menu.handle(.escape)
        XCTAssertFalse(choosing)
        XCTAssertEqual(closed, 0)
        menu.handle(.escape)
        XCTAssertEqual(closed, 1)
        try menu.inspect().find(button: strings.messageActionReply).tap()
        XCTAssertEqual(chosen, ["reply"])
    }
}
