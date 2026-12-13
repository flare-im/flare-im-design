import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ConversationFilterTests: XCTestCase {
    func testSharedConversationFilterVectors() throws {
        struct Row: Decodable {
            let id: String
            let unreadCount: Int
            let mentioned: Bool
            let muted: Bool
        }
        struct Vector: Decodable {
            let id: String
            let filter: String
            let retainedId: String?
            let expected: [String]
        }
        struct Fixture: Decodable {
            let rows: [Row]
            let cases: [Vector]
        }
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/conversation-filter-vectors.json")
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        XCTAssertFalse(fixture.cases.isEmpty)
        let rows = fixture.rows.map {
            ConversationRowData(id: $0.id, title: $0.id, unreadCount: $0.unreadCount,
                                muted: $0.muted, mentioned: $0.mentioned)
        }
        for vector in fixture.cases {
            let filter = try XCTUnwrap(FlareConversationFilter(rawValue: vector.filter), vector.id)
            let filtered = filterConversations(rows, filter: filter, retainedId: vector.retainedId)
            XCTAssertEqual(filtered.map(\.id), vector.expected, vector.id)
        }
    }

    @MainActor
    func testScreenHeaderStatusIsOptionalAndKeepsTheAction() throws {
        let s = FlareAppStrings.forEnglish(false)
        let header = ScreenHeaderView(title: s.navChats, statusText: s.shellSyncing, actions: {
            Button(s.shellNew) {}
        })
        let row = try header.inspect().hStack()
        XCTAssertEqual(try row.find(text: s.shellSyncing).string(), s.shellSyncing)
        XCTAssertNoThrow(try row.find(button: s.shellNew))
        let idle = ScreenHeaderView(title: s.navChats)
        XCTAssertThrowsError(try idle.inspect().find(text: s.shellSyncing))
    }
}
