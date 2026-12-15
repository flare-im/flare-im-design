import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class EmojiRecentTests: XCTestCase {
    private struct Vectors: Decodable {
        let max: Int
        let cases: [Insertion]
        let visibleCases: [Visibility]

        struct Insertion: Decodable {
            let id: String
            let recent: [String]
            let key: String
            let expected: [String]
        }

        struct Visibility: Decodable {
            let id: String
            let recent: [String]
            let available: [String]
            let expected: [String]
        }
    }

    func testEverySharedRecentAndVisibilityCase() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/emoji-recent-vectors.json")
        let vectors = try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
        XCTAssertEqual(flareEmojiRecentMax, vectors.max)
        XCTAssertGreaterThanOrEqual(vectors.cases.count, 5)
        XCTAssertGreaterThanOrEqual(vectors.visibleCases.count, 2)
        for item in vectors.cases {
            XCTAssertEqual(flareRecordEmojiUse(item.recent, key: item.key), item.expected, item.id)
        }
        for item in vectors.visibleCases {
            XCTAssertEqual(flareVisibleRecentEmoji(item.recent, available: item.available), item.expected, item.id)
        }
    }

    @MainActor
    func testComposerPickerShowsBothTabsAndHandsCloseToHost() throws {
        var closes = 0
        let picker = FlareEmojiStickerPicker(onClose: { closes += 1 })
        let tree = try picker.inspect()
        XCTAssertNoThrow(try tree.find(text: FlareStrings().composerEmoji))
        XCTAssertNoThrow(try tree.find(text: FlareStrings().sticker))
        XCTAssertEqual(try tree.vStack().fixedHeight(), FlareSizes.componentEmojiPanelHeight)
        XCTAssertNoThrow(try tree.find(text: FlareStrings().emojiAll))
        let close = try tree.find(IconButtonView.self).find(ViewType.Button.self)
        XCTAssertEqual(try close.accessibilityLabel().string(), FlareStrings().emojiPanelCollapse)
        try close.tap()
        XCTAssertEqual(closes, 1)
    }

    @MainActor
    func testRecentGridSkipsMissingAssetsAndDoesNotReorderBetweenTaps() throws {
        var saved = ["retired", "two_hearts", "hundred_points"]
        func open() -> FlareEmojiStickerPicker {
            FlareEmojiStickerPicker(recentEmojiKeys: saved, onInsertEmoji: { key in
                saved = flareRecordEmojiUse(saved, key: key)
            })
        }
        func recentRow(_ picker: FlareEmojiStickerPicker) throws -> InspectableView<ViewType.LazyVGrid> {
            let results = try picker.inspect().find(FlareEmojiStickerPicker.EmojiResults.self)
            return try results.find(ViewType.LazyVGrid.self, traversal: .depthFirst)
        }
        let picker = open()
        XCTAssertNoThrow(try picker.inspect().find(SearchBarView.self))
        XCTAssertNoThrow(try picker.inspect().find(text: FlareStrings().emojiRecent))
        XCTAssertEqual(try recentRow(picker).findAll(ViewType.Button.self).count, 2)
        try recentRow(picker).find(ViewType.Button.self, skipFound: 1).tap()
        XCTAssertEqual(saved, ["hundred_points", "retired", "two_hearts"])
        let reopened = open()
        try recentRow(picker).find(ViewType.Button.self).tap()
        XCTAssertEqual(saved.first, "two_hearts")
        try recentRow(reopened).find(ViewType.Button.self).tap()
        XCTAssertEqual(saved.first, "hundred_points")
    }

    @MainActor
    func testSearchMatchesChineseAndEnglishKeysAndHidesRecentsUntilCleared() throws {
        var inserted: [String] = []
        func results(_ term: String) -> FlareEmojiStickerPicker.EmojiResults {
            .init(query: term, recent: ["two_hearts"], catalog: .shared, onInsert: { inserted.append($0) })
        }
        for term in ["一百分", "  HUNDRED_pOin  "] {
            let tree = try results(term).inspect()
            XCTAssertNoThrow(try tree.find(text: FlareStrings().emojiSearchResults))
            XCTAssertThrowsError(try tree.find(text: FlareStrings().emojiAll))
            XCTAssertThrowsError(try tree.find(text: FlareStrings().emojiRecent))
            XCTAssertEqual(tree.findAll(ViewType.Button.self).count, 1)
            try tree.find(ViewType.Button.self).tap()
        }
        XCTAssertEqual(inserted, ["hundred_points", "hundred_points"])
        let empty = try results("not_a_catalog_key").inspect()
        XCTAssertThrowsError(try empty.find(text: FlareStrings().emojiSearchResults))
        XCTAssertNoThrow(try empty.find(text: FlareStrings().noMatchingEmoji))
        XCTAssertTrue(empty.findAll(ViewType.Button.self).isEmpty)
        XCTAssertNoThrow(try results(" \n ").inspect().find(text: FlareStrings().emojiRecent))
    }

    @MainActor
    func testStickerHintStaysOutsideScrollingContentAndButtonsEmitPackAndStickerIds() throws {
        let packs = FlareEmojiStickerCatalog.shared.loadedStickerPacks()
        XCTAssertFalse(packs.isEmpty)
        for pack in packs {
            let first = try XCTUnwrap(pack.stickerIds.first)
            var sent: [String] = []
            let page = FlareEmojiStickerPicker.StickerPage(pack: pack, catalog: .shared) { sent = [$0, $1] }
            let tree = try page.inspect()
            XCTAssertEqual(try tree.find(ViewType.VStack.self).text(0).string(), FlareStrings().stickerTapToSend)
            let tile = try tree.find(ViewType.ScrollView.self).find(FlareEmojiStickerPicker.StickerTile.self).actualView()
            let pending = try tile.inspect().find(ViewType.Button.self)
            XCTAssertTrue(pending.isDisabled())
            XCTAssertThrowsError(try pending.tap())
            XCTAssertTrue(sent.isEmpty)
            let frame = tile.source.data.map { flareDecodeAnimatedData($0, firstFrameOnly: true) }
                ?? flareDecodeAnimatedFile(url: tile.source.url, firstFrameOnly: true)
            let button = try tile.button(frameReady: frame?.frames.first != nil).inspect().find(ViewType.Button.self)
            XCTAssertEqual(try button.accessibilityHint().string(), FlareStrings().stickerTapToSend)
            try button.tap()
            XCTAssertEqual(sent, [pack.id, first])
            let blocked = FlareEmojiStickerPicker.StickerPage(pack: pack, catalog: .shared, onSend: nil)
            let blockedTile = try blocked.inspect().find(FlareEmojiStickerPicker.StickerTile.self).actualView()
            let unavailable = try blockedTile.button(frameReady: true).inspect().find(ViewType.Button.self)
            XCTAssertTrue(unavailable.isDisabled())
            XCTAssertThrowsError(try unavailable.tap())
        }
    }
}
