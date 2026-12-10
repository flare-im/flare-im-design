#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import FlareIMUI

final class ConversationRowInteractionTests: XCTestCase {
    @MainActor
    func testClickSelectsAndLongPressOnlyOpensActions() throws {
        var selected: [String] = []
        var opened: [String] = []
        let row = ConversationRowView(item: ConversationRowData(id: "chat", title: "Chat"),
                                      onSelect: { selected.append($0.id) },
                                      onLongPress: { opened.append($0.id) })
        try withWindow(row) { window in
            try sendMouse(.leftMouseDown, to: window)
            try sendMouse(.leftMouseUp, to: window)
            waitUntil { selected.count == 1 }
            XCTAssertEqual(selected, ["chat"])
            XCTAssertEqual(opened, [])

            try sendMouse(.leftMouseDown, to: window)
            waitUntil { opened.count == 1 }
            try sendMouse(.leftMouseUp, to: window)
            waitUntil(timeout: 0.1) { selected.count > 1 }
            XCTAssertEqual(selected, ["chat"])
            XCTAssertEqual(opened, ["chat"])

            try sendMouse(.leftMouseDown, to: window)
            try sendMouse(.leftMouseUp, to: window)
            waitUntil { selected.count == 2 }
            XCTAssertEqual(selected, ["chat", "chat"])
            XCTAssertEqual(opened, ["chat"])
        }
    }

    @MainActor
    private func withWindow(_ row: ConversationRowView, operation: (NSWindow) throws -> Void) rethrows {
        _ = NSApplication.shared
        let size = CGSize(width: 320, height: 96)
        let host = NSHostingView(rootView: row.frame(width: size.width, height: size.height))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        host.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        window.displayIfNeeded()
        defer { window.orderOut(nil) }
        try operation(window)
    }

    @MainActor
    private func sendMouse(_ type: NSEvent.EventType, to window: NSWindow) throws {
        let point = CGPoint(x: window.contentLayoutRect.midX, y: window.contentLayoutRect.midY)
        let event = try XCTUnwrap(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        window.sendEvent(event)
    }

    @MainActor
    private func waitUntil(timeout: TimeInterval = 2, _ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }
}
#endif
