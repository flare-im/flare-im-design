import SwiftUI
import XCTest
import FlareIMUI

#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

final class ConversationRowLayoutTests: XCTestCase {
    @MainActor
    func testSelectedAndMutedRowsKeepTheirDesktopHeight() {
        let item = ConversationRowData(id: "group", title: "周末徒步小队", preview: "明天几点出发？",
                                       timestampLabel: "09:43", unreadCount: 123, muted: true, kind: .group)
        for active in [false, true] {
            let row = ConversationRowView(item: item, active: active, compact: true)
            XCTAssertEqual(size(of: row.dynamicTypeSize(.large)).height,
                           FlareSizes.conversationRowDesktopHeight, accuracy: 0.5)
        }
    }

    @MainActor
    func testLongPressActionsKeepTheSameRowSize() {
        let item = ConversationRowData(id: "chat", title: "项目交付协调与进度评审", preview: "明天再看最新的稿件")
        let standard = ConversationRowView(item: item, onSelect: { _ in }, compact: false)
        let withMenu = ConversationRowView(item: item, onSelect: { _ in }, onLongPress: { _ in }, compact: false)

        XCTAssertEqual(size(of: withMenu.dynamicTypeSize(.large)), size(of: standard.dynamicTypeSize(.large)))
        XCTAssertEqual(size(of: withMenu.dynamicTypeSize(.accessibility3)), size(of: standard.dynamicTypeSize(.accessibility3)))
    }

    @MainActor
    func testAccessibilityTypeStacksMetadataBelowThePreview() {
        let row = ConversationRowView(item: ConversationRowData(
            id: "conversation",
            title: "项目交付协调与进度评审",
            preview: "下周再看一遍最新的设计稿和支持文档",
            timestampLabel: "Yesterday at 21:48",
            unreadCount: 123,
            mentioned: true
        ), compact: false)
        let withoutMetadata = ConversationRowView(item: ConversationRowData(
            id: "conversation",
            title: "项目交付协调与进度评审",
            preview: "下周再看一遍最新的设计稿和支持文档"
        ), compact: false)

        let standard = size(of: row.dynamicTypeSize(.large))
        let accessible = size(of: row.dynamicTypeSize(.accessibility3))
        let accessibleWithoutMetadata = size(of: withoutMetadata.dynamicTypeSize(.accessibility3))

        XCTAssertEqual(standard.height, FlareSizes.conversationRowMobileHeight, accuracy: 0.5)
        XCTAssertLessThanOrEqual(accessible.width, 320.5)
        XCTAssertGreaterThanOrEqual(accessible.height - accessibleWithoutMetadata.height, 32)
    }

    @MainActor
    private func size(of view: some View) -> CGSize {
        let proposed = CGSize(width: 320, height: 1_000)
        #if canImport(AppKit)
        return NSHostingController(rootView: view).sizeThatFits(in: proposed)
        #else
        return UIHostingController(rootView: view).sizeThatFits(in: proposed)
        #endif
    }
}
