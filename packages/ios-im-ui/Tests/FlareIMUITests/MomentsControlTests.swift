import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Batch 4 P3 (G18): people and comments in a moment are controls only when the host handles them, names read
/// in the accessible primary text colour, and a cover without an image is a quiet neutral band.
final class MomentsControlTests: XCTestCase {
    private let s = FlareStrings()
    private let colors = FlareColors.of(.light, brand: .violet)
    private let moment = Moment(
        id: "m1", author: MomentAuthor(id: "u_lin", name: "林夏"), text: "周末去爬山", time: "10 分钟前",
        likes: [MomentLike(id: "u_zhou", name: "周屿"), MomentLike(id: "u_su", name: "苏晚晴")],
        comments: [MomentComment(id: "c1", author: MomentAuthor(id: "u_he", name: "何川"), text: "带上我")])

    @MainActor
    private func buttons(_ view: some View) throws -> [InspectableView<ViewType.Button>] {
        try view.inspect().findAll(ViewType.Button.self)
    }

    @MainActor
    private func button(_ view: some View, named name: String) throws -> InspectableView<ViewType.Button> {
        try view.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == name })
    }

    func testTheReplyNameComesFromTheStringsTable() {
        XCTAssertEqual(s.momentReplyToComment("何川", "带上我"), "回复 何川：带上我")
        XCTAssertEqual(FlareStrings { copy in
            copy.momentReplyToComment = { "Reply to \($0): \($1)" }
        }.momentReplyToComment("He", "me too"),
                       "Reply to He: me too")
    }

    @MainActor
    func testDetailShowsLocatedCommentOrEmptyCountWithoutTheFeedFold() throws {
        let located = try MomentCardView(moment: moment, focusCommentId: "c1", appearance: .detail).inspect()
        XCTAssertNoThrow(try located.find(text: s.momentCommentsTitle))
        XCTAssertNoThrow(try located.find(text: s.momentLocatedComment))
        XCTAssertNoThrow(try located.find(text: "1"))
        let empty = Moment(id: "m2", author: moment.author, text: String(repeating: "字", count: 281))
        let detail = try MomentCardView(moment: empty, appearance: .detail).inspect()
        XCTAssertNoThrow(try detail.find(text: s.momentNoComments))
        XCTAssertNoThrow(try detail.find(text: "0"))
        XCTAssertThrowsError(try detail.find(text: s.expand))
        let feed = try MomentCardView(moment: empty, appearance: .feed).inspect()
        XCTAssertNoThrow(try feed.find(text: s.expand))
        XCTAssertThrowsError(try feed.find(text: s.momentNoComments))
    }

    @MainActor
    func testLikeAndCommentStayVisibleBesideTheOwnerMenu() throws {
        var events: [String] = []
        let card = MomentCardView(moment: moment, canDelete: true,
                                  onLike: { events.append("like") },
                                  onComment: { events.append("comment") },
                                  onDelete: { events.append("delete") })
        try button(card, named: s.like).tap()
        try button(card, named: s.comment).tap()
        XCTAssertEqual(events, ["like", "comment"])
        XCTAssertNoThrow(try card.inspect().find(MomentActionPopoverView.self))
    }

    @MainActor
    func testFeedBodyAndEngagementKeysKeepTheirInsets() throws {
        let card = MomentCardView(moment: moment, onLike: {}, onComment: {}, appearance: .feed)
        let post = try card.inspect().vStack().vStack(1)
        let body = try post.find(text: "周末去爬山")
        XCTAssertEqual(try body.attributes().font().size(), 16)
        XCTAssertEqual(try body.flexFrame().minHeight, 27.2, accuracy: 0.01)
        let insets = try body.padding()
        XCTAssertEqual(insets.top, 14)
        XCTAssertEqual(insets.bottom, 13)
        for label in [s.like, s.comment] {
            let key = try button(card, named: label).labelView()
            XCTAssertEqual(try key.flexFrame().minHeight, 44)
            XCTAssertEqual(try key.padding(), EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
            XCTAssertEqual(try key.find(text: label).attributes().foregroundColor(), colors.textSecondary)
        }
    }

    func testThePopoverDrawsOnlyTheActionsTheHostHandles() {
        XCTAssertEqual(MomentActionPopoverView(onDelete: {}, onReport: {}).items(s).map(\.id), ["delete"])
        XCTAssertEqual(MomentActionPopoverView(onReport: {}).items(s).map(\.id), ["report"])
        XCTAssertTrue(MomentActionPopoverView().items(s).isEmpty)
        XCTAssertTrue(MomentCardView.folds(String(repeating: "字", count: 281)))
        XCTAssertTrue(MomentCardView.folds("1\n2\n3\n4\n5\n6\n7"))
        XCTAssertFalse(MomentCardView.folds("周末去爬山"))
    }

    @MainActor
    func testPeopleAndCommentsAreTextWhenTheHostDoesNothingWithThem() throws {
        let card = MomentCardView(moment: moment, onLike: {})
        let names = try buttons(card).compactMap { try? $0.labelView().find(ViewType.Text.self).string() }
        XCTAssertEqual(try buttons(card).count, 1, "only Like is a control: \(names)")
        XCTAssertThrowsError(try button(card, named: s.momentActions))
        XCTAssertNoThrow(try button(card, named: s.like))
        XCTAssertNoThrow(try card.inspect().find(text: "林夏"))
        XCTAssertNoThrow(try card.inspect().find(text: "周屿, "))
        XCTAssertTrue(try CommentThreadView(comments: moment.comments).inspect().findAll(ViewType.Button.self).isEmpty)
    }

    @MainActor
    func testHandledPeopleAndCommentsAreNamedControls() throws {
        var events: [String] = []
        let card = MomentCardView(moment: moment,
                                  onSelectAuthor: { events.append("author \($0)") },
                                  onSelectLiker: { events.append("liker \($0)") },
                                  onSelectComment: { events.append("comment \($0.id)") })
        let author = try card.inspect().find(ViewType.Button.self, where: { try $0.labelView().text().string() == "林夏" })
        try author.tap()
        let avatar = try card.inspect().find(ViewType.Button.self, where: { (try? $0.labelView().find(AvatarView.self)) != nil })
        XCTAssertTrue(try avatar.accessibilityHidden(), "the avatar repeats the name control")
        try button(card, named: "苏晚晴").tap()
        XCTAssertNoThrow(try button(card, named: "周屿"), "a liker is named without the separator")
        let row = try button(card, named: "回复 何川：带上我")
        try row.tap()
        let authorShortcut = try card.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == "何川" })
        XCTAssertTrue(try authorShortcut.accessibilityHidden(), "inside a row control the author name is a pointer shortcut")
        try authorShortcut.tap()
        XCTAssertEqual(events, ["author u_lin", "liker u_su", "comment c1", "author u_he"])
    }

    @MainActor
    func testAnAuthorHandlerAloneMakesTheCommentAuthorTheControl() throws {
        var opened: [String] = []
        let thread = CommentThreadView(comments: moment.comments, onSelectAuthor: { opened.append($0) })
        let author = try thread.inspect().find(ViewType.Button.self)
        XCTAssertFalse(try author.accessibilityHidden(), "with no row control the name is the control")
        XCTAssertEqual(try author.accessibilityLabel().string(), "何川")
        try author.tap()
        XCTAssertEqual(opened, ["u_he"])
        XCTAssertThrowsError(try thread.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == "回复 何川：带上我" }))
    }

    @MainActor
    func testNamesUseThePrimaryTextToken() throws {
        // In the dark theme the brand primary is too dark to read as text: the accessible token differs from it.
        let dark = FlareColors.of(.dark, brand: .violet)
        XCTAssertNotEqual(dark.primaryText, dark.primary, "the dark theme tells the two tokens apart")
        XCTAssertEqual(try MomentCardView.personName("林夏", colors: dark, size: FlareSizes.fontSizeXl, weight: .semibold)
                        .inspect().text().attributes().foregroundColor(), dark.primaryText)
        // The author is the row title, while likers use the accessible link colour.
        let card = MomentCardView(moment: moment)
        XCTAssertEqual(try card.inspect().find(text: "林夏").attributes().foregroundColor(), colors.textPrimary)
        XCTAssertEqual(try card.inspect().find(text: "周屿, ").attributes().foregroundColor(), colors.primaryText)
        let reply = MomentComment(id: "c2", author: MomentAuthor(id: "u_he", name: "何川"), text: "好", replyToName: "林夏")
        let line = try CommentThreadView.line(colors, reply, strings: s).inspect().text()
        XCTAssertEqual(s.momentReplyTo, "回复")
        XCTAssertEqual(try line.string(), "何川 \(s.momentReplyTo) 林夏：好")
        let attributes = try line.attributes()
        let replyStart = 2 + s.momentReplyTo.count + 2
        XCTAssertEqual(try attributes[0..<2].foregroundColor(), colors.primaryText, "the author")
        XCTAssertEqual(try attributes[replyStart..<(replyStart + 2)].foregroundColor(), colors.primaryText, "the person replied to")
        XCTAssertEqual(try attributes[(replyStart + 3)...].foregroundColor(), colors.textPrimary, "the comment text")
        let darkLine = try CommentThreadView.line(dark, reply, strings: s).inspect().text().attributes()
        XCTAssertEqual(try darkLine[0..<2].foregroundColor(), dark.primaryText)
    }

    @MainActor
    func testP164RemoteCoverRequiresAnHTTPSGrantWithoutCredentials() {
        func grant(_ value: String) -> URL? {
            MomentsCoverHeaderView(userId: "peer", name: "Peer", coverURL: value).remoteImage
        }
        XCTAssertEqual(grant(" https://example.org/photo.jpg  ")?.absoluteString, "https://example.org/photo.jpg")
        for invalid in ["  ", "file:///tmp/private.jpg", "https://user:secret@example.org/cover.jpg", "data:image/png,"] {
            XCTAssertNil(grant(invalid))
        }
        XCTAssertNil(PrivateRemoteImageView.session.configuration.urlCredentialStorage)
    }

    @MainActor
    func testLocalCoverPhotoUsesThePhotoLayoutAndCanBeReplaced() throws {
        var changes = 0
        let photo = MomentsCoverHeaderView(userId: "me", name: "June", coverImage: Image(systemName: "photo"),
                                           onEditCover: { changes += 1 })
        let view = try photo.inspect()
        XCTAssertNoThrow(try view.find(ViewType.LinearGradient.self))
        XCTAssertNoThrow(try view.find(text: "June").shadow())
        try view.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.changeCover)) != nil }).tap()
        XCTAssertEqual(changes, 1)
    }

    @MainActor
    func testACoverWithoutAnImageIsAQuietBand() throws {
        // No photo, no band to reserve: the header is the identity row and takes the height that row needs.
        // It used to reserve 140pt, which with the name pulled to the band's bottom-right left ~110pt empty.
        XCTAssertEqual(MomentsCoverHeaderView.coverHeight(hasImage: false), 0)
        XCTAssertEqual(MomentsCoverHeaderView.coverHeight(hasImage: true), FlareSizes.componentRichCardCompactWidth)
        let quiet = MomentsCoverHeaderView(userId: "u_lin", name: "林夏", signature: "产品设计")
        let view = try quiet.inspect()
        XCTAssertThrowsError(try view.find(ViewType.LinearGradient.self), "no brand gradient and no scrim")
        let name = try view.find(text: "林夏")
        XCTAssertEqual(try name.attributes().foregroundColor(), colors.textPrimary)
        XCTAssertEqual(try view.find(text: "产品设计").attributes().foregroundColor(), colors.textSecondary)
        XCTAssertThrowsError(try name.shadow(), "no text shadow without an image")
        XCTAssertThrowsError(try view.find(button: s.changeCover), "no cover handler, no change-cover control")
        XCTAssertTrue(try view.findAll(ViewType.Button.self).isEmpty, "no avatar handler, no avatar control")

        var edits = 0
        let photo = MomentsCoverHeaderView(userId: "u_lin", name: "林夏", coverURL: "https://cdn.example.com/cover.jpg",
                                           signature: "产品设计", onEditCover: { edits += 1 })
        let photoView = try photo.inspect()
        XCTAssertNoThrow(try photoView.find(ViewType.LinearGradient.self), "a photo keeps its scrim")
        XCTAssertEqual(try photoView.find(text: "林夏").attributes().foregroundColor(), colors.mediaOnStage)
        XCTAssertEqual(try photoView.find(text: "产品设计").attributes().foregroundColor(), colors.mediaOnStage)
        XCTAssertNoThrow(try photoView.find(text: "林夏").shadow())
        try photoView.find(ViewType.Button.self, where: { (try? $0.labelView().find(text: self.s.changeCover)) != nil }).tap()
        XCTAssertEqual(edits, 1)
    }
}
