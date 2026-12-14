import XCTest
@testable import FlareIMUI

final class ConversationHeaderGroupingTests: XCTestCase {
    private let group = ConversationIdentity(id: "g1", title: "Product room", kind: .group)

    func testHeaderActionsResolveDefaultsCapabilitiesAndHostConfiguration() {
        let resolved = resolveConversationHeaderActions(
            identity: group,
            capabilities: ConversationHeaderCapabilities(availableActionIds: ["search", "addMember", "share", "task", "pin"]),
            configuration: ConversationHeaderConfiguration(
                removeActionIds: ["share"],
                actionOverrides: [
                    ConversationHeaderAction(
                        id: "addMember", label: "Invite people", icon: "person.badge.plus",
                        placement: .add, order: 30, enabled: false, disabledReason: "Read only"
                    ),
                ]
            ),
            actions: [
                ConversationHeaderAction(id: "pin", label: "Pin", order: 5),
                ConversationHeaderAction(id: "task", label: "Create task", placement: .add, order: 40),
            ]
        )
        XCTAssertEqual(resolved.map(\.id), ["pin", "search", "addMember", "task"])
        XCTAssertFalse(resolved[2].enabled)
        XCTAssertEqual(resolved[2].label, "Invite people")
    }

    func testAdjacentMessagesRepeatIdentityExceptForNotices() {
        let messages = [
            message("1", "ivy", 1_000), message("2", "ivy", 2_000),
            message("3", "ivy", 400_000), message("4", "system", 401_000, system: true),
            FlareMessageData(id: "5", senderId: "ivy", senderName: "ivy", content: FlareTextContent("gone"),
                             lifecycle: FlareMessageLifecycle(mutation: .recalled)),
            message("6", "me", 403_000),
        ]
        let rows = messages.map { messageRowPresentation(message: $0, currentUserId: "me", groupConversation: true) }
        XCTAssertEqual(rows.map(\.showAvatar), [true, true, true, false, false, true])
        XCTAssertEqual(rows.map(\.reserveAvatarSpace), rows.map(\.showAvatar))
        XCTAssertEqual(rows.map(\.tail), rows.map(\.showAvatar))
        XCTAssertEqual(rows.map(\.showSenderName), [true, true, true, false, false, false])
        XCTAssertEqual(rows.last?.avatarPlacement, .trailing)
    }

    private func message(_ id: String, _ sender: String, _ time: Int64, system: Bool = false) -> FlareMessageData {
        FlareMessageData(
            id: id,
            senderId: sender,
            senderName: sender,
            content: system ? FlareNotificationContent("boundary") : FlareTextContent("hello"),
            sentAtMs: time
        )
    }
}
