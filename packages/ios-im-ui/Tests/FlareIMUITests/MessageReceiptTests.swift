import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class MessageReceiptTests: XCTestCase {
    private let strings = FlareStrings()

    func testRingRequiresAConsistentSummaryWithoutOverflow() {
        let tooLarge = FlareMessageReadSummary(readCount: .max, unreadCount: 1, total: .max)
        let impossible = FlareMessageReadSummary(readCount: .min, unreadCount: .max, total: 1)
        let negative = FlareMessageReadSummary(readCount: 4, unreadCount: -1, total: 3)
        for invalid in [tooLarge, impossible, negative] {
            let got = flareMessageReceiptPresentation(conversationKind: .group, isSelf: true, status: .read,
                                                      readSummary: invalid)
            XCTAssertNil(got.ring)
            XCTAssertEqual(got.mark, .check)
        }
    }

    func testRingSectorSweepsClockwiseFromTwelve() {
        let bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        let centers = [CGPoint(x: 70, y: 30), CGPoint(x: 70, y: 70),
                       CGPoint(x: 30, y: 70), CGPoint(x: 30, y: 30)]
        for count in 1...3 {
            let sector = MessageReadSector(fraction: Double(count) / 4).path(in: bounds)
            for (index, center) in centers.enumerated() {
                XCTAssertEqual(sector.contains(center), index < count, "quarter \(index) at \(count)/4")
            }
        }
    }

    @MainActor
    func testPinnedMessageUsesTheKitPinBesideItsEditMarker() throws {
        for pinned in [true, false] {
            let message = FlareMessageData(id: "p", senderId: "peer", senderName: "Ann",
                                           content: FlareTextContent("更新"), timeLabel: "09:13",
                                           edited: true, pinned: pinned)
            let tree = try MessageBubbleView(message: message, currentUserId: "me").inspect()
            let meta = try tree.find(MessageMetaView.self)
            XCTAssertNoThrow(try meta.find(text: "09:13 · \(strings.messageEdited)"))
            let icons = try meta.findAll(FlareIconImage.self).map { try $0.actualView().name }
            XCTAssertEqual(icons, pinned ? ["pin"] : [])
            for (copy, language, state) in [(strings, "zh", "已置顶"), (FlareStrings.english, "en", "Pinned")] {
                let label = MessageBubbleView.accessibilityLabel(message, isSelf: false, conversationKind: .single,
                                                                  strings: copy, locale: Locale(identifier: language))
                XCTAssertEqual(label.contains(state), pinned)
                XCTAssertFalse(label.contains(copy.messageActionPin))
            }
        }
    }

    @MainActor
    func testReadProgressNeverMovesTheTimeOrTheText() throws {
        let colors = FlareColors.of(.light)
        let labels = "12:34"
        var reservations: Set<String> = []
        for count in 0...4 {
            let summary = FlareMessageReadSummary(readCount: count, unreadCount: 4 - count, total: 4)
            let meta = MessageMetaView(timestamp: labels, status: .read, tone: .onOutgoing,
                                       readSummary: summary, conversationKind: .group)
            let ring = try meta.inspect().find(MessageReadRingView.self).actualView()
            XCTAssertEqual(ring.color, colors.messageOutgoingForeground)
            let image = try XCTUnwrap(ImageRenderer(content: ring).cgImage)
            XCTAssertEqual(CGFloat(image.width), FlareSizes.componentReadReceiptRingSize)
            XCTAssertEqual(CGFloat(image.height), FlareSizes.componentReadReceiptRingSize)
            reservations.insert(MessageMetaView.reservation(labels: labels, receipt: meta.receipt))
            let outside = MessageMetaView(timestamp: labels, status: .sent, placement: .below,
                                          readSummary: summary, conversationKind: .group)
            XCTAssertEqual(try outside.inspect().find(MessageReadRingView.self).actualView().color,
                           colors.messageStatusRead)
        }
        XCTAssertEqual(reservations.count, 1)
    }

    @MainActor
    func testIncomingInvalidAndSelectionRowsHaveNoReceiptAction() throws {
        let valid = FlareMessageReadSummary(readCount: 2, unreadCount: 1, total: 3)
        let invalid = FlareMessageReadSummary(readCount: 2, unreadCount: 1, total: 4)
        for (sender, summary, selecting) in [("other", valid, false), ("me", invalid, false), ("me", valid, true)] {
            let message = FlareMessageData(id: "m", senderId: sender, senderName: sender,
                                           content: FlareTextContent("body"), timeLabel: "09:05",
                                           status: .read, readSummary: summary)
            let row = MessageBubbleView(message: message, currentUserId: "me", conversationKind: .group,
                                        multiSelectMode: selecting, onReadReceiptOpen: { _ in XCTFail() })
            let meta = try row.inspect().find(MessageMetaView.self)
            XCTAssertThrowsError(try meta.find(ViewType.Button.self))
            XCTAssertEqual(meta.findAll(MessageReadRingView.self).count, selecting ? 1 : 0)
        }
    }

    @MainActor
    func testVoiceTimeSitsBelowTheBubbleEvenWhenDeliveryFails() throws {
        for status in [FlareMessageDeliveryStatus.sent, .failed] {
            let message = FlareMessageData(id: "voice", senderId: "me", senderName: "me",
                                           content: FlareAudioContent(url: "", durationSec: 12),
                                           timeLabel: "12:34", status: status)
            let voice = MessageBubbleView(message: message, currentUserId: "me", onMediaAction: { _, _ in })
            let tree = try voice.inspect()
            XCTAssertEqual(voice.surface, .bubble)
            XCTAssertEqual(try tree.find(MessageMetaView.self).actualView().placement, .below)
            XCTAssertNoThrow(try tree.find(text: "0:12"))
        }
    }

    @MainActor
    func testPendingAndSendingHaveDistinctStaticMarks() throws {
        for (status, icon) in [(FlareMessageDeliveryStatus.pending, "more"), (.sending, "clock")] {
            let view = try MessageStatusView(status: status).inspect()
            XCTAssertEqual(try view.find(FlareIconImage.self).actualView().name, icon)
            XCTAssertThrowsError(try view.find(ViewType.ProgressView.self))
        }
    }

    @MainActor
    func testFailedRetryLivesOutsideEverySurfaceAndTargetsTheOriginalMessage() throws {
        let bodies: [FlareMessageContent] = [FlareTextContent("x"), FlareFileContent(name: "doc", url: "u"),
                                             FlareImageContent(url: "u"), FlareCardContent(title: "Card")]
        for content in bodies {
            var retried: [String] = []
            let message = FlareMessageData(id: "m", senderId: "me", senderName: "me", content: content,
                                           timeLabel: "09:05", status: .failed)
            let row = try MessageBubbleView(message: message, currentUserId: "me",
                                            onResend: { retried.append($0.id) }).inspect()
            XCTAssertEqual(row.findAll(MessageStatusView.self).count, 1)
            XCTAssertThrowsError(try row.find(MessageMetaView.self).find(MessageStatusView.self))
            let retry = try row.find(MessageStatusView.self).find(ViewType.Button.self)
            XCTAssertEqual(try retry.accessibilityLabel().string(), strings.messageSendFailedRetry)
            XCTAssertEqual(try retry.labelView().find(FlareIconImage.self).actualView().name, "error")
            try retry.tap()
            XCTAssertEqual(retried, ["m"])
        }
    }

    @MainActor
    func testOfflineFailureExplainsTheDisabledControlAndDoesNotAnnounceRetry() throws {
        let message = FlareMessageData(id: "m", senderId: "me", senderName: "me",
                                       content: FlareTextContent("x"), timeLabel: "09:05", status: .failed)
        let reason = "Network unavailable"
        let row = try MessageBubbleView(message: message, currentUserId: "me",
                                        onResend: { _ in XCTFail() }, resendDisabledReason: reason).inspect()
        XCTAssertNoThrow(try row.find(text: reason))
        let retry = try row.find(MessageStatusView.self).find(ViewType.Button.self)
        XCTAssertTrue(retry.isDisabled())
        XCTAssertEqual(try retry.accessibilityLabel().string(), reason)
        XCTAssertThrowsError(try retry.tap())
        let label = MessageBubbleView.accessibilityLabel(message, isSelf: true, conversationKind: .single,
                                                          strings: strings, locale: Locale(identifier: "en"),
                                                          resendDisabledReason: reason)
        XCTAssertEqual(label, "me, x, 09:05, Network unavailable")
    }

    @MainActor
    func testDefaultTabPrioritizesUnreadAndExplicitSelectionWins() throws {
        let readers = [Contact(id: "r", name: "Reader")]
        let unread = [Contact(id: "u", name: "Unread")]
        let partial = ReadReceiptSheetView(readers: readers, unread: unread, readCount: 1, unreadCount: 1)
        XCTAssertNoThrow(try partial.inspect().find(text: "Unread"))
        XCTAssertThrowsError(try partial.inspect().find(text: "Reader"))
        let beforeLoading = ReadReceiptSheetView(readers: readers, unread: [], readCount: 1, unreadCount: 2)
        XCTAssertThrowsError(try beforeLoading.inspect().find(text: "Reader"))
        let complete = ReadReceiptSheetView(readers: readers, unread: [], readCount: 1, unreadCount: 0)
        XCTAssertNoThrow(try complete.inspect().find(text: "Reader"))
        let explicit = ReadReceiptSheetView(readers: readers, unread: unread, readCount: 1, unreadCount: 1,
                                            initialTab: .read)
        XCTAssertNoThrow(try explicit.inspect().find(text: "Reader"))
    }

    func testTipStaysInTheTimelineAtBothEdges() {
        let window = CGSize(width: 300, height: 450)
        let viewport = CGRect(origin: .zero, size: window)
        let size = CGSize(width: 180, height: 32)
        for mark in [CGRect(x: 289, y: 4, width: 17, height: 17),
                     CGRect(x: 275, y: 431, width: 17, height: 17),
                     CGRect(x: 16, y: 417, width: 17, height: 17)] {
            let origin = MessageReceiptTipLayout(trigger: mark).origin(in: window, tip: size)
            let tip = CGRect(origin: origin, size: size)
            XCTAssertTrue(viewport.contains(tip))
            XCTAssertFalse(tip.intersects(mark))
        }
    }

    func testOnlyTheOpeningMessageReceivesFocusWhenTheListCloses() {
        var focus = FlareReadReceiptFocus()
        XCTAssertNil(focus.target)
        for id in ["m", "m", "n"] {
            focus.prepare(id)
            XCTAssertNil(focus.target)
            focus.restore()
            XCTAssertEqual(focus.target, id)
        }
    }
}
