import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

final class VoicePlayerTests: XCTestCase {
    private let strings = FlareStrings()
    private let clip = FlareAudioContent(url: "https://cdn.example.com/voice.m4a", durationSec: 8)

    @MainActor
    private func player(_ body: some View) throws -> VoicePlayerView {
        try body.inspect().find(VoicePlayerView.self).actualView()
    }

    @MainActor
    private func toggle(_ body: some View, playing: Bool = false) throws {
        let label = playing ? strings.pause : strings.play
        try body.inspect().find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == label }).tap()
    }

    @MainActor
    func testWaveformUsesAccentAtRestAndDimsOnlyTheUnplayedPortion() {
        for colors in [FlareColors.violetLight, .violetDark] {
            for outbound in [false, true] {
                let ink = outbound ? colors.messageOutgoingForeground : colors.primaryText
                let idle = FlareVoiceWaveform(colors: colors, outbound: outbound, played: 0)
                XCTAssertEqual(idle.color(at: 0), ink.opacity(0.76))
                let active = FlareVoiceWaveform(colors: colors, outbound: outbound, played: 16)
                XCTAssertEqual(active.color(at: 15), ink)
                XCTAssertEqual(active.color(at: 16), ink.opacity(0.34))
            }
        }
    }

    @MainActor
    func testVoiceDiscSitsInsideTheFullPlayTargetAndInvertsOnSentBubbles() throws {
        for outgoing in [false, true] {
            let media = FlareMediaSession(voice: FlareVoicePlayback(engine: FakeVoiceEngine()))
            let message = FlareMessageData(id: "m", senderId: outgoing ? "me" : "peer", senderName: "Ann", content: clip)
            let body = MessageBubbleView(message: message, currentUserId: "me").mediaDefaults(media)
            let tree = try player(body).inspect()
            let play = try tree.find(ViewType.Button.self, where: { try $0.accessibilityLabel().string() == self.strings.play })
            let hit = try play.labelView().flexFrame()
            XCTAssertEqual(hit.minWidth, 44)
            XCTAssertEqual(hit.minHeight, 44)
            let disc = try play.find(FlareVoicePlayDisc.self)
            XCTAssertEqual(try disc.actualView().outbound, outgoing)
            let circle = try disc.find(ViewType.Image.self).fixedFrame()
            XCTAssertEqual(circle.width, 34)
            XCTAssertEqual(circle.height, 34)
            XCTAssertEqual(try tree.find(button: "1×").labelView().fixedHeight(), 44)
            XCTAssertThrowsError(try tree.find(button: strings.showTranscript))
            let external = MessageBubbleView(message: message, currentUserId: "me", onMediaAction: { _, _ in })
            XCTAssertEqual(try external.inspect().find(FlareVoicePlayDisc.self).actualView().outbound, outgoing)
        }
    }

    @MainActor
    func testReceivedBubbleCyclesSpeedWithoutRestartingOrUnpausing() throws {
        let engine = FakeVoiceEngine()
        let media = FlareMediaSession(voice: FlareVoicePlayback(engine: engine))
        let message = FlareMessageData(id: "m", senderId: "peer", senderName: "Ann", content: clip)
        let body = MessageBubbleView(message: message, currentUserId: "me").mediaDefaults(media)
        try player(body).inspect().find(button: "1×").tap()
        XCTAssertTrue(engine.rates.isEmpty)
        try toggle(body)
        XCTAssertEqual(engine.rates, [1.5])
        engine.onProgress?(3)
        try player(body).inspect().find(button: "1.5×").tap()
        XCTAssertEqual(engine.rates, [1.5, 2])
        XCTAssertEqual(media.voice.elapsed, 3)
        try toggle(body, playing: true)
        try player(body).inspect().find(button: "2×").tap()
        XCTAssertEqual(media.voice.phase, .paused)
        XCTAssertEqual(engine.rates, [1.5, 2])
        try toggle(body)
        XCTAssertEqual(engine.rates, [1.5, 2, 1])
        XCTAssertEqual(engine.played.count, 1)
    }

    @MainActor
    func testScrubCuesPausedVoiceAndMovesPlayingVoiceWithinBounds() throws {
        let engine = FakeVoiceEngine()
        let playback = FlareVoicePlayback(engine: engine)
        let body = FlareVoiceMessageBody(content: clip, id: "m", playback: playback)
        let seek = try XCTUnwrap(player(body).onSeek)
        seek(0.25)
        XCTAssertTrue(engine.rates.isEmpty)
        XCTAssertEqual(playback.phase, .paused)
        XCTAssertEqual(engine.positions, [2])
        XCTAssertNoThrow(try body.inspect().find(text: "0:06"))
        try toggle(body)
        seek(0.75)
        XCTAssertEqual(playback.phase, .playing)
        XCTAssertEqual(engine.positions, [2, 6])
        XCTAssertEqual(try player(body).progress, 0.75)
        XCTAssertNoThrow(try body.inspect().find(text: "0:02"))
        seek(-0.1)
        seek(1.5)
        seek(.nan)
        XCTAssertEqual(engine.positions, [2, 6, 0, 8])
        FlareVoicePlayback.stopCurrent()
        XCTAssertNil(playback.activeId)
        XCTAssertEqual(try player(body).progress, 0)
    }

    @MainActor
    func testUnknownDurationUsesMeasuredLengthOnlyForThePlayingItem() throws {
        let engine = FakeVoiceEngine()
        let playback = FlareVoicePlayback(engine: engine)
        let audio = FlareAudioContent(url: clip.url)
        let a = FlareVoiceMessageBody(content: audio, id: "a", playback: playback)
        let b = FlareVoiceMessageBody(content: audio, id: "b", playback: playback)
        try toggle(a)
        engine.onDuration?(.nan)
        engine.onProgress?(2.1)
        XCTAssertNil(try player(a).onSeek)
        XCTAssertNoThrow(try a.inspect().find(text: "0:02"))
        engine.onDuration?(8.5)
        try XCTUnwrap(player(a).onSeek)(0.5)
        XCTAssertEqual(engine.positions, [4.25])
        XCTAssertEqual(try player(a).progress, 0.5)
        XCTAssertNil(try player(b).onSeek)
        try toggle(b)
        XCTAssertNil(try player(b).onSeek)
        XCTAssertEqual(try player(b).progress, 0)
    }

    @MainActor
    func testWaveformDragMapsBothDirectionsAndClampsOutsideTheTrack() {
        XCTAssertEqual(VoicePlayerView.fraction(at: 30, width: 120, rtl: false), 0.25)
        XCTAssertEqual(VoicePlayerView.fraction(at: 30, width: 120, rtl: true), 0.75)
        XCTAssertEqual(VoicePlayerView.fraction(at: -1, width: 120, rtl: false), 0)
        XCTAssertEqual(VoicePlayerView.fraction(at: 140, width: 120, rtl: false), 1)
        XCTAssertEqual(VoicePlayerView.fraction(at: 0, width: 0, rtl: true), 0)
    }
}
