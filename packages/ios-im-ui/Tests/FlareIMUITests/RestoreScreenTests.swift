import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class RestoreScreenTests: XCTestCase {
    private struct Vectors: Decodable {
        struct Expected: Decodable {
            let screen: String
            let status: String?
            let action: String?
        }
        struct Case: Decodable {
            let id: String
            let state: String
            let elapsedMs: Double
            let expected: Expected
        }
        let cases: [Case]
        let slowAfterMs: Double
        let copy: [String: [String: String]]
    }

    private func vectors() throws -> Vectors {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/restore-screen-vectors.json")
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    func testEverySharedRestoreOutcomeAndThreshold() throws {
        let table = try vectors()
        XCTAssertEqual(flareRestoreSlowAfter, table.slowAfterMs / 1_000)
        XCTAssertGreaterThanOrEqual(table.cases.count, 7)
        for item in table.cases {
            let state = try XCTUnwrap(FlareRestoreState(rawValue: item.state), item.id)
            let screen = flareResolveRestoreScreen(state, elapsed: item.elapsedMs / 1_000)
            XCTAssertEqual(screen.kind.rawValue, item.expected.screen, item.id)
            XCTAssertEqual(screen.status?.rawValue, item.expected.status, item.id)
            XCTAssertEqual(screen.action?.rawValue, item.expected.action, item.id)
        }
    }

    func testEverySharedStringInBothLanguages() throws {
        let table = try vectors()
        for locale in ["zh", "en"] {
            let app = FlareAppStrings.forEnglish(locale == "en")
            let kit = locale == "en" ? FlareStrings.english : FlareStrings()
            let expected = try XCTUnwrap(table.copy[locale])
            let actual = [
                "restoreInProgress": FlareRestoreScreen.Status.restoreInProgress.label(app),
                "restoreSlow": FlareRestoreScreen.Status.restoreSlow.label(app),
                "restoreFailedTitle": FlareRestoreScreen.Status.restoreFailedTitle.label(app),
                "sessionExpiredTitle": FlareRestoreScreen.Status.sessionExpiredTitle.label(app),
                "retry": FlareRestoreScreen.Action.retry.label(app, kit: kit),
                "signIn": FlareRestoreScreen.Action.signIn.label(app, kit: kit)
            ]
            XCTAssertEqual(actual, expected, locale)
        }
    }

    @MainActor
    func testWaitingShowsOnlyBrandAndStatusEvenAfterLongWait() throws {
        let app = FlareAppStrings.zhCN
        let states: [(TimeInterval, String)] = [
            (.zero, app.restoreInProgress),
            (flareRestoreSlowAfter, app.restoreSlow),
            (.greatestFiniteMagnitude, app.restoreSlow)
        ]
        for (elapsed, label) in states {
            let screen = flareResolveRestoreScreen(.restoring, elapsed: elapsed)
            let view = try FlareRestoreScreenView(screen: screen) { _ in XCTFail() }.inspect()
            XCTAssertTrue(try view.find(FlareBrandLogo.self).accessibilityHidden())
            XCTAssertNoThrow(try view.find(text: app.authBrandProduct))
            XCTAssertNoThrow(try view.find(text: label))
            let ring = try view.find(ViewType.ProgressView.self)
            XCTAssertTrue(try ring.accessibilityHidden())
            #if os(macOS)
            XCTAssertEqual(try ring.controlSize(), .small)
            #endif
            XCTAssertTrue(view.findAll(ViewType.Button.self).isEmpty)
            XCTAssertTrue(view.findAll(ViewType.TextField.self).isEmpty)
            XCTAssertTrue(view.findAll(ViewType.SecureField.self).isEmpty)
        }
    }

    @MainActor
    func testRetryAndAccountChangeUseDistinctIntents() throws {
        var actions: [FlareRestoreScreen.Action] = []
        let screen = flareResolveRestoreScreen(.retryable, elapsed: .zero)
        let view = try FlareRestoreScreenView(screen: screen) { actions.append($0) }.inspect()
        XCTAssertNoThrow(try view.find(text: FlareAppStrings.zhCN.restoreFailedTitle))
        XCTAssertTrue(view.findAll(ViewType.ProgressView.self).isEmpty)
        try view.find(button: FlareStrings().retry).tap()
        try view.find(button: FlareAppStrings.zhCN.restoreSwitchAccount).tap()
        XCTAssertEqual(actions, [.retry, .signIn])
    }

    @MainActor
    func testExpiredOffersOnlySignIn() throws {
        var actions: [FlareRestoreScreen.Action] = []
        let screen = flareResolveRestoreScreen(.expired, elapsed: .zero)
        let view = try FlareRestoreScreenView(screen: screen) { actions.append($0) }.inspect()
        XCTAssertNoThrow(try view.find(text: FlareAppStrings.zhCN.restoreExpiredTitle))
        XCTAssertTrue(view.findAll(ViewType.ProgressView.self).isEmpty)
        XCTAssertEqual(view.findAll(ViewType.Button.self).count, 1)
        try view.find(button: FlareAppStrings.zhCN.restoreSignInAgain).tap()
        XCTAssertEqual(actions, [.signIn])
    }
}
