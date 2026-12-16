import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The shared connection notice table (`spec/connection-notice-vectors.json`): statuses over time in, what the
/// notice shows at each moment out. The Vue, Flutter and Compose kits run the same file.
final class ConnectionNoticeTests: XCTestCase {
    private struct Table: Decodable {
        struct Thresholds: Decodable {
            let labelDelayMs: Int64
            let labelMinShownMs: Int64
            let offlineStripDelayMs: Int64
            let unstableStripAttempt: Int
        }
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
        let label: String?
        let visible: Bool?
        let text: String?
        let tone: String?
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
        XCTAssertNil(switching.present(nowMs: 1999).label)
        let switched = switching.present(nowMs: 2000)
        XCTAssertEqual(switched.label, .connecting)
        XCTAssertFalse(switched.visible)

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
        XCTAssertEqual(FlareConnectionNoticeTracker.labelDelayMs, table.thresholds.labelDelayMs)
        XCTAssertEqual(FlareConnectionNoticeTracker.labelMinShownMs, table.thresholds.labelMinShownMs)
        XCTAssertEqual(FlareConnectionNoticeTracker.offlineStripDelayMs, table.thresholds.offlineStripDelayMs)
        XCTAssertEqual(FlareConnectionNoticeTracker.unstableStripAttempt, table.thresholds.unstableStripAttempt)
        XCTAssertGreaterThanOrEqual(table.cases.count, 18, "the shared table lost cases")
    }

    func testEveryMomentShowsWhatTheSharedTableSays() throws {
        for vector in try table().cases {
            let tracker = FlareConnectionNoticeTracker()
            for (index, step) in vector.steps.enumerated() {
                if let s = step.status { tracker.observe(try status(s), nowMs: step.at) }
                let model = tracker.present(nowMs: step.at)
                let label = "\(vector.name) — step \(index) at \(step.at)"
                XCTAssertEqual(model.label?.rawValue, step.expect.label, label)
                XCTAssertEqual(model.visible, step.expect.visible ?? false, label)
                XCTAssertEqual(model.text?.rawValue, step.expect.text, label)
                XCTAssertEqual(model.tone?.rawValue, step.expect.tone, label)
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

    @MainActor
    func testTheStripKeepsOneLineAndOneHeight() throws {
        let copy = FlareStrings()
        let row = try StatusBannerView(text: copy.connectionWaitingForNetwork, tone: .neutral, strip: true,
                                       lineLimit: 1, minHeight: FlareConnectionStrip.height).inspect().hStack()
        XCTAssertEqual(try row.find(text: copy.connectionWaitingForNetwork).lineLimit(), 1)
        XCTAssertEqual(try row.flexFrame().minHeight, FlareConnectionStrip.height)
        XCTAssertEqual(FlareConnectionStrip.height, 64)
    }

    @MainActor
    func testTheLabelSwapsWithTheSlotsOwnContent() throws {
        let quiet = try ConnectionLabel(status: nil) { Text("3 members") }.inspect()
        XCTAssertNoThrow(try quiet.find(text: "3 members"))
    }

    func testTheStripAndTheLabelSayTheKitsWords() {
        let zh = FlareStrings()
        let en = FlareStrings.english
        let offline = FlareConnectionNoticeModel(visible: true, text: .waitingForNetwork)
        XCTAssertEqual(offline.message(zh), "网络不可用，可查看本机消息，新消息会在联网后发出")
        XCTAssertEqual(offline.message(en), "No network. Messages here stay readable; new ones send once you're online.")
        XCTAssertEqual(FlareConnectionNoticeModel(label: .waitingForNetwork).labelText(zh), "等待网络…")
        XCTAssertEqual(FlareConnectionNoticeModel(label: .syncing).labelText(zh), "收取中…")
        XCTAssertNil(FlareConnectionNoticeModel.hidden.message(zh))
        XCTAssertNil(FlareConnectionNoticeModel.hidden.labelText(zh))
        XCTAssertEqual(FlareConnectionNoticeAction.retry.label(zh), "重试")
        XCTAssertEqual(FlareConnectionNoticeAction.update.label(zh), "立即更新")
        XCTAssertEqual(FlareConnectionNoticeAction.retry.label(en), "Retry")
        XCTAssertEqual(FlareConnectionNoticeAction.signIn.label(en), "Sign in again")
    }

    func testEveryLabelMessageAndActionHasChineseAndEnglishCopy() {
        let han = "\\p{sc=Han}"
        for label in FlareConnectionLabelText.allCases {
            let model = FlareConnectionNoticeModel(label: label)
            XCTAssertNotNil(model.labelText(FlareStrings())?.range(of: han, options: .regularExpression), "\(label)")
            XCTAssertNil(model.labelText(.english)?.range(of: han, options: .regularExpression), "\(label)")
        }
        for text in FlareConnectionNoticeText.allCases {
            let model = FlareConnectionNoticeModel(visible: true, text: text)
            XCTAssertNotNil(model.message(FlareStrings())?.range(of: han, options: .regularExpression), "\(text)")
            XCTAssertNil(model.message(.english)?.range(of: han, options: .regularExpression), "\(text)")
        }
        for action in FlareConnectionNoticeAction.allCases {
            XCTAssertNotEqual(action.label(FlareStrings()), action.label(.english), "\(action)")
        }
    }
}
