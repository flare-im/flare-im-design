import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ContactCardTests: XCTestCase {
    private let strings = FlareStrings()

    @MainActor
    func testPersonalCardUsesTheAllowedSourceAndFooterDisclosure() throws {
        let card = FlareCardContent(title: "Ann", subtitle: "private-handle", sourceLabel: "Team", userId: "a")
        var opened: [String] = []
        let view = try MessageContentView(content: card, onCardOpen: { opened.append($0) }).onSurface(.card).inspect()
        XCTAssertNoThrow(try view.find(text: "Ann"))
        XCTAssertNoThrow(try view.find(text: "Team"))
        XCTAssertThrowsError(try view.find(text: "private-handle"))
        let footer = try view.find(text: strings.cardPersonal).parent().hStack()
        XCTAssertNoThrow(try footer.find(FlareIconImage.self))
        try view.find(ViewType.Button.self).tap()
        XCTAssertEqual(opened, ["a"])
    }

    @MainActor
    func testGroupNeverExposesProfileOrMediaActions() throws {
        let card = FlareCardContent(title: "Team", subtitle: "group", userId: "g", kind: .group)
        XCTAssertNil(card.userId)
        let view = try MessageContentView(content: card, onMediaAction: { _ in XCTFail() },
                                      onCardOpen: { _ in XCTFail() }).inspect()
        XCTAssertNoThrow(try view.find(text: "Team"))
        XCTAssertNoThrow(try view.find(text: strings.cardGroupReadOnly))
        XCTAssertThrowsError(try view.find(text: "group"))
        XCTAssertThrowsError(try view.find(FlareIconImage.self))
        XCTAssertThrowsError(try view.find(ViewType.Button.self))
        let direct = ContactMessageView(name: "Team", userId: "g", kind: .group, onOpen: { _ in XCTFail() })
        XCTAssertThrowsError(try direct.inspect().find(ViewType.Button.self))
    }

    @MainActor
    func testMissingIdentifierUnknownTypeAndSelectionStayReadOnly() throws {
        let cases = [FlareCardContent(title: "Ann", kind: .personal),
                     FlareCardContent(title: "Ann", userId: "  "),
                     FlareCardContent(title: "Ann", userId: "a", kind: .unknown)]
        for card in cases {
            let view = try MessageContentView(content: card, onMediaAction: { _ in XCTFail() },
                                          onCardOpen: { _ in XCTFail() }).inspect()
            XCTAssertThrowsError(try view.find(ViewType.Button.self))
            XCTAssertThrowsError(try view.find(FlareIconImage.self))
            XCTAssertThrowsError(try view.find(text: strings.cardGroupReadOnly))
            XCTAssertEqual(view.findAll(ViewType.Text.self, where: { try $0.string() == strings.cardPersonal }).count, card.kind == .personal ? 1 : 0)
        }
        let selected = MessageContentView(content: FlareCardContent(title: "Ann", userId: "a"),
                                           onCardOpen: { _ in XCTFail() }, selectionMode: true)
        XCTAssertThrowsError(try selected.inspect().find(FlareIconImage.self))
    }

    @MainActor
    func testGenericFallbackKeepsItsOwnSummaryAndNoContactFooter() throws {
        let view = try MessageContentView(content: FlareCardContent(title: "Event", subtitle: "Notes")).inspect()
        XCTAssertNoThrow(try view.find(text: "Notes"))
        XCTAssertThrowsError(try view.find(text: strings.cardPersonal))
        XCTAssertThrowsError(try view.find(text: strings.cardGroupReadOnly))
    }

    @MainActor
    func testAvatarRejectsLocalFilesAndUsesTheCardSize() throws {
        for path in ["file:///private/a.jpg", "cache/pic", "http:80", "data:image/png;base64,AAAA"] {
            let card = ContactMessageView(name: "Ann", avatarUrl: path)
            XCTAssertNil(try card.inspect().find(AvatarView.self).actualView().photoURL)
        }
        let card = ContactMessageView(name: "Ann", avatarUrl: "https://cdn.example.com/a.jpg")
        let avatar = try card.inspect().find(AvatarView.self)
        XCTAssertEqual(try avatar.actualView().photoURL, URL(string: "https://cdn.example.com/a.jpg"))
        XCTAssertEqual(try avatar.zStack().fixedFrame().width, FlareSizes.componentPersonalCardAvatarSize)
        XCTAssertEqual(try avatar.zStack().fixedFrame().height, FlareSizes.componentPersonalCardAvatarSize)
    }

    @MainActor
    func testOnlyAnOutgoingRequestShowsTheCardPendingNotice() throws {
        let copy = FlareAppStrings.zhCN
        for relation in [FlareRelationState.pendingOut, .pendingIn, .none, .friends, .blocked] {
            let bar = try RelationActionBarView(relation: relation, capabilities: .init(add: true),
                                                pendingText: copy.cardRequested).inspect()
            if relation == .pendingOut {
                XCTAssertNoThrow(try bar.find(text: copy.cardRequested))
                XCTAssertThrowsError(try bar.find(text: strings.relationActionBarPending))
                XCTAssertThrowsError(try bar.find(button: strings.relationActionBarAdd))
            } else {
                XCTAssertThrowsError(try bar.find(text: copy.cardRequested))
            }
        }
    }

    @MainActor
    func testProfileContextPreservesSignatureAndDoesNotAddActions() throws {
        let contact = Contact(id: "a", name: "Ann", signature: "Hello")
        let copy = FlareAppStrings.zhCN
        let source = copy.cardSharedBy(name: "Ivy")
        let profile = try FlareContactDetail(contact: contact, contextLines: [copy.cardIsMe, source]).inspect()
        for line in [copy.cardIsMe, source, "Hello"] { XCTAssertNoThrow(try profile.find(text: line)) }
        XCTAssertThrowsError(try profile.find(ViewType.Button.self))
        XCTAssertThrowsError(try FlareContactDetail(contact: contact).inspect().find(text: copy.cardIsMe))
    }

    #if os(macOS)
    @MainActor
    func testQuotedTimelineCardCapsTheOuterShellAndShrinksInNarrowWindows() {
        _ = NSApplication.shared
        let card = FlareCardContent(title: String(repeating: "Ann ", count: 12), userId: "a")
        let view = MessageContentView(content: card, onCardOpen: { _ in }).onSurface(.card)
            .environment(\.flareMessageCardQuote, AnyView(Text("Quote").frame(maxWidth: .infinity)))
        let host = NSHostingController(rootView: view)
        let full = host.sizeThatFits(in: CGSize(width: 500, height: 1_000))
        let narrow = host.sizeThatFits(in: CGSize(width: 160, height: 1_000))
        XCTAssertEqual(full.width, FlareSizes.componentPersonalCardWidth, accuracy: 0.5)
        XCTAssertEqual(narrow.width, 160, accuracy: 0.5)
        XCTAssertGreaterThan(narrow.height, full.height)
    }
    #endif
}
