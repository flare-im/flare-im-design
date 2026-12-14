import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class QuickMenuTests: XCTestCase {
    private let items: [FlareActionItem] = [
        .init(id: "chat", label: "Chat", icon: "comment"),
        .init(id: "add", label: "Add", icon: "person-add"),
        .init(id: "scan", label: "Scan", icon: "scan", group: "tools")
    ]
    private let target = CGPoint(x: 240, y: 155)
    private let viewport = CGRect(x: 156, y: 68, width: 168, height: 213)
    private let frames = [
        "chat": CGRect(x: 163, y: 75, width: 154, height: 48),
        "add": CGRect(x: 163, y: 123, width: 154, height: 72),
        "scan": CGRect(x: 163, y: 202, width: 154, height: 48)
    ]

    private func begin() -> QuickMenuSlide {
        let slide = QuickMenuSlide()
        XCTAssertFalse(slide.move(to: target, translation: .init(width: 12, height: 9), rail: false, direction: .leftToRight))
        XCTAssertTrue(slide.move(to: target, translation: .init(width: 0, height: 10), rail: false, direction: .leftToRight))
        XCTAssertNil(slide.highlighted)
        slide.measure(frames, viewport: viewport)
        XCTAssertEqual(slide.highlighted, "add")
        return slide
    }

    func testSlideSelectsReleaseRowOnceAndRecomputesAfterScrolling() {
        let slide = begin()
        let scan = CGPoint(x: 210, y: 210)
        slide.move(to: scan, translation: .zero, rail: false, direction: .leftToRight)
        XCTAssertEqual(slide.highlighted, "scan")
        slide.measure(frames, viewport: viewport.insetBy(dx: 0, dy: 76))
        XCTAssertNil(slide.highlighted, "An offscreen row is not a target")
        slide.measure(frames, viewport: viewport)
        XCTAssertEqual(slide.highlighted, "scan")
        XCTAssertEqual(slide.finish(at: target, items: items), "add")
        XCTAssertNil(slide.finish(at: target, items: items))
        XCTAssertNil(slide.highlighted)
        XCTAssertFalse(slide.tracking)
    }

    func testOutsideSeparatorCancellationAndRemovedActionNeverSelect() {
        for point in [CGPoint.zero, CGPoint(x: 214, y: 197), CGPoint(x: 158, y: 160)] {
            let slide = begin()
            slide.move(to: point, translation: .zero, rail: false, direction: .leftToRight)
            XCTAssertNil(slide.highlighted)
            XCTAssertNil(slide.finish(at: point, items: items))
        }
        let cancelled = begin()
        cancelled.cancel()
        XCTAssertNil(cancelled.highlighted)
        XCTAssertNil(cancelled.finish(at: target, items: items))
        XCTAssertNil(begin().finish(at: target, items: [.init(id: "add", label: "Add", enabled: false)]))
        XCTAssertNil(begin().finish(at: .init(x: 215, y: 211), items: Array(items.dropLast())))
    }

    @MainActor func testFastSwipeResolvesOnlyAfterTheFirstLayout() throws {
        let slide = QuickMenuSlide()
        var selected: [String] = []
        let panel = NavigationRailMenu(layout: .quickPhone, slide: slide, items: items,
                                       label: "Actions", onDismiss: { XCTFail() }, onSelect: { selected.append($0) })
        slide.move(to: target, translation: .init(width: 0, height: 20), rail: false, direction: .leftToRight)
        panel.releaseSlide(at: target)
        XCTAssertTrue(selected.isEmpty)
        slide.measure(frames, viewport: viewport)
        panel.releaseSlide(at: try XCTUnwrap(slide.release))
        panel.releaseSlide(at: target)
        XCTAssertEqual(selected, ["add"])
        XCTAssertFalse(slide.tracking)
    }

    func testKeyboardFromRestWrapsAndDismissesWithoutPicking() {
        typealias Key = NavigationRailMenuKey
        XCTAssertEqual(Key.down.resolve(items: items, active: nil), .focus("chat"))
        XCTAssertEqual(Key.up.resolve(items: items, active: nil), .focus("scan"))
        XCTAssertEqual(Key.home.resolve(items: items, active: "scan"), .focus("chat"))
        XCTAssertEqual(Key.end.resolve(items: items, active: "chat"), .focus("scan"))
        XCTAssertEqual(Key.up.resolve(items: items, active: "chat"), .focus("scan"))
        XCTAssertEqual(Key.down.resolve(items: items, active: "scan"), .focus("chat"))
        XCTAssertEqual(Key.enter.resolve(items: items, active: "add"), .select("add"))
        XCTAssertEqual(Key.escape.resolve(items: items, active: "add"), .dismiss)
    }

    @MainActor func testQuickButtonTogglesAnchorAndSelectionClosesBeforeDispatch() throws {
        var shown: AnchoredMenuTarget?
        var restored = 0
        var calls: [String] = []
        let control = AnchoredMenuControl(selected: Binding(get: { shown }, set: { shown = $0 }),
                                          restoreFocus: { _ in restored += 1 })
        let menu = ActionMenuView(items: items, accessibilityLabel: "Quick actions", presentation: .quick,
                                  onSelect: { id in XCTAssertNil(shown); calls.append(id) }) { Text("+") }
        let panel = menu.panel(control)
        XCTAssertEqual(panel.layout, .quickPhone)
        let trigger = try menu.trigger(control).inspect().find(button: "+")
        try trigger.tap()
        XCTAssertEqual(shown, .actions)
        try trigger.tap()
        XCTAssertNil(shown)
        try trigger.tap()
        panel.handle(.escape)
        XCTAssertEqual(restored, 2)
        XCTAssertTrue(calls.isEmpty)
        try trigger.tap()
        let rows = try panel.rows.inspect()
        XCTAssertEqual(try rows.accessibilityLabel().string(), "Quick actions")
        XCTAssertEqual(try rows.findAll(ViewType.Text.self).map { try $0.string() }, ["Chat", "Add", "Scan"])
        XCTAssertTrue(rows.findAll(ViewType.Image.self).isEmpty)
        XCTAssertEqual(items.compactMap { $0.icon.flatMap(QuickMenuOutline.init(rawValue:)) },
                       [.comment, .personAdd, .scan])
        try rows.find(button: "Add").tap()
        panel.handle(.enter)
        XCTAssertEqual(calls, ["add"])
    }

    func testSafePlacementInShortNarrowWindowsAndMirroredRail() {
        let size = CGSize(width: 160, height: 190)
        let insets = EdgeInsets(top: 0, leading: 5, bottom: 12, trailing: 5)
        let trigger = CGRect(x: 102, y: 16, width: 48, height: 48)
        let phone = AnchoredMenuPlacement(target: .actions, trigger: trigger, size: size, ideal: viewport.size,
                                          direction: .leftToRight, quick: .quickPhone, safeArea: insets).frame
        XCTAssertEqual(phone, CGRect(x: 13, y: 68, width: 134, height: 102))
        let wide = CGSize(width: 900, height: 480)
        let rtl = AnchoredMenuPlacement(target: .actions, trigger: trigger, size: wide, ideal: viewport.size,
                                       direction: .rightToLeft, quick: .quickPhone).frame
        XCTAssertEqual(rtl.minX, trigger.minX)
        let rail = AnchoredMenuPlacement(target: .actions, trigger: trigger, size: wide,
                                        ideal: .init(width: 206, height: 189), direction: .rightToLeft, quick: .quickRail).frame
        XCTAssertEqual(rail.maxX, wide.width - FlareSizes.navigationRailWidth - 8)
        XCTAssertEqual(rail.minY, trigger.minY + 4)
        let slide = QuickMenuSlide()
        XCTAssertTrue(slide.move(to: target, translation: .init(width: -10, height: 0), rail: true, direction: .rightToLeft))
    }
}
