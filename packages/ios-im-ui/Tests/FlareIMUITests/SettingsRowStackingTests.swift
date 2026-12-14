import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// K4 (FR-084): a long settings value goes under its label on up to three lines; a short one stays at the
/// end on one line; a toggle never stacks.
final class SettingsRowStackingTests: XCTestCase {
    private func item(_ detail: String?, kind: FlareSettingKind = .navigation) -> FlareSettingsItem {
        FlareSettingsItem(key: "k", label: "群公告", icon: "announcement", kind: kind, detail: detail)
    }

    func testOnlyAValueLongerThanSixteenCodePointsStacks() {
        XCTAssertEqual(FlareSettingsRow.stackAfterCharacters, 16)
        XCTAssertFalse(FlareSettingsRow.stacksValue(item("一二三四五六七八九十一二三四五六")), "16 characters stay inline")
        XCTAssertTrue(FlareSettingsRow.stacksValue(item("一二三四五六七八九十一二三四五六七")), "17 stack")
        XCTAssertFalse(FlareSettingsRow.stacksValue(item(nil)))
        XCTAssertTrue(FlareSettingsRow.stacksValue(item(String(repeating: "a", count: 17), kind: .value)))
        XCTAssertFalse(FlareSettingsRow.stacksValue(item(String(repeating: "a", count: 40), kind: .toggle)), "toggles never stack")
        // Code points, as Vue's Array.from counts: one emoji with a skin tone is two.
        XCTAssertTrue(FlareSettingsRow.stacksValue(item(String(repeating: "👍🏽", count: 9))))
        XCTAssertFalse(FlareSettingsRow.stacksValue(item(String(repeating: "👍🏽", count: 8))))
    }

    @MainActor
    func testAStackedValueWrapsOnUpToThreeLinesUnderTheLabelAndAShortOneKeepsOneLine() throws {
        let long = "本群用于产品设计评审，每周三下午两点同步进度，请提前准备好材料。"
        let stacked = try FlareSettingsRow(item: item(long), onSelect: { _ in }).inspect()
        let value = try stacked.find(text: long)
        XCTAssertEqual(try value.lineLimit(), 3)
        XCTAssertNoThrow(try stacked.find(ViewType.VStack.self).find(text: "群公告"), "the label and the value share a column")
        XCTAssertNoThrow(try stacked.find(ViewType.Image.self, where: { try $0.actualImage().name() == "chevron.right" }))

        let short = try FlareSettingsRow(item: item("设计评审"), onSelect: { _ in }).inspect()
        XCTAssertEqual(try short.find(text: "设计评审").lineLimit(), 1)
        XCTAssertThrowsError(try short.find(ViewType.VStack.self))
    }

    #if os(macOS)
    @MainActor
    func testSettingsListAcceptsClicksInTheSpacerAndBothInsets() throws {
        _ = NSApplication.shared
        let size = CGSize(width: 390, height: FlareSizes.componentListRowMinHeight)
        for kind: FlareSettingKind in [.navigation, .action, .toggle] {
            var hits = [String]()
            let list = SettingsListView(sections: [.init(items: [item(nil, kind: kind)])],
                                        onToggle: { row, _ in hits.append(row.key) },
                                        onSelect: { hits.append($0.key) }, scrollable: false)
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless,
                                  backing: .buffered, defer: false)
            let host = NSHostingView(rootView: list)
            window.contentView = host
            host.setFrameSize(size)
            host.layoutSubtreeIfNeeded()
            window.orderFront(nil)
            window.displayIfNeeded()
            defer { window.orderOut(nil) }
            for x: CGFloat in [2, 215, size.width - 2] {
                let count = hits.count
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = try XCTUnwrap(NSEvent.mouseEvent(
                        with: type, location: CGPoint(x: x, y: size.height / 2), modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                    window.sendEvent(event)
                }
                let deadline = Date().addingTimeInterval(1)
                while hits.count == count && Date() < deadline {
                    RunLoop.main.run(until: Date().addingTimeInterval(0.01))
                }
                XCTAssertEqual(hits.count, count + 1, "\(kind) target at x=\(x)")
            }
        }
    }
    #endif

    func testABadgeDrawsADotOnEveryKindButAToggle() {
        for kind: FlareSettingKind in [.navigation, .action, .value] {
            let badged = FlareSettingsItem(key: "k", label: "关于", kind: kind, badge: true)
            XCTAssertTrue(FlareSettingsRow.drawsBadge(badged))
        }
        XCTAssertFalse(FlareSettingsRow.drawsBadge(FlareSettingsItem(key: "k", label: "关于", kind: .toggle, badge: true)))
        XCTAssertFalse(FlareSettingsRow.drawsBadge(FlareSettingsItem(key: "k", label: "关于")), "no badge is the default")
    }
}
