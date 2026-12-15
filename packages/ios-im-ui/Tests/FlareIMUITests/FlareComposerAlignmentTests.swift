import XCTest
import SwiftUI
import ViewInspector
@testable import FlareIMUI

@MainActor
final class FlareComposerAlignmentTests: XCTestCase {
    func testSelectionChecksRawEmojiTextAndNativeRange() {
        let range = NSRange(location: 1, length: 2)
        let saved = FlareComposerSelection(text: "[ok]ab", rendered: "♦ab", range: range)
        XCTAssertEqual(saved.restored(text: "[ok]ab", rendered: "♦ab"), range)
        XCTAssertNil(saved.restored(text: "[no]ab", rendered: "♦ab"))
        XCTAssertNil(saved.restored(text: "[ok]ab", rendered: "[ok]ab"))
        XCTAssertNil(FlareComposerSelection(text: "a", rendered: "a", range: range).restored(text: "a", rendered: "a"))
    }

    func testStickerIsNotActionableBeforeFirstFrame() throws {
        let pack = try XCTUnwrap(FlareEmojiStickerCatalog.shared.loadedStickerPacks().first)
        let page = FlareEmojiStickerPicker.StickerPage(pack: pack, catalog: .shared) { _, _ in XCTFail("No frame") }
        let tile = try page.inspect().find(ViewType.Button.self)
        XCTAssertTrue(tile.isDisabled())
        XCTAssertThrowsError(try tile.tap())
        XCTAssertEqual(try tile.accessibilityHint().string(), "")
    }
}
