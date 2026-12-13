import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

@MainActor
final class MediaSavingTests: XCTestCase {
    private let strings = FlareStrings()
    private let file = FlareFileContent(name: "a.pdf", url: "https://cdn.example/a.pdf")
    private var album: FlareMessageData {
        let photo = FlareImageContent(url: "https://cdn.example/a")
        return FlareMessageData(id: "album", senderId: "u", senderName: "U",
                                content: FlareImageGroupContent(images: [photo, photo]))
    }

    func testMediaControlsFollowThePhoneAndWideLabels() {
        var environment = EnvironmentValues()
        environment.flareOverlayHostSize = CGSize(width: FlareSizes.navigationRailMinWidth - 1, height: .zero)
        XCTAssertEqual(environment.mediaLocateTitle, strings.messageActionLocate)
        environment.flareOverlayHostSize = CGSize(width: FlareSizes.navigationRailMinWidth, height: .zero)
        XCTAssertEqual(environment.mediaLocateTitle, strings.showInFolder)
    }

    func testPhoneAndWideMenuShareTheLocateIdInTheSaveSlot() throws {
        let row = FlareMessageData(id: "f", senderId: "u", senderName: "U", content: file)
        let source = FlareMessageMenuSource(availability: { _ in .init(canReply: true, canSave: true) },
                                            mediaSaved: { _ in true }, perform: { _, _ in })
        let media = MessageMediaMenu(index: nil, state: .init(status: .done))
        for (wide, label) in [(false, strings.messageActionLocate), (true, strings.showInFolder)] {
            let copy = media.labels(for: row, wide: wide, strings: strings)
            let entries = try XCTUnwrap(source.entries(for: row, strings: copy))
            XCTAssertEqual(MessageMenuSections(entries).quick.map(\.id), ["reply", "locate"])
            XCTAssertEqual(entries.last?.label, label)
            let pointer = MessagePointerActions(source: source, message: row, strings: copy, handlesReactions: false)
            XCTAssertEqual(pointer.items.last?.label, label)
            let sheet = MessageListView.menuSheet(row, menu: source, strings: copy, onReact: nil, done: {})
            XCTAssertNoThrow(try sheet.inspect().find(text: label))
            XCTAssertThrowsError(try sheet.inspect().find(text: strings.messageActionSave))
        }
    }

    func testAlbumSheetPreservesOriginalIndexAndNeverSavesTheWholeAlbum() throws {
        let row = album
        var received: [Int] = []
        var actions: [FlareMediaSaveAction] = []
        var allowed = true
        let source = FlareMessageMenuSource(availability: { _ in .init(canSave: allowed) },
                                            albumAction: { _, index, action in
                                                received.append(index)
                                                actions.append(action)
                                            }, perform: { _, _ in XCTFail("whole album") })
        for index in [nil, -1, 2] as [Int?] {
            let menu = source.targeting(row, index: index, state: nil)
            XCTAssertEqual(menu.entries(for: row, strings: strings), [])
            menu.perform(row, "save")
        }
        for state in [FlareMediaDownloadStatus.idle, .done, .moved] {
            let media = MessageMediaMenu(index: 1, state: .init(status: state))
            let menu = source.targeting(row, index: media.index, state: media.state)
            let copy = media.labels(for: row, wide: false, strings: strings)
            let entry = try XCTUnwrap(menu.entries(for: row, strings: copy)?.first)
            XCTAssertEqual(entry.id, state == .done ? "locate" : "save")
            XCTAssertTrue(entry.label.contains(strings.imagePreviewPosition(2, 2)))
            if state == .moved { XCTAssertTrue(entry.label.contains(strings.mediaResave)) }
            let sheet = MessageListView.menuSheet(row, menu: menu, strings: copy, onReact: nil, done: {})
            try sheet.inspect().find(button: entry.label).tap()
        }
        allowed = false
        let revoked = source.targeting(row, index: 0, state: .init(status: .done))
        XCTAssertEqual(revoked.entries(for: row, strings: strings), [])
        revoked.perform(row, "locate")
        XCTAssertEqual(received, [1, 1, 1])
        XCTAssertEqual(actions, [.save, .locate, .save])
    }

    func testSecondaryClickResolvesOnlyAnActualTile() {
        let frames = [0: CGRect(x: 0, y: 0, width: 80, height: 80),
                      1: CGRect(x: 84, y: 0, width: 80, height: 80)]
        XCTAssertEqual(MessageAlbumTiles.index(at: CGPoint(x: 100, y: 20), frames: frames), 1)
        XCTAssertNil(MessageAlbumTiles.index(at: CGPoint(x: 82, y: 20), frames: frames))
    }

    func testFileMovedAndDownloadFailedAreDifferentInlineRetries() throws {
        var calls = 0
        for status in [FlareMediaDownloadStatus.failed, .moved] {
            let body = MessageContentView(content: file, mediaState: .init(status: status),
                                          onMediaDownload: { _ in calls += 1 })
            let issue = try body.inspect().find(MediaDownloadIssueView.self)
            let label = status == .failed ? strings.mediaDownloadFailed : "\(strings.mediaFileMoved) · \(strings.mediaResave)"
            try issue.find(button: label).tap()
            XCTAssertEqual(issue.findAll(ViewType.Button.self).count, 1)
        }
        XCTAssertEqual(calls, 2)
        for status in [FlareMediaDownloadStatus.idle, .downloading, .done] {
            XCTAssertNil(FlareMediaDownloadState(status: status).issueLabel(strings: strings))
        }
    }

    func testAlbumRowRetriesOnlyTheFailedTile() throws {
        let row = album
        var retried: [Int] = []
        let key = try XCTUnwrap(flareMediaDownloadStateKey(row, imageIndex: 1))
        let gallery = FlareImageGallerySource(messages: [row], download: nil, albumAction: { _, index, action in
            XCTAssertEqual(action, .save)
            retried.append(index)
        }, states: [key: .init(status: .failed)])
        let view = MessageContentView(content: row.content)
            .mediaDefaults(FlareMediaSession(), messageId: row.id, gallery: gallery)
        let issues = try view.inspect().findAll(MediaDownloadIssueView.self)
        XCTAssertEqual(issues.count, 1)
        try XCTUnwrap(issues.first).find(ViewType.Button.self).tap()
        XCTAssertEqual(retried, [1])
    }
}

#if os(macOS)
import AppKit

private struct AlbumFrames: PreferenceKey {
    static let defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value = nextValue()
    }
}

extension MediaSavingTests {
    /// Hit the actual second button, with two indistinguishable source URLs and a receipt only on the second.
    func testSecondaryClickOnSecondAlbumTileOffersItsOwnFolder() throws {
        _ = NSApplication.shared
        let size = NSSize(width: 480, height: 540)
        let row = album
        let key = try XCTUnwrap(flareMediaDownloadStateKey(row, imageIndex: 1))
        let source = FlareMessageMenuSource(availability: { _ in .init(canSave: true) },
                                            albumAction: { _, _, _ in }, perform: { _, _ in XCTFail("whole message") })
        var tiles: [Int: CGRect] = [:]
        var items: [FlareActionItem] = []
        let screen = MessageListView(messages: [row], currentUserId: "me",
                                     mediaDownloadStates: [key: .init(status: .done)], menu: source)
            .environment(\.flareShellResponsiveMode, .tablet)
            .frame(width: size.width, height: size.height)
            .overlayPreferenceValue(MessageAlbumTiles.self) { anchors in
                GeometryReader { proxy in
                    Color.clear.allowsHitTesting(false)
                        .preference(key: AlbumFrames.self, value: anchors.mapValues { proxy[$0] })
                }
            }
            .onPreferenceChange(AlbumFrames.self) { tiles = $0 }
            .onPreferenceChange(MessageMenuItemsKey.self) { items = $0 }
        let host = NSHostingView(rootView: screen)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.contentView = host
        host.setFrameSize(size)
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        let deadline = Date().addingTimeInterval(2)
        while tiles[1] == nil && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        let tile = try XCTUnwrap(tiles[1])
        let point = NSPoint(x: tile.midX, y: size.height - tile.midY)
        for type in [NSEvent.EventType.rightMouseDown, .rightMouseUp] {
            let event = try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            NSApp.sendEvent(event)
        }
        let opened = Date().addingTimeInterval(2)
        while items.isEmpty && Date() < opened { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        XCTAssertEqual(items.map(\.id), ["locate"])
        XCTAssertEqual(items.first?.label, "\(strings.showInFolder) · \(strings.imagePreviewPosition(2, 2))")
    }
}
#endif
