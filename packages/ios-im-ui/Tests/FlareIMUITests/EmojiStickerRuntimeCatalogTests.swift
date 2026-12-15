import SwiftUI
import XCTest
@testable import FlareIMUI

final class EmojiStickerRuntimeCatalogTests: XCTestCase {
    override func tearDown() {
        FlareEmojiStickerCatalog.shared.clearRegisteredEmojiAssets()
        FlareEmojiStickerCatalog.shared.clearRegisteredStickerPacks()
        super.tearDown()
    }

    func testRuntimeEmojiSeparatesAnimatedURLAndStaticPreview() throws {
        let animated = URL(string: "https://cdn.example/user-wave.webp")!
        let preview = Data([1, 2, 3])
        let catalog = FlareEmojiStickerCatalog.shared
        catalog.registerEmojiAssets([
            FlareEmojiAssetRegistration(
                key: "user_wave", animatedURL: animated, staticPreviewData: preview,
                labels: ["en": "User wave", "zh-Hans": "用户挥手"]
            )
        ])

        XCTAssertTrue(catalog.hasEmojiKey("user_wave"))
        XCTAssertEqual(catalog.emojiImageURL("user_wave"), animated)
        XCTAssertEqual(catalog.emojiStaticPreviewData("user_wave"), preview)
        XCTAssertEqual(catalog.emojiLabel("user_wave", locale: "zh-CN"), "用户挥手")
        XCTAssertEqual(flareLoneEmojiPackKey(" [user_wave] "), "user_wave")
    }

    func testRuntimeStickerPackUsesStableProtocolIds() {
        let url = URL(fileURLWithPath: "/tmp/party.webp")
        let catalog = FlareEmojiStickerCatalog.shared
        catalog.registerStickerPacks([
            FlareStickerPackRegistration(
                id: "my_pack", title: "My Pack",
                stickers: [FlareStickerAssetRegistration(stickerId: "party", url: url, staticPreviewData: Data([9]))]
            )
        ])

        XCTAssertEqual(catalog.loadedStickerPacks().first { $0.id == "my_pack" }?.stickerIds, ["party"])
        XCTAssertEqual(catalog.stickerImageURL(stickerId: "party", packageId: "my_pack"), url)
        XCTAssertEqual(catalog.stickerStaticPreviewData(stickerId: "party", packageId: "my_pack"), Data([9]))
    }

    @MainActor
    func testSentPackEmojiAndStickerUseMessageStickerSize() {
        func size(_ view: some View) -> CGSize {
            let proposal = CGSize(width: 402, height: 800)
            #if canImport(AppKit)
            return NSHostingController(rootView: view).sizeThatFits(in: proposal)
            #else
            return UIHostingController(rootView: view).sizeThatFits(in: proposal)
            #endif
        }
        let side = FlareSizes.componentMessageStickerSize
        let box = CGSize(width: 120, height: 120)
        XCTAssertEqual(size(FlareEmojiPackMessage(emoji: "[grinning_face]")), box)
        XCTAssertEqual(size(FlareStickerPackMessage(stickerId: "party")), box)
        XCTAssertEqual(size(FlareStickerPackMessage(stickerId: "party", width: 400, height: 200)),
                       CGSize(width: side, height: side / 2))
        XCTAssertEqual(size(FlareStickerPackMessage(stickerId: "party", width: 240, height: 240)), box)
        XCTAssertEqual(size(FlareStickerPackMessage(stickerId: "party", width: 198, height: 150)),
                       CGSize(width: 99, height: 75))
        XCTAssertEqual(size(FlareStickerPackMessage(stickerId: "party", width: 80, height: 0)), box)
    }

    /// A sticker message plays its animation; the picker and previews keep the first frame.
    @MainActor
    func testAStickerMessagePlaysItsAnimation() {
        let drawn = String(describing: type(of: FlareStickerPackMessage(stickerId: "", url: "https://example.com/party.webp").body))
        XCTAssertTrue(drawn.contains("FlareAnimatedBundleImage"), drawn)
        XCTAssertFalse(drawn.contains("FlareStaticResourceImage"), drawn)
    }
}
