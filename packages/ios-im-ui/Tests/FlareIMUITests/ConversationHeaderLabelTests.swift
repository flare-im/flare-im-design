import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// Batch 2b: the header's default actions and member count speak the strings table (K8), a More
/// menu that would hold one action becomes that action (K3), and the inbox keeps the host's order (K8).
final class ConversationHeaderLabelTests: XCTestCase {
    private let s = FlareStrings()

    func testDefaultActionsShowTheStringsTableWordsAndHostLabelsShowAsGiven() {
        let direct = resolveConversationHeaderActions(identity: ConversationIdentity(id: "u1", title: "Ada"))
        XCTAssertEqual(direct.map { ConversationHeaderView.localizedLabel($0, kind: .direct, strings: s) },
                       [s.conversationHeaderSearch, s.conversationHeaderAudioCall, s.conversationHeaderVideoCall,
                        s.conversationHeaderShare, s.conversationHeaderDetails])
        let group = resolveConversationHeaderActions(identity: ConversationIdentity(id: "g1", title: "Room", kind: .group))
        XCTAssertEqual(group.map { ConversationHeaderView.localizedLabel($0, kind: .group, strings: s) },
                       [s.conversationHeaderSearch, s.conversationHeaderAudioCall, s.conversationHeaderVideoCall,
                        s.conversationHeaderAddMember, s.conversationHeaderShare, s.conversationHeaderDetails])
        XCTAssertEqual([s.conversationHeaderSearch, s.conversationHeaderAudioCall, s.conversationHeaderVideoCall,
                        s.conversationHeaderAddMember, s.conversationHeaderShare, s.conversationHeaderDetails],
                       ["查找聊天记录", "发起语音通话", "发起视频通话", "添加成员", "分享会话", "聊天详情"])

        // A host label, or a default id whose label the host changed, is never replaced.
        let renamed = ConversationHeaderAction(id: "search", label: "Find in chat")
        XCTAssertEqual(ConversationHeaderView.localizedLabel(renamed, kind: .direct, strings: s), "Find in chat")
        let groupShareOnDirect = ConversationHeaderAction(id: "share", label: "Share conversation")
        XCTAssertEqual(ConversationHeaderView.localizedLabel(groupShareOnDirect, kind: .direct, strings: s), "Share conversation",
                       "only the default of the conversation's own kind is translated")
        let english = FlareStrings { copy in
            copy.conversationHeaderSearch = "Search messages"
        }
        XCTAssertEqual(ConversationHeaderView.localizedLabel(direct[0], kind: .direct, strings: english), "Search messages")
    }

    @MainActor
    func testTheRenderedHeaderCarriesNoEnglishDefaultNames() throws {
        let header = ConversationHeaderView(identity: ConversationIdentity(id: "g1", title: "Room", kind: .group), onAction: { _ in })
        let view = try header.inspect()
        let labels = view.findAll(ViewType.Button.self).compactMap { try? $0.accessibilityLabel().string() }
        XCTAssertTrue(labels.contains(s.conversationHeaderSearch), "\(labels)")
        for english in ["Search messages", "Start audio call", "Start video call", "Add member", "Share conversation", "Conversation details"] {
            XCTAssertFalse(labels.contains(english), "\(english) in \(labels)")
        }
    }

    @MainActor
    func testIdentityOmitsAvatarAndPresenceAndKeepsTypingAndGroupCount() throws {
        for status in [FlarePresence.online, .offline, .busy, .away] {
            let identity = ConversationIdentity(id: "u1", title: "Ada", presence: status, memberCount: 2)
            let view = try ConversationHeaderView(identity: identity).inspect()
            XCTAssertNoThrow(try view.find(text: "Ada"))
            XCTAssertThrowsError(try view.find(AvatarView.self))
            XCTAssertEqual(ConversationHeaderView.subtitle(identity, strings: s), "")
        }
        let group = ConversationIdentity(id: "g1", title: "Room", kind: .group, memberCount: 8)
        XCTAssertEqual(ConversationHeaderView.subtitle(group, strings: s), s.memberCount(8))
        let typing = ConversationIdentity(id: "g1", title: "Room", kind: .group, memberCount: 8, typingText: "Ada 正在输入")
        XCTAssertEqual(ConversationHeaderView.subtitle(typing, strings: s), "Ada 正在输入")
    }

    // MARK: K3 — a sole overflow action

    private func header(overflow: [ConversationHeaderAction], dispatched: @escaping (String) -> Void) -> ConversationHeaderView {
        ConversationHeaderView(
            identity: ConversationIdentity(id: "u1", title: "Ada"),
            configuration: ConversationHeaderConfiguration(replaceDefaults: true),
            actions: overflow,
            onAction: { dispatched($0.id) })
    }

    func testOnlyASingleOverflowActionTakesTheMoreButton() {
        let details = ConversationHeaderAction(id: "details", label: "Conversation details", placement: .overflow)
        let report = ConversationHeaderAction(id: "report", label: "举报", placement: .overflow)
        XCTAssertEqual(ConversationHeaderView.soleOverflowAction([details])?.id, "details")
        XCTAssertNil(ConversationHeaderView.soleOverflowAction([details, report]))
        XCTAssertNil(ConversationHeaderView.soleOverflowAction([]))
    }

    @MainActor
    func testTheMoreButtonPerformsASoleOverflowActionUnderItsOwnName() throws {
        var dispatched: [String] = []
        let details = ConversationHeaderAction(id: "details", label: "Conversation details", placement: .overflow)
        let view = try header(overflow: [details], dispatched: { dispatched.append($0) }).inspect()
        // 一个动作就不该是菜单。菜单触发器现在是 kit 自绘的按钮(系统 Menu 有 ~250pt 最小宽),
        // 所以判据从「没有 Menu」(自绘之后恒真,等于空过)改成「没有那个叫『更多会话操作』的触发器」。
        XCTAssertThrowsError(
            try view.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.conversationHeaderMoreActions }),
            "one action dispatches directly; it is not behind a menu trigger")
        let more = try view.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.conversationHeaderDetails })
        XCTAssertEqual(try more.labelView().find(ViewType.Image.self).actualImage().name(), flareIconMap["more"],
                       "the glyph stays more")
        try more.tap()
        XCTAssertEqual(dispatched, ["details"])

        let report = ConversationHeaderAction(id: "report", label: "举报", placement: .overflow)
        let two = try header(overflow: [details, report], dispatched: { _ in }).inspect()
        XCTAssertNoThrow(try two.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.s.conversationHeaderMoreActions }))
    }

    @MainActor
    func testADisabledSoleOverflowActionIsADisabledButton() throws {
        let locked = ConversationHeaderAction(id: "export", label: "导出", placement: .overflow, enabled: false, disabledReason: "仅群主")
        let view = try header(overflow: [locked], dispatched: { _ in }).inspect()
        let more = try view.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == "导出" })
        XCTAssertTrue(more.isDisabled())
    }

    // MARK: K8 — host order

    @MainActor
    func testTheListRendersRowsInTheHostOrderAndKeepsThePinMark() throws {
        let items = [
            ConversationRowData(id: "c1", title: "Latest", pinned: false),
            ConversationRowData(id: "c2", title: "Pinned later", pinned: true),
            ConversationRowData(id: "c3", title: "Older", pinned: false),
        ]
        let texts = try ConversationListView(items: items).inspect().findAll(ViewType.Text.self).compactMap { try? $0.string() }
        let order = ["Latest", "Pinned later", "Older"].map { texts.firstIndex(of: $0) }
        XCTAssertFalse(order.contains(nil), "\(texts)")
        XCTAssertEqual(order.compactMap { $0 }, order.compactMap { $0 }.sorted(), "rows are not re-sorted pinned first: \(texts)")
        let pins = try ConversationListView(items: items).inspect().findAll(ViewType.Image.self)
            .compactMap { try? $0.actualImage().name() }.filter { $0 == "pin" }
        XCTAssertEqual(pins.count, 1, "the pinned row keeps its pin mark")
    }
}
