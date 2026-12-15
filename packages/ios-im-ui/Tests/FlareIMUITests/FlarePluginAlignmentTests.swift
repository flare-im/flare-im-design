import XCTest
@testable import FlareIMUI

final class FlarePluginAlignmentTests: XCTestCase {
    func testDistinctOptionsKeepOriginalIndicesAndFocusTitleFirst() {
        let fields = [PluginInput(id: "title", kind: .text, label: "Title", required: true),
                      PluginInput(id: "opts", kind: .options, label: "Options", required: true)]
        var state = PluginFormState(inputs: fields, values: ["opts": ["A", " ", "A"]])
        XCTAssertEqual(state.firstWrongField(distinctOptions: true), "title")
        state.set("title", "Vote")
        XCTAssertEqual(state.wrongOption(fields[1])?.issue, .required)
        XCTAssertEqual(state.firstWrongField(distinctOptions: true), "opts.1")
        XCTAssertNil(state.firstWrongField(distinctOptions: false))
        state.setRow(fields[1], 1, " A  B ")
        state.setRow(fields[1], 2, " A ")
        XCTAssertEqual(state.firstWrongField(distinctOptions: true), "opts.2")
        XCTAssertEqual(state.wrongOption(fields[1])?.issue, .duplicateItem)
        state.setRow(fields[1], 2, "A B")
        XCTAssertNil(state.firstWrongField(distinctOptions: true))
        XCTAssertEqual(state.submit(fields)?["opts"], ["A", "A  B", "A B"])
    }

    func testRestorationExcludesCredentialsAndKeepsUntrimmedRows() {
        let fields = [PluginInput(id: "pin", kind: .password, label: "PIN"),
                      PluginInput(id: "opts", kind: .options, label: "Options")]
        var state = PluginFormState(inputs: fields, values: ["opts": [" A ", " "]])
        state.set("pin", "secret")
        XCTAssertEqual(state.restorable, ["opts": [" A ", " "]])
    }

    func testEditingRequiresChangedText() {
        var state = PluginFormState(inputs: [.init(id: "text", kind: .text, label: "Entry")], values: ["text": "A"])
        XCTAssertTrue(state.unchanged(["text": " A "]))
        state.set("text", "B")
        XCTAssertFalse(state.unchanged(["text": "A"]))
    }

    @MainActor
    func testPollSummaryKeepsViewerSelectionsAndOriginalIndices() {
        let opts = [1, 5, 7, 9, 12].map { PluginChoice(index: $0, label: String($0)) }
        XCTAssertEqual(PluginChoicesBlockView.preview(opts, shown: [9]).map(\.index), [1, 5, 9])
        XCTAssertEqual(PluginChoicesBlockView.preview(opts, shown: [12, 9, 5, 1]).map(\.index), [5, 9, 12])
    }

    func testRangeCountdownAndRsvpAreHalfOpenOnServerTime() {
        let copy = FlareStrings()
        let block = PluginTimeBlock(atMs: 10_000, endMs: 11_000, countdown: true)
        let view = PluginViewModel(available: true, title: "", blocks: [.time(block)])
        XCTAssertEqual(block.countdown(at: 9000, strings: copy)?.text,
                       copy.pluginViewStartsIn.replacingOccurrences(of: "{time}", with: "00:01"))
        XCTAssertEqual(block.countdown(at: 10_000, strings: copy)?.text, copy.pluginViewStepCurrent)
        XCTAssertFalse(view.replyEnded(at: 10_999))
        XCTAssertTrue(view.replyEnded(at: 11_000))
        XCTAssertEqual(block.countdown(at: 11_000, strings: copy)?.text, copy.pluginViewEnded)
        XCTAssertEqual(PluginTimeBlock(atMs: 1, countdown: true).countdown(at: 2, strings: copy)?.text,
                       copy.pluginViewDeadlinePassed)
    }
}
