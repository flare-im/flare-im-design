import AVFoundation
import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class VideoControlsTests: XCTestCase {
    func testSeekingToEndOffersReplayAndSeekingBackOffersPlay() {
        var timeline = FlareVideoTimeline()
        timeline.update(position: 12, duration: 65, bufferedUntil: 32.5)
        XCTAssertEqual(timeline.buffered, 0.5)
        XCTAssertEqual(timeline.clock(at: nil), "0:12 / 1:05")
        XCTAssertEqual(timeline.clock(at: 0.5), "0:32 / 1:05")
        XCTAssertEqual(timeline.position, 12)
        XCTAssertEqual(timeline.seek(2), 65)
        XCTAssertEqual(timeline.action, .replay)
        XCTAssertEqual(timeline.seek(-1), 0)
        XCTAssertEqual(timeline.action, .play)
        timeline.playing = true
        XCTAssertEqual(timeline.action, .pause)
        timeline.ended = true
        timeline.update(position: 64.95, duration: 65, bufferedUntil: 80)
        XCTAssertEqual(timeline.action, .replay)
        XCTAssertEqual(timeline.fraction, 1)
        XCTAssertEqual(timeline.buffered, 1)
    }

    func testUnresolvedMediaTimeDoesNotAllowSeekingOrInvalidGeometry() {
        var timeline = FlareVideoTimeline()
        timeline.update(position: .nan, duration: .infinity, bufferedUntil: .nan)
        XCTAssertEqual(timeline.fraction, 0)
        XCTAssertEqual(timeline.buffered, 0)
        XCTAssertEqual(timeline.clock(at: nil), "0:00 / 0:00")
        XCTAssertNil(timeline.seek(0.5))
        timeline.update(position: -1, duration: 15, bufferedUntil: -1)
        XCTAssertEqual(timeline.position, 0)
        XCTAssertEqual(timeline.buffered, 0)
        XCTAssertNil(timeline.seek(.nan))
    }

    @MainActor
    func testFrameTapAndNamedControlsTogglePlayback() throws {
        let strings = FlareStrings()
        var timeline = FlareVideoTimeline()
        timeline.update(position: 12, duration: 65, bufferedUntil: 32.5)
        for playing in [false, true] {
            timeline.playing = playing
            var toggles = 0
            let controls = FlareVideoControls(player: AVPlayer(), timeline: timeline,
                                              toggle: { toggles += 1 }, seek: { _ in })
            let tree = try controls.inspect()
            XCTAssertNoThrow(try tree.find(text: "0:12 / 1:05"))
            let button = try tree.find(ViewType.Button.self)
            XCTAssertEqual(try button.accessibilityLabel().string(), playing ? strings.pause : strings.play)
            try button.tap()
            try tree.find(ViewType.ZStack.self).callOnTapGesture()
            XCTAssertEqual(toggles, 2)
        }
    }

    @MainActor
    func testLoadingUsesKitIndicator() throws {
        let surface = FlareVideoSurface(playback: FlareVideoPlayback(), onClose: {})
        let indicator = try surface.inspect().find(FlareRefreshIndicator.self)
        XCTAssertEqual(try indicator.accessibilityLabel().string(), FlareStrings().loading)
    }
}
