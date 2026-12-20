import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

@MainActor
final class EphemeralMessageTests: XCTestCase {
    func testC126PhotoPreviewHasNoCaptionOrAlbumModeWhenLocked() throws {
        let item = FlareMediaUploadItem(id: "photo", name: "photo", state: .selected)
        let preview = ComposerMediaPreviewView(items: [item], kind: .images, caption: .constant(""),
                                              readOnce: .constant(true), onRemove: { _ in }, onCancel: {}, onSend: {})
        XCTAssertNoThrow(try preview.inspect().find(ViewType.Toggle.self))
        XCTAssertThrowsError(try preview.inspect().find(InputView.self))
        let photo = EphemeralMessageViewModel.Grant(body: .photo(Data()), expiresAt: 40_000, remainingMs: 36_000)
        XCTAssertEqual(photo.duration(now: 20_000), 20_000)
        XCTAssertEqual(photo.duration(now: 40_000), 0)
    }

    func testC127CountdownUsesShortestWindowAndAnIndependentEntry() {
        let composer = ComposerView(onBurnAfterRead: {}, actions: [], onAction: { _ in })
        XCTAssertEqual(composer.panelActions(.init()).map(\.id), ["burnAfterRead"])
        let grant = EphemeralMessageViewModel.Grant(body: .text("body"), expiresAt: 80_000, remainingMs: 30_000)
        XCTAssertEqual(grant.duration(now: 0), 10_000)
        XCTAssertEqual(grant.duration(now: 74_001), 5_999)
        XCTAssertEqual(grant.duration(now: 80_000), 0)
        let short = EphemeralMessageViewModel.Grant(body: .text("body"), expiresAt: 80_000, remainingMs: 55)
        XCTAssertEqual(short.duration(now: 0), 55)
    }

    func testC128LateGrantCannotReviveADismissedViewer() async {
        let viewer = EphemeralMessageViewModel()
        let started = expectation(description: "explicit open")
        let finished = expectation(description: "late grant")
        var continuation: CheckedContinuation<Void, Never>?
        viewer.open {
            await withCheckedContinuation { continuation = $0; started.fulfill() }
            finished.fulfill()
            return .init(body: .text("body"), expiresAt: FlareServerClock.nowMs() + 5000, remainingMs: 5000)
        }
        await fulfillment(of: [started], timeout: 2)
        viewer.open { XCTFail("duplicate grant"); return nil }
        viewer.close()
        continuation?.resume()
        await fulfillment(of: [finished], timeout: 2)
        XCTAssertFalse(viewer.isPresented)
        XCTAssertNil(viewer.seconds)
    }

    func testC128ExpiredAndActiveRowsHideUntrustedBodyFromEverySurface() {
        let strings = FlareStrings()
        for state in [FlareMessageEphemeralState.expired, .readOnce, .burnAfterRead] {
            let row = FlareMessageData(id: "m", senderId: "u", senderName: "U",
                                       content: FlareImageContent(url: "https://example.invalid/image"),
                                       serverId: "server", lifecycle: .init(ephemeral: state))
            XCTAssertFalse(MessageListView.isActionable(row))
            XCTAssertTrue(flareImageGalleryItems([row]).isEmpty)
            XCTAssertNil(flareMediaSaveKey(row, content: row.content))
            XCTAssertTrue(MessageListView.accessibilityActions(row, currentUserId: "me", strings: strings,
                                                               reply: { _ in }, menu: { _ in }, resend: { _ in }).isEmpty)
            XCTAssertEqual(FlareReplyTarget(replyingTo: row, strings: strings).summary,
                           flareQuoteSourceNotice(row.lifecycle, strings: strings))
        }
    }

    func testB03SenderEphemeralRowUsesSenderSpecificHints() throws {
        let strings = FlareStrings()
        for state in [FlareMessageEphemeralState.readOnce, .burnAfterRead] {
            let photo = state == .readOnce
            let expectedSender = photo ? strings.messageReadOnceSentHint : strings.messageBurnSentHint
            let recipientHint = photo ? strings.messageReadOnceHint : strings.messageBurnHint
            let row = FlareMessageData(id: "m", senderId: "me", senderName: "Me",
                                       content: FlareTextContent("hidden"),
                                       serverId: "server", lifecycle: .init(ephemeral: state))
            let senderView = EphemeralMessageRow(message: row, isSelf: true, selecting: false)
            XCTAssertNoThrow(try senderView.inspect().find(text: expectedSender))
            XCTAssertThrowsError(try senderView.inspect().find(text: recipientHint))
            XCTAssertThrowsError(try senderView.inspect().find(ButtonView.self))

            let recipientView = EphemeralMessageRow(message: row, isSelf: false, selecting: false)
            XCTAssertNoThrow(try recipientView.inspect().find(text: recipientHint))
            XCTAssertThrowsError(try recipientView.inspect().find(text: expectedSender))
            XCTAssertNoThrow(try recipientView.inspect().find(ButtonView.self))
        }
    }
}
