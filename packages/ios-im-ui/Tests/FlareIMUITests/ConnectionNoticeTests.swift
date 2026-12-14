import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The shared connection notice table (`spec/connection-notice-vectors.json`): statuses over time in, what the
/// notice shows at each moment out. The Vue, Flutter and Compose kits run the same file.
final class ConnectionNoticeTests: XCTestCase {
    private struct Table: Decodable {
        struct Thresholds: Decodable { let switchingDelayMs: Int64; let reconnectingMinShownMs: Int64 }
        let thresholds: Thresholds
        let cases: [Vector]
    }
    private struct Vector: Decodable { let name: String; let steps: [Step] }
    private struct Step: Decodable { let at: Int64; let status: Status?; let expect: Expect }
    private struct Status: Decodable {
        let phase: String
        let quality: String?
        let progress: Double?
        let nextRetryAt: Int64?
        let attempt: Int?
        let reason: String?
        let developmentMode: Bool?
    }
    private struct Expect: Decodable {
        let visible: Bool
        let text: String?
        let tone: String?
        let pulse: Bool?
        let countdown: Int?
        let action: String?
        let badge: Bool?
        let next: Int64?
    }

    private func table() throws -> Table {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        return try JSONDecoder().decode(
            Table.self, from: Data(contentsOf: root.appendingPathComponent("spec/connection-notice-vectors.json")))
    }

    private func status(_ s: Status) throws -> FlareConnectionStatus {
        FlareConnectionStatus(
            phase: try XCTUnwrap(FlareConnectionPhase(rawValue: s.phase), "unknown phase \(s.phase)"),
            quality: try s.quality.map { try XCTUnwrap(FlareConnectionQuality(rawValue: $0)) },
            progress: s.progress, nextRetryAt: s.nextRetryAt, attempt: s.attempt,
            reason: s.reason, developmentMode: s.developmentMode ?? false)
    }

    /// The SDK's reason is open text: switching carries its own reasons, and an actionRequired reason the kit does
    /// not explain reads as expired, the same as none.
    func testAnyReasonTextIsAcceptedAndOnlyTheActionReasonsAreExplained() {
        XCTAssertEqual(FlareConnectionStatus(phase: .actionRequired, reason: "kicked").actionReason, .kicked)
        XCTAssertNil(FlareConnectionStatus(phase: .switching, reason: "failure").actionReason)
        XCTAssertNil(FlareConnectionStatus(phase: .actionRequired).actionReason)

        let switching = FlareConnectionNoticeTracker()
        switching.observe(FlareConnectionStatus(phase: .switching, reason: "drain"), nowMs: 0)
        XCTAssertFalse(switching.present(nowMs: 1999).visible)
        let switched = switching.present(nowMs: 2000)
        XCTAssertEqual(switched.text, .switching)
        XCTAssertNil(switched.action)

        for reason in ["somethingNew", ""] {
            let tracker = FlareConnectionNoticeTracker()
            tracker.observe(FlareConnectionStatus(phase: .actionRequired, reason: reason), nowMs: 0)
            let model = tracker.present(nowMs: 0)
            XCTAssertEqual(model.text, .expired, reason)
            XCTAssertEqual(model.tone, .danger, reason)
            XCTAssertEqual(model.action, .signIn, reason)
        }
    }

    func testTheThresholdsAreTheSharedOnes() throws {
        let table = try table()
        XCTAssertEqual(FlareConnectionNoticeTracker.switchingDelayMs, table.thresholds.switchingDelayMs)
        XCTAssertEqual(FlareConnectionNoticeTracker.reconnectingMinShownMs, table.thresholds.reconnectingMinShownMs)
        XCTAssertGreaterThanOrEqual(table.cases.count, 21, "the shared table lost cases")
    }

    func testEveryMomentShowsWhatTheSharedTableSays() throws {
        for vector in try table().cases {
            let tracker = FlareConnectionNoticeTracker()
            for (index, step) in vector.steps.enumerated() {
                if let s = step.status { tracker.observe(try status(s), nowMs: step.at) }
                let model = tracker.present(nowMs: step.at)
                let label = "\(vector.name) — step \(index) at \(step.at)"
                XCTAssertEqual(model.visible, step.expect.visible, label)
                XCTAssertEqual(model.text?.rawValue, step.expect.text, label)
                XCTAssertEqual(model.tone?.rawValue, step.expect.tone, label)
                XCTAssertEqual(model.pulse, step.expect.pulse ?? false, label)
                XCTAssertEqual(model.countdown, step.expect.countdown, label)
                XCTAssertEqual(model.action?.rawValue, step.expect.action, label)
                XCTAssertEqual(model.badge, step.expect.badge ?? false, label)
                XCTAssertEqual(tracker.nextChangeAt(nowMs: step.at), step.expect.next, label)
            }
        }
    }

    @MainActor
    func testNeutralStripOmitsTheDotAndKeepsTheRetryLink() throws {
        let copy = FlareStrings()
        var retries = 0
        let row = try StatusBannerView(
            text: copy.connectionWaitingForNetwork, tone: .neutral, pulse: true,
            actionText: copy.connectionRetry, onAction: { retries += 1 }, strip: true
        ).inspect().hStack()
        XCTAssertEqual(try row.padding(), EdgeInsets(top: 9, leading: 16, bottom: 9, trailing: 16))
        XCTAssertThrowsError(try row.shape(0))
        XCTAssertEqual(try row.find(text: copy.connectionWaitingForNetwork).attributes().font().size(), 14)
        let link = try row.find(text: copy.connectionRetry)
        XCTAssertEqual(try link.flexFrame().minWidth, 48)
        XCTAssertEqual(try link.flexFrame().minHeight, 44)
        XCTAssertEqual(try link.attributes().font().size(), 14)
        XCTAssertEqual(try link.attributes().foregroundColor(), FlareColors.of(.light).primaryText)
        try row.find(button: copy.connectionRetry).tap()
        XCTAssertEqual(retries, 1)
        let danger = try StatusBannerView(text: copy.connectionExpired, tone: .danger, strip: true).inspect().hStack()
        XCTAssertNoThrow(try danger.shape(0))
    }

    func testSyncingHasNoBannerOrAnnouncementEvenWhenProgressChanges() {
        let tracker = FlareConnectionNoticeTracker()
        tracker.observe(.init(phase: .connecting), nowMs: 0)
        XCTAssertTrue(tracker.present(nowMs: 0).visible)
        for (tick, progress) in [(100, 0.426), (20_000, 1.0)] {
            let now = Int64(tick)
            tracker.observe(.init(phase: .syncing, progress: progress), nowMs: now)
            let model = tracker.present(nowMs: now)
            XCTAssertFalse(model.visible)
            XCTAssertEqual(model.bannerText(FlareStrings()), "")
            XCTAssertNil(model.message(.english))
            XCTAssertNil(tracker.nextChangeAt(nowMs: now))
        }
    }

    func testTheBannerSaysTheMessageThenTheRetryCountdown() {
        let zh = FlareStrings()
        XCTAssertEqual(FlareConnectionNoticeModel(visible: true, text: .reconnecting, countdown: 5).bannerText(zh),
                       "连接已断开，正在重连… 5 秒后重试")
        XCTAssertEqual(FlareConnectionNoticeModel(visible: true, text: .kicked).bannerText(zh), "已在其他设备登录")
        XCTAssertEqual(FlareConnectionNoticeModel(visible: true, text: .reconnecting, countdown: 5).message(zh),
                       "连接已断开，正在重连…", "the countdown is not part of what is announced")
        XCTAssertEqual(FlareConnectionNoticeModel.hidden.bannerText(zh), "")
        XCTAssertEqual(FlareConnectionNoticeAction.retry.label(zh), "重连")
        XCTAssertEqual(FlareConnectionNoticeAction.update.label(zh), "立即更新")
        let en = FlareStrings.english
        XCTAssertEqual(FlareConnectionNoticeModel(visible: true, text: .reconnecting, countdown: 1).bannerText(en),
                       "Connection lost. Reconnecting… Retrying in 1s")
        XCTAssertEqual(FlareConnectionNoticeAction.signIn.label(en), "Sign in again")
        XCTAssertEqual(FlareConnectionNoticeAction.retry.label(en), "Reconnect")
        let offline = FlareConnectionNoticeModel(visible: true, text: .waitingForNetwork)
        XCTAssertEqual(offline.bannerText(zh), "离线中 · 显示本机消息")
        XCTAssertEqual(offline.bannerText(en), "Offline · showing messages on this device")
    }

    func testEveryMessageAndActionHasChineseAndEnglishCopy() {
        let texts: [FlareConnectionNoticeText] = [.connecting, .switching, .reconnecting, .waitingForNetwork,
                                                  .serviceUnavailable, .kicked, .expired, .upgradeRequired,
                                                  .appUnavailable]
        let actions: [FlareConnectionNoticeAction] = [.retry, .signIn, .update, .diagnose]
        // The middle dot has the Common script and is also used in Han text.
        for text in texts {
            let model = FlareConnectionNoticeModel(visible: true, text: text)
            let zh = model.bannerText(FlareStrings())
            let en = model.bannerText(.english)
            XCTAssertNotNil(zh.range(of: "\\p{sc=Han}", options: .regularExpression), "\(text): \(zh)")
            XCTAssertNil(en.range(of: "\\p{sc=Han}", options: .regularExpression), "\(text): \(en)")
        }
        for action in actions {
            XCTAssertNotEqual(action.label(FlareStrings()), action.label(.english), "\(action)")
        }
    }
}
