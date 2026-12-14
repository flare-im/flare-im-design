#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import FlareIMUI

/// Exercise the real overlay, including ScrollView clipping and the preference path
/// from laid-out rows back to the trigger. Set FLARE_QUICK_MENU_SNAPSHOT_DIR to save PNGs.
final class QuickMenuSnapshotTests: XCTestCase {
    private let size = CGSize(width: 390, height: 320)
    private let copy = FlareAppStrings.zhCN

    private func actions(scan: Bool) -> [FlareActionItem] {
        [
            FlareActionItem(id: "chat", label: copy.shellStartChat, icon: "comment"),
            FlareActionItem(id: "add", label: copy.shellAddFriend, icon: "person-add"),
            FlareActionItem(id: "group", label: copy.shellCreateGroup, icon: "people"),
            FlareActionItem(id: "scan", label: copy.shellScan, icon: "scan", group: "tools", visible: scan)
        ]
    }

    @MainActor func testSwiftUIQuickMenuLightDarkAndSlide() throws {
        for scheme in [ColorScheme.light, .dark] {
            let suffix = scheme == .light ? "light" : "dark"
            try capture("swiftui-quick-\(suffix)", scheme: scheme)
            try capture("swiftui-quick-noscan-\(suffix)", scheme: scheme, scan: false)
            try capture("swiftui-desktop-quick-\(suffix)", scheme: scheme, rail: true)
            try capture("swiftui-quick-slide-\(suffix)", scheme: scheme, tracking: true)
        }
        try capture("swiftui-quick-rtl", scheme: .light, tracking: true, rtl: true)
    }

    @MainActor private func capture(_ name: String, scheme: ColorScheme, scan: Bool = true,
                                    rail: Bool = false, tracking: Bool = false, rtl: Bool = false) throws {
        let slide = QuickMenuSlide()
        let panel = NavigationRailMenu(layout: rail ? .quickRail : .quickPhone, slide: slide,
                                       items: actions(scan: scan), label: copy.shellQuickActions,
                                       onDismiss: { XCTFail() }, onSelect: { _ in XCTFail() })
        let colors = FlareColors.of(scheme, brand: .violet)
        let trigger = CGRect(x: rail ? 12 : rtl ? 16 : 326, y: rail ? 60 : 12, width: 48, height: 48)
        let x: CGFloat = rail ? 80 : rtl ? 16 : 206
        let point = CGPoint(x: x + 80, y: 140)
        if tracking {
            slide.move(to: point, translation: CGSize(width: 0, height: 100), rail: rail,
                       direction: rtl ? .rightToLeft : .leftToRight)
        }
        XCTAssertEqual(panel.preferredWidth, rail ? 206 : 168)
        XCTAssertEqual(panel.idealHeight, rail ? 189 : scan ? 213 : 158)
        let view = ZStack {
            colors.bgSecondary
            FlareNewActionIcon(diameter: rail ? FlareSizes.navigationRailNewSize : FlareSizes.componentHeaderNewSize)
                .quickMenuTrigger()
                .position(x: trigger.midX, y: trigger.midY)
            AnchoredMenuLayer(menu: .actions(panel), trigger: trigger, size: size)
                .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        }
        .frame(width: size.width, height: size.height)
        .environment(\.colorScheme, scheme)
        .environment(\._accessibilityReduceMotion, true)
        .environment(\.locale, Locale(identifier: "zh-CN"))
        let bitmap = try render(view, slide: slide, name: name)
        if tracking {
            XCTAssertEqual(slide.highlighted, "add", name)
            XCTAssertEqual(slide.finish(at: point, items: panel.items), "add", name)
        }
        let scale = CGFloat(bitmap.pixelsWide) / size.width
        // The hosting window already draws in sRGB. Read its samples directly
        // so AppKit doesn't convert device RGB through the monitor profile.
        var pixel = [Int](repeating: 0, count: bitmap.samplesPerPixel)
        bitmap.getPixel(&pixel, atX: Int((x + 14) * scale), y: Int(140 * scale))
        let expected = try XCTUnwrap(NSColor(tracking ? colors.bgSelected : colors.bgPrimary).usingColorSpace(.sRGB))
        let rgb = [expected.redComponent, expected.greenComponent, expected.blueComponent]
        XCTAssertEqual(Array(pixel.prefix(3)), rgb.map { Int(($0 * 255).rounded()) }, name)
    }

    @MainActor private func mount(_ view: some View, size: CGSize) -> NSWindow {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.colorSpace = .sRGB
        window.contentView = host
        host.setFrameSize(size)
        host.layoutSubtreeIfNeeded()
        return window
    }

    @MainActor private func render(_ view: some View, slide: QuickMenuSlide, name: String) throws -> NSBitmapImageRep {
        let window = mount(view, size: size)
        let host = try XCTUnwrap(window.contentView)
        // The first pass measures the rows. A wrapped row needs another layout
        // pass to resize the viewport before reporting its visible hit area.
        for _ in 0..<50 {
            guard slide.tracking && slide.highlighted == nil else { break }
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            host.layoutSubtreeIfNeeded()
        }
        return try snapshot(host, name: name)
    }

    @MainActor private func snapshot(_ host: NSView, name: String) throws -> NSBitmapImageRep {
        host.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        if let output = ProcessInfo.processInfo.environment["FLARE_QUICK_MENU_SNAPSHOT_DIR"] {
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: output).appendingPathComponent("\(name).png"))
        }
        return bitmap
    }

    /// Present through the shell. Drawing AnchoredMenuLayer alone misses changes
    /// to the enabled state inherited by the page and the actual trigger.
    private struct Inbox: View {
        let rail: Bool
        let items: [FlareActionItem]
        let onRow: (ConversationRowData) -> Void
        @State private var presented = false

        var body: some View {
            let header = NavigationRailHeaderView(
                userId: "me", displayName: "Ada", newLabel: "New", searchLabel: "Search",
                items: items, menuPresented: $presented, onProfile: {}, onSearch: {}, onSelect: { _ in XCTFail() })
            let chats = FlareApplicationNavigationItem(id: "chats", label: "消息", icon: "chats")
            IMAppKitView(groups: [.init(id: "main", items: [chats])], activeID: chats.id,
                         navigationHeader: AnyView(header), onNavigate: { _ in XCTFail() }) { _ in
                AnyView(page)
            }
        }

        private var page: some View {
            VStack(spacing: 0) {
                if !rail {
                    ScreenHeaderView(title: "消息", actions: {
                        ActionMenuView(items: items, accessibilityLabel: "New", presentation: .quick,
                                       onSelect: { _ in XCTFail() }) { FlareNewActionIcon() }
                    })
                    SearchBarView(text: .constant(""), placeholder: "搜索", readOnly: true, onActivate: { XCTFail() })
                }
                FilterTabsView(options: [.init(value: "all", label: "全部"), .init(value: "new", label: "未读")],
                               selection: .constant("all"), appearance: .quiet)
                ScrollView { rows }
            }
        }

        private var rows: some View {
            VStack(spacing: 0) {
                ForEach(0..<10) { id in
                    ConversationRowView(item: .init(id: "\(id)", title: "Chat \(id)", preview: "Hello"),
                                        onSelect: onRow, compact: rail)
                }
            }
        }
    }

    @MainActor func testQuickMenuKeepsPageAndTriggerAppearanceAndConsumesOutsideTap() throws {
        for rail in [false, true] {
            for scheme in [ColorScheme.light, .dark] {
                try checkInbox(rail: rail, scheme: scheme)
            }
        }
    }

    @MainActor func testMomentOptionsStayAboveTheFeedAndLeaveNoSurfaceBehind() throws {
        for compact in [true, false] {
            try checkMomentOptions(compact: compact)
        }
    }

    @MainActor private func checkMomentOptions(compact: Bool) throws {
        let size = CGSize(width: compact ? 390 : 1040, height: 640)
        let feedback = FlareFeedback(announce: { _ in })
        let author = MomentAuthor(id: "me", name: "Fixture")
        let post = Moment(id: "p", author: author, text: "A walk", time: "10:00",
                          likes: [.init(id: author.id, name: author.name)],
                          comments: [.init(id: "c", author: author, text: "Comment")], likedBySelf: true)
        var frames: [CGRect] = []
        var selected: [String] = []
        let feed = ScrollView {
            MomentCardView(moment: post, canDelete: true, onOpen: { XCTFail() }, onShare: { selected.append("share") },
                           onLike: { XCTFail() }, onComment: { XCTFail() }, onDelete: { XCTFail() }, appearance: .feed)
                .background(GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    Color.clear.task(id: frame) { frames.append(frame) }
                })
        }
        // The app places its feed inside IMAppKitView, which passes this mode down.
        .environment(\.flareShellResponsiveMode, resolveApplicationResponsiveMode(width: size.width))
        .flareFeedbackHost(feedback)
        .environment(\._accessibilityReduceMotion, true)
        .frame(width: size.width, height: size.height)
        let window = mount(feed, size: size)
        let host = try XCTUnwrap(window.contentView)
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        window.displayIfNeeded()
        waitFor("Feed layout") { frames.last?.width == size.width }
        let original = try XCTUnwrap(frames.last)
        frames.removeAll()
        let name = "swiftui-moment-\(compact ? "phone" : "wide")"
        let before = try snapshot(host, name: "\(name)-before")
        let point = host.convert(CGPoint(x: 100, y: 100), to: host.superview)
        let list = try XCTUnwrap(host.hitTest(point)?.enclosingScrollView)
        try click(window, at: CGPoint(x: size.width - 38, y: 40)) {
            feedback.layers.count == 1 && host.hitTest(point)?.enclosingScrollView !== list
        }
        XCTAssertEqual(feedback.layers.map(\.kind), compact ? [.sheet] : [.modal], name)
        _ = try snapshot(host, name: "\(name)-open")
        // The first row sits at the bottom of a phone, just under the ellipsis on a wide screen.
        let share = compact ? CGPoint(x: 85, y: size.height - 110) : CGPoint(x: size.width - 100, y: 90)
        try click(window, at: share) { feedback.layers.isEmpty && host.hitTest(point)?.enclosingScrollView === list }
        XCTAssertEqual(selected, ["share"], name)
        let after = try snapshot(host, name: "\(name)-closed")
        XCTAssertTrue(frames.allSatisfy { $0 == original }, "The open menu moved the feed \(frames)")
        let bodyAndComments = CGRect(x: 0, y: 72, width: size.width, height: original.height - 72)
        assertUnchanged(bodyAndComments, width: size.width, before: before, after: after, name: name)
    }

    @MainActor private func checkInbox(rail: Bool, scheme: ColorScheme) throws {
        let name = "swiftui-\(rail ? "rail" : "phone")-\(scheme)"
        let size = CGSize(width: rail ? 920 : 390, height: 480)
        let feedback = FlareFeedback()
        var opened: [String] = []
        let view = Inbox(rail: rail, items: actions(scan: true), onRow: { opened.append($0.id) })
            .background(FlareColors.of(scheme, brand: .violet).bgPrimary)
            .flareFeedbackHost(feedback)
            .environment(\.colorScheme, scheme)
            .environment(\._accessibilityReduceMotion, true)
            .frame(width: size.width, height: size.height)
        let window = mount(view, size: size)
        let host = try XCTUnwrap(window.contentView)
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        window.displayIfNeeded()
        let trigger = rail ? CGPoint(x: 36, y: 98) : CGPoint(x: 354, y: 28)
        let row = CGPoint(x: 122, y: 355)
        let before = try snapshot(host, name: "\(name)-closed")
        let hitPoint = host.convert(row, to: host.superview)
        let list = try XCTUnwrap(host.hitTest(hitPoint)?.enclosingScrollView)
        try click(window, at: trigger) { feedback.layers.count == 1 }
        XCTAssertEqual(feedback.layers.map(\.kind), [.modal], name)
        let after = try snapshot(host, name: "\(name)-open")
        let shield = try XCTUnwrap(host.hitTest(hitPoint))
        XCTAssertNil(shield.enclosingScrollView, "Outside gestures must not reach the list")
        // Compare exposed controls and the edge of the disc opposite the menu.
        // The menu shadow legitimately overlaps the near side of the trigger.
        let page = rail ? CGRect(x: 80, y: 320, width: 140, height: 130)
                        : CGRect(x: 0, y: 56, width: 140, height: 340)
        let plus = rail ? CGRect(x: trigger.x - 20, y: trigger.y - 8, width: 16, height: 16)
                        : CGRect(x: trigger.x - 8, y: trigger.y - 20, width: 16, height: 7)
        for region in [page, plus] {
            assertUnchanged(region, width: size.width, before: before, after: after, name: name)
        }
        // Send the same scroll input to the hit-tested view before and after dismissal.
        let scroll = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                                          wheel1: -80, wheel2: 0, wheel3: 0).flatMap(NSEvent.init(cgEvent:)))
        let origin = list.contentView.bounds.origin
        shield.scrollWheel(with: scroll)
        try click(window, at: row) { feedback.layers.isEmpty }
        XCTAssertEqual(list.contentView.bounds.origin, origin, name)
        XCTAssertTrue(opened.isEmpty, name)
        let restored = try XCTUnwrap(host.hitTest(hitPoint))
        XCTAssertTrue(restored.enclosingScrollView === list)
        try click(window, at: row) { !opened.isEmpty }
        XCTAssertEqual(opened.count, 1, name)
        restored.scrollWheel(with: scroll)
        waitFor("The list should scroll again after dismissal") { list.contentView.bounds.origin != origin }
    }

    private func assertUnchanged(_ region: CGRect, width: CGFloat, before: NSBitmapImageRep,
                                 after: NSBitmapImageRep, name: String) {
        let scale = CGFloat(before.pixelsWide) / width
        var closed = [Int](repeating: 0, count: before.samplesPerPixel)
        var open = [Int](repeating: 0, count: after.samplesPerPixel)
        for y in Int(region.minY * scale)..<Int(region.maxY * scale) {
            for x in Int(region.minX * scale)..<Int(region.maxX * scale) {
                before.getPixel(&closed, atX: x, y: y)
                after.getPixel(&open, atX: x, y: y)
                if closed != open { return XCTFail("\(name) at (\(x), \(y)) changed from \(closed) to \(open)") }
            }
        }
    }

    @MainActor private func click(_ window: NSWindow, at point: CGPoint, until done: () -> Bool) throws {
        let location = CGPoint(x: point.x, y: window.contentLayoutRect.height - point.y)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            window.sendEvent(event)
        }
        waitFor("Click at \(point) did not reach its target", until: done)
    }

    @MainActor private func waitFor(_ message: String, until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(2)
        while !done() && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertTrue(done(), message)
    }

    @MainActor func testWrappedLabelExpandsTheRowAndClipsToTheViewport() throws {
        let long = FlareActionItem(id: "long", label: String(repeating: "Long label ", count: 20), icon: "comment")
        let slide = QuickMenuSlide()
        let panel = NavigationRailMenu(layout: .quickPhone, slide: slide, items: [long],
                                       label: "Actions", onDismiss: {}, onSelect: { _ in })
        let trigger = CGRect(x: 326, y: 12, width: 48, height: 48)
        let view = AnchoredMenuLayer(menu: .actions(panel), trigger: trigger, size: size)
            .frame(width: size.width, height: size.height)
        let point = CGPoint(x: 230, y: 190)
        XCTAssertGreaterThan(point.y, trigger.maxY + 4 + panel.idealHeight)
        slide.move(to: point, translation: .init(width: 0, height: 140), rail: false, direction: .leftToRight)
        _ = try render(view, slide: slide, name: "swiftui-wrapped")
        XCTAssertEqual(slide.highlighted, long.id)
        slide.move(to: CGPoint(x: 200, y: 190), translation: .zero, rail: false, direction: .leftToRight)
        XCTAssertNil(slide.highlighted, "Wrapping must not widen the menu past 168 pt")
        XCTAssertNil(slide.finish(at: CGPoint(x: 230, y: 318), items: [long]))
    }
}
#endif
