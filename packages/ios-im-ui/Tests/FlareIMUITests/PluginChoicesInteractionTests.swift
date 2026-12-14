import ViewInspector
import XCTest
@testable import FlareIMUI

final class PluginChoicesInteractionTests: XCTestCase {
    private func choice(_ id: String = "vote", selected: Int? = nil) -> PluginChoicesBlock {
        PluginChoicesBlock(
            options: (0...2).map { PluginChoice(index: $0, label: String($0), selected: selected == $0) },
            voted: selected != nil,
            action: PluginViewAction(id: id, label: "Vote")
        )
    }

    func testOnlyConfirmSubmitsTheLatestPickAndPausesUntilSettled() {
        for id in ["vote", "voteOnce", "voteBlind", "voteBlindOnce"] {
            var state = PluginChoicesInteraction()
            let block = choice(id)
            XCTAssertNil(state.submission(block, at: 0, locked: false))
            XCTAssertNil(state.tap(block, at: 0, option: 1, locked: false))
            XCTAssertNil(state.tap(block, at: 0, option: 2, locked: false))
            XCTAssertEqual(state.shown(block, at: 0), [2])
            XCTAssertNil(state.submission(block, at: 0, locked: true))
            XCTAssertEqual(state.submission(block, at: 0, locked: false), [2])
            state.submitted(block: 0, actionId: id, selection: [2])
            XCTAssertNil(state.submission(block, at: 0, locked: false))
            state.viewChanged()
            XCTAssertEqual(state.shown(choice(id, selected: 2), at: 0), [2])
        }
    }

    func testChangeCanBeCancelledAndARefusedChangeRestoresTheVote() {
        var state = PluginChoicesInteraction()
        let block = choice(selected: 1)
        XCTAssertNil(state.tap(block, at: 3, option: 0, locked: false))
        XCTAssertEqual(state.shown(block, at: 3), [0])
        state.cancel(at: 3)
        XCTAssertEqual(state.shown(block, at: 3), [1])
        XCTAssertNil(state.submission(block, at: 3, locked: false))
        XCTAssertNil(state.tap(block, at: 3, option: 2, locked: false))
        XCTAssertEqual(state.submission(block, at: 3, locked: false), [2])
        state.submitted(block: 3, actionId: "vote", selection: [2])
        state.settled(error: "offline")
        XCTAssertEqual(state.shown(block, at: 3), [1])
        XCTAssertFalse(state.submitEnabled(block, at: 3))
    }

    func testReplyRemainsImmediate() {
        var state = PluginChoicesInteraction()
        XCTAssertEqual(state.tap(choice("rsvp"), at: 0, option: 1, locked: false), [1])
    }

    func testFinalConfirmationBelongsToOneActionablePollAndViewer() throws {
        let block = choice()
        let view = PluginViewModel(available: true, title: "Poll", blocks: [.choices(block)])
        let request = PluginActionRun(action: try XCTUnwrap(block.action), payload: .init(selection: [2]),
                                      block: 0, view: view, viewerId: "me")
        XCTAssertTrue(request.canConfirm(view, viewerId: "me", locked: false, hasAction: true))
        XCTAssertFalse(request.canConfirm(view, viewerId: "other", locked: false, hasAction: true))
        XCTAssertFalse(request.canConfirm(view, viewerId: "me", locked: true, hasAction: true))
        XCTAssertFalse(request.canConfirm(view, viewerId: "me", locked: false, hasAction: false))
        let refreshed = PluginViewModel(available: true, title: "Poll", blocks: [.choices(choice(selected: 1))])
        XCTAssertFalse(request.canConfirm(refreshed, viewerId: "me", locked: false, hasAction: true))
        XCTAssertFalse(request.canConfirm(refreshed, viewerId: "me", locked: false, hasAction: true, embedded: true))
        let form = PluginActionRun(action: request.action, payload: .empty, block: nil, view: view, viewerId: "me")
        XCTAssertFalse(form.canConfirm(refreshed, viewerId: "me", locked: false, hasAction: true))
        XCTAssertTrue(form.canConfirm(refreshed, viewerId: "me", locked: false, hasAction: true, embedded: true))
    }

    func testFinalChoiceExpiresOnDataOnlyPageChangeWithoutInvalidatingUnrelatedForms() throws {
        let block = choice()
        let view = PluginViewModel(available: true, title: "Poll", blocks: [.choices(block)])
        func scope(_ id: String, page: String = "vote") -> PluginChoicesPage {
            PluginChoicesPage(page: .init(pluginId: "poll", page: page), data: .object(["pollId": .string(id)]))
        }
        let vote = PluginActionRun(action: try XCTUnwrap(block.action), payload: .init(selection: [1]),
                                   block: 0, view: view, viewerId: "alice", choicesPage: scope("p1"))
        func allowed(_ request: PluginActionRun, _ page: PluginChoicesPage?) -> Bool {
            request.canConfirm(view, viewerId: "alice", locked: false, hasAction: true,
                               embedded: true, choicesPage: page)
        }
        XCTAssertTrue(allowed(vote, scope("p1")))
        XCTAssertFalse(allowed(vote, scope("p2")))
        XCTAssertFalse(allowed(vote, scope("p1", page: "other")))
        XCTAssertFalse(allowed(vote, nil))
        let form = PluginActionRun(action: vote.action, payload: .empty, block: nil, view: view,
                                   viewerId: "alice", choicesPage: scope("p1"))
        XCTAssertTrue(allowed(form, scope("p2")))
    }

    @MainActor
    func testOnlyAnActionableOfflineCardExplainsWhyItCannotVote() throws {
        let model = PluginViewModel(available: true, title: "Poll", blocks: [.choices(choice())])
        let label = FlareStrings().pluginViewAvailableOnline
        let offline = PluginView(view: model, onAction: { _, _ in XCTFail("unexpected vote") }, offline: true)
        XCTAssertNoThrow(try offline.inspect().find(text: label))
        XCTAssertTrue(try offline.inspect().find(button: "1").isDisabled())
        XCTAssertThrowsError(try PluginView(view: model).inspect().find(text: label))
        let info = PluginViewModel(available: true, title: "Read only")
        XCTAssertThrowsError(try PluginView(view: info, offline: true).inspect().find(text: label))
    }

    @MainActor
    func testDetailSheetForwardsOfflineStateToChoices() throws {
        let model = PluginViewModel(available: true, title: "Poll", blocks: [.choices(choice())])
        for offline in [false, true] {
            let sheet = PluginDetailSheetView(view: model, viewerId: "me", offline: offline,
                                              onAction: { _, _ in XCTFail("unexpected action") })
            let choices = try sheet.inspect().find(PluginChoicesBlockView.self).actualView()
            XCTAssertEqual(choices.offline, offline)
            XCTAssertEqual(choices.interactive, !offline)
        }
    }

    @MainActor
    func testOfflineDraftAllowsLocalCancellationOnly() throws {
        var state = PluginChoicesInteraction()
        let block = choice(selected: 0)
        XCTAssertNil(state.tap(block, at: 0, option: 2, locked: false))
        let offline = PluginChoicesBlockView(
            block: block, shown: state.shown(block, at: 0), interactive: false, offline: true,
            submitEnabled: state.submitEnabled(block, at: 0), submitLoading: false,
            onPick: { _ in XCTFail("offline") }, onCancel: { state.cancel(at: 0) }, onSubmit: { XCTFail("offline") })
        let buttons = try offline.inspect().findAll(ButtonView.self)
        XCTAssertEqual(buttons.count, 2)
        XCTAssertTrue(try buttons[1].find(ViewType.Button.self).isDisabled())
        try buttons[0].find(ViewType.Button.self).tap()
        XCTAssertEqual(state.shown(block, at: 0), [0])
        XCTAssertNil(state.submission(block, at: 0, locked: false))
    }
}

extension PluginViewVectorsTests {
    func checkChoiceSteps(_ scenarios: [PluginJSONValue], views: [String: (PluginViewModel, PluginJSONValue)]) throws {
        for scenario in scenarios {
            let name = string(scenario["name"]) ?? "?"
            var view = try XCTUnwrap(views[string(scenario["view"]) ?? ""]).0
            var state = PluginChoicesInteraction()
            // The host's signals, applied as the view sees them: one value per change (error, busyActionId and
            // settleToken together).
            var signal = PluginHostSignal()
            var busyActionId: String? { signal.busyActionId }
            for (number, step) in (scenario["steps"]?.arrayValue ?? []).enumerated() {
                let label = "\(name) step \(number + 1)"
                func choices() throws -> (Int, PluginChoicesBlock) {
                    for (index, block) in view.blocks.enumerated() { if case .choices(let c) = block { return (index, c) } }
                    throw NSError(domain: "Expected choices for " + name, code: 1)
                }
                var (index, block) = try choices()
                let locked = busyActionId != nil
                var emitted: (String, [Int])?
                if step["cancel"]?.boolValue == true { state.cancel(at: index) }
                if let option = int(step["tap"]) ?? int(step["toggle"]) {
                    if let selection = state.tap(block, at: index, option: option, locked: locked), let action = block.action {
                        state.submitted(block: index, actionId: action.id, selection: selection)
                        emitted = (action.id, selection)
                    }
                }
                if step["submit"]?.boolValue == true, let selection = state.submission(block, at: index, locked: locked),
                   let action = block.action {
                    state.submitted(block: index, actionId: action.id, selection: selection)
                    emitted = (action.id, selection)
                }
                if let host = step["host"]?.objectValue {
                    if let next = host["view"]?.stringValue {
                        view = try XCTUnwrap(views[next]).0
                        state.viewChanged()
                        (index, block) = try choices()
                    }
                    var next = signal
                    if let change = host["error"] { next.error = change.stringValue }
                    if let change = host["busyActionId"] { next.busyActionId = change.stringValue }
                    if let token = int(host["settleToken"]) { next.settleToken = token }
                    state.hostChanged(from: signal, to: next)
                    signal = next
                }
                if let emit = step["emit"] {
                    XCTAssertEqual(emitted?.0, string(emit["actionId"]), label)
                    XCTAssertEqual(emitted?.1, (emit["payload"]?["selection"]?.arrayValue ?? []).compactMap { int($0) }, label)
                } else {
                    XCTAssertNil(emitted?.0, "\(label) emits nothing")
                }
                if let selected = step["selected"]?.arrayValue {
                    XCTAssertEqual(state.shown(block, at: index), selected.compactMap { int($0) }, "\(label) selected")
                }
                if let interactive = step["interactive"]?.boolValue {
                    XCTAssertEqual(state.isInteractive(block, at: index, locked: busyActionId != nil), interactive,
                                   "\(label) interactive")
                }
                if let enabled = step["submitEnabled"]?.boolValue {
                    XCTAssertEqual(state.submitEnabled(block, at: index), enabled, "\(label) submit")
                }
            }
        }
    }
}
