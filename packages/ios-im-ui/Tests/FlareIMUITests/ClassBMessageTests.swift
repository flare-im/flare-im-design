import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class ClassBMessageTests: XCTestCase {
    private let strings = FlareStrings()

    @MainActor
    func testMissingStickerHasReadableFailureInsteadOfAnotherSticker() throws {
        let missing = FlareStickerPackMessage(stickerId: "", url: "file:///not-a-sticker")
        XCTAssertNoThrow(try missing.inspect().find(text: strings.stickerLoadFailed))
    }

    func testCopyOnlyTitlesWithRealContentAndPermission() {
        let title = FlareCardContent(title: "Clara")
        XCTAssertEqual(flareCopyableText(title), "Clara")
        XCTAssertEqual(flareCopyableText(FlareAnnouncementContent(id: "", title: "Notice", body: "body")), "Notice")
        XCTAssertNil(flareCopyableText(FlareAnnouncementContent(id: "", title: "", body: "body")))
        XCTAssertNil(flareCopyableText(FlareCardContent(title: " 100 ", userId: "100")))
        XCTAssertNil(flareCopyableText(FlareCardContent(title: "Clara", titleIsFallback: true)))
        XCTAssertNil(flareCopyableText(FlareLinkCardContent(url: "https://example.org", title: " ")))
        XCTAssertNil(flareCopyableText(FlareLinkCardContent(url: "https://example.org", title: "https://example.org")))
        XCTAssertEqual(messageMenuActions(.init(canCopy: true), strings: strings, content: title).first?.label,
                       strings.messageActionCopyTitle)
        XCTAssertTrue(messageMenuActions(.init(), strings: strings, content: title).isEmpty)
    }

    func testCodeSelectionRespectsCopyMenuAndSpoilerIsNotSpokenByTheBubble() {
        let rich = FlareRichTextContent(docJson: "{}", plainText: "private line")
        let row = FlareMessageData(id: "a", senderId: "u", senderName: "U", content: rich)
        func enabled(_ canCopy: Bool?, hide: Bool = false) -> Bool {
            FlareMessageMenuSource(availability: { _ in canCopy.map { .init(canCopy: $0) } },
                                   hiddenActions: hide ? ["copy"] : [], perform: { _, _ in }).allowsCodeSelection(row)
        }
        XCTAssertFalse(enabled(nil))
        XCTAssertFalse(enabled(false))
        XCTAssertFalse(enabled(true, hide: true))
        XCTAssertTrue(enabled(true))
        let label = MessageBubbleView.accessibilityLabel(row, isSelf: false, conversationKind: .single,
                                                         strings: strings, locale: .current)
        XCTAssertFalse(label.contains("private line"))
    }

    func testForwardSearchUsesVisibleSenderAndSummaryOnly() {
        let row = FlareForwardItem(senderName: "Jo", plainText: "Hello")
        func matches(_ item: FlareForwardItem, _ text: String) -> Bool {
            ForwardRecordDetails.matches(item, query: text, strings: strings, locale: .current)
        }
        XCTAssertTrue(matches(row, " JO "))
        XCTAssertTrue(matches(row, "hell"))
        XCTAssertTrue(matches(row, "  "))
        XCTAssertFalse(matches(row, "other"))
        let secret = FlareForwardItem(plainText: "secret", content: FlarePlaceholderContent("Unavailable"))
        XCTAssertFalse(matches(secret, "secret"))
        XCTAssertEqual(flareStoredPreviewText(#"{"k":"im.preview.placeholder","a":{"t":"secret"}}"#, strings: strings),
                       strings.previewPlaceholder)
    }

    func testPreviewControlsUseTheSameZoomAndResetOnRotation() {
        var transform = ImagePreviewTransform()
        let size = CGSize(width: 300, height: 600)
        transform.toggle(minimum: 1, maximum: 1.5)
        XCTAssertEqual(transform.scale, 1.5)
        transform.drag(CGSize(width: 80, height: 0), size: size)
        XCTAssertEqual(transform.pan.width, 75)
        transform.rotate(minimum: 1)
        XCTAssertEqual(transform.scale, 1)
        XCTAssertEqual(transform.pan, .zero)
        XCTAssertEqual(transform.frame(size), CGSize(width: 600, height: 300))
        transform.zoom(2, minimum: 1, maximum: 4, size: size)
        transform.endZoom()
        transform.zoom(1.5, minimum: 1, maximum: 4, size: size)
        XCTAssertEqual(transform.scale, 3)
        transform.toggle(minimum: 1, maximum: 4)
        XCTAssertEqual(transform.scale, 1)
    }

    func testPreviewNameOnlyUsesSavedOrLocalSources() {
        XCTAssertNil(ImagePreviewView.fileName(nil, source: "https://example.org/private.jpg", local: false))
        XCTAssertEqual(ImagePreviewView.fileName(nil, source: "/tmp/original.png", local: true), "original.png")
        XCTAssertEqual(ImagePreviewView.fileName("saved.png", source: "/tmp/original.png", local: true), "saved.png")
    }

    func testAnimatedThumbnailsAnnounceMotionAndReadRingOnlyActsWithCallback() throws {
        XCTAssertEqual(AnimatedImageBadge.label("alt", animated: true, strings: strings), "alt\n\(strings.imageAnimated)")
        XCTAssertEqual(AnimatedImageBadge.label("alt", animated: false, strings: strings), "alt")
        let gallery = FlareGalleryImage(url: "https://example.org/a.gif", alt: nil, onDownload: nil, animated: true)
        XCTAssertNotEqual(gallery, FlareGalleryImage(url: gallery.url, alt: nil, onDownload: nil))
        let single = ImageMessageView(src: "", animated: true)
        XCTAssertNoThrow(try single.inspect().find(AnimatedImageBadge.self))
        let summary = FlareMessageReadSummary(readCount: 1, unreadCount: 1, total: 2)
        let inert = MessageMetaView(status: .read, readSummary: summary, conversationKind: .group)
        XCTAssertTrue(try inert.inspect().findAll(ViewType.Button.self).isEmpty)
        var count = 0
        let interactive = MessageMetaView(status: .read, readSummary: summary, conversationKind: .group,
                                          onReadReceiptOpen: { count += 1 })
        try interactive.inspect().find(ViewType.Button.self).tap()
        XCTAssertEqual(count, 1)
    }

    @MainActor
    func testBusyMenuOnlyOffersCancellationUntilSettled() {
        let row = FlareMessageData(id: "file", senderId: "u", senderName: "U", content: FlareFileContent(name: "x", url: ""))
        let menu = FlareMessageMenuSource(availability: { _ in .init(canSave: true) }, perform: { _, _ in })
        let state = FlareMediaDownloadState(status: .downloading, onCancel: {})
        let saving = menu.targeting(row, index: nil, state: state)
        XCTAssertEqual(saving.entries(for: row, strings: strings)?.map(\.id), ["cancelSave"])
        let stopping = menu.targeting(row, index: nil, state: .init(status: .downloading))
        XCTAssertEqual(stopping.entries(for: row, strings: strings)?.map(\.id), [])
        XCTAssertEqual(menu.targeting(row, index: nil, state: nil).entries(for: row, strings: strings)?.map(\.id), ["save"])
    }

    func testCallDirectionAndActionlessJoin() throws {
        for caller in [true, false] {
            let card = CallRecordCardView(media: .audio, scope: .single, state: .ended, durationSeconds: 8,
                                          viewerIsInitiator: caller, canJoin: false, canCallBack: false)
            let direction = caller ? strings.callRecordDirectionOutgoing : strings.callRecordDirectionIncoming
            XCTAssertNoThrow(try card.inspect().find(text: "\(strings.callRecordVoice) · \(direction)"))
        }
        let group = CallRecordCardView(media: .audio, scope: .group, state: .ongoing,
                                       viewerIsInitiator: true, canJoin: true, canCallBack: false)
        XCTAssertTrue(try group.inspect().findAll(ViewType.Button.self).isEmpty)
    }
}
