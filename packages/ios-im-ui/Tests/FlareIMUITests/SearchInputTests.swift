import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class SearchInputTests: XCTestCase {
    func testTheFinalValuePrecedesTheCompositionEndEvenIfOnlyTheMarkChanges() {
        var input = SearchInputState()
        var events: [String] = []
        func edit(_ value: String, marked: Bool) {
            input.update(value, marked: marked, committedOnly: true,
                         write: { events.append($0) },
                         notify: { events.append($0 ? "begin" : "end") })
        }
        edit("s", marked: true)
        edit("shi", marked: true)
        edit("shi", marked: false)
        edit("", marked: false)
        XCTAssertEqual(events, ["begin", "shi", "end", ""])
    }

    func testTheInputMethodKeepsAllKeysUntilTheCommitHasArrived() {
        var input = SearchInputState()
        var events: [String] = []
        let keyboard = FlareSearchKeyboard(autofocus: true, onMove: { events.append(String($0)) },
                                           onEscape: { events.append("escape") })
        func sendKeys(marked: Bool) {
            for key in SearchInputState.Key.allCases {
                input.perform(key, marked: marked, keyboard: keyboard, submit: { events.append("submit") })
            }
        }
        sendKeys(marked: true)
        input.update("shi", marked: true, committedOnly: true, write: { events.append($0) }, notify: { _ in })
        sendKeys(marked: true)
        sendKeys(marked: false)
        XCTAssertTrue(events.isEmpty)
        input.update("市", marked: false, committedOnly: true, write: { events.append($0) }, notify: { _ in })
        sendKeys(marked: false)
        XCTAssertEqual(events, ["市", "-1", "1", "escape", "submit"])
    }

    func testLiveEditingCanExposeMarkedTextWithoutSubmittingIt() {
        var input = SearchInputState()
        var values: [String] = []
        input.update("shi", marked: true, committedOnly: false, write: { values.append($0) }, notify: { _ in })
        input.perform(.submit, marked: true, keyboard: nil, submit: { XCTFail("Still composing") })
        input.update("市", marked: false, committedOnly: false, write: { values.append($0) }, notify: { _ in })
        XCTAssertEqual(values, ["shi", "市"])
    }

    @MainActor
    func testKeyboardConfigurationPreservesTheClearButtonAndBinding() throws {
        var query = "abc"
        let text = Binding(get: { query }, set: { query = $0 })
        let view = SearchBarView(text: text, committedOnly: true, keyboard: .init(autofocus: true))
        let clear = try view.inspect().find(ViewType.Button.self)
        XCTAssertEqual(try clear.accessibilityLabel().string(), FlareStrings().clearSearch)
        try clear.tap()
        XCTAssertEqual(query, "")
    }
}
