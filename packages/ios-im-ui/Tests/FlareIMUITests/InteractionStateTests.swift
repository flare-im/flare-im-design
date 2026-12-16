import XCTest
@testable import FlareIMUI

final class InteractionStateTests: XCTestCase {
    func testShellShortcutsUseTheSharedDesktopActions() {
        XCTAssertEqual(resolveDesktopShortcut("K", primary: true), .commandPalette)
        XCTAssertEqual(resolveDesktopShortcut("N", primary: true), .newConversation)
        XCTAssertEqual(resolveDesktopShortcut("F", primary: true, scope: .conversation), .search)
        XCTAssertEqual(resolveDesktopShortcut(",", primary: true), .openSettings)
        XCTAssertEqual(resolveDesktopShortcut("Comma", primary: true), .openSettings)
        XCTAssertNil(resolveDesktopShortcut(","))
        XCTAssertNil(resolveDesktopShortcut(",", primary: true, alt: true))
        XCTAssertNil(resolveDesktopShortcut(",", primary: true, shift: true))
    }

    func testComposerPrecedenceAndActions() {
        XCTAssertEqual(resolveComposerMode(.init(recording: true, sendBlocked: true, readOnly: true)), .readOnly)
        XCTAssertEqual(resolveComposerMode(.init(sendBlocked: true, permissionGranted: false)), .permissionDenied)
        XCTAssertFalse(composerAllowedActions(.sendBlocked).contains(.send))
    }

    func testMessageLifecycleOutranksHover() {
        XCTAssertEqual(resolveMessageMode(.init(mutation: .recalled), hovered: true), .recalled)
        XCTAssertEqual(resolveMessageMode(.init(read: .read)), .read)
    }

    func testSelectionShortcutsAndGestures() {
        let anchor = reduceSelection(.init(), .replace("b"))
        let range = reduceSelection(anchor, .extend("d", orderedIds: ["a", "b", "c", "d"]))
        XCTAssertEqual(range.selectedIds, ["b", "c", "d"])
        XCTAssertEqual(resolveDesktopShortcut("k", primary: true), .commandPalette)
        XCTAssertEqual(resolveSwipeIntent(deltaX: 80, deltaY: 70, message: true), .none)
        XCTAssertEqual(resolveSwipeIntent(deltaX: 80, deltaY: 8, message: true), .reply)
    }

    func testMessageCapabilitiesFollowOwnershipAndTerminalLifecycle() {
        let own = resolveMessageCapabilities(.init(lifecycle: .init(), own: true))
        XCTAssertTrue(own.contains(.edit))
        XCTAssertFalse(own.contains(.report))
        let recalled = resolveMessageCapabilities(
            .init(lifecycle: .init(mutation: .recalled), own: true)
        )
        XCTAssertTrue(recalled.isEmpty)
    }

    func testExtendedActionsAndShortcutsShareTheCapabilityContract() {
        let actions = resolveMessageCapabilities(.init(
            lifecycle: .init(), own: true, supportsMergeForward: true,
            pinned: true, hasThread: true, hasQuote: true
        ))
        XCTAssertTrue(actions.isSuperset(of: [.unpin, .openThread, .jumpToQuote, .mergeForward]))
        XCTAssertEqual(resolveDesktopShortcut("f", scope: .conversation), .forward)
        XCTAssertEqual(resolveDesktopShortcut("t", scope: .conversation), .openThread)
    }
}
