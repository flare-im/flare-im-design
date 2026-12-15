import AVFoundation
import SwiftUI
import ViewInspector
import XCTest
@testable import FlareIMUI

/// The clock and microphone are controlled. Clip assembly uses real PCM wave files.
@MainActor
final class InlineVoiceComposerTests: XCTestCase {
    private let strings = FlareStrings()

    private final class Take: InlineVoiceSegment {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).wav")
        var currentTime: TimeInterval
        var amplitude: Double { 0.5 }
        var stopped = false

        init(_ seconds: TimeInterval) { currentTime = seconds }
        func stop() { stopped = true }

        func writeWave() throws {
            let frames = AVAudioFrameCount(currentTime * 16_000)
            let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
            buffer.frameLength = frames
            let channel = try XCTUnwrap(buffer.floatChannelData?[0])
            channel.initialize(repeating: 0, count: Int(frames))
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: buffer)
        }
    }

    private func recorder(_ take: Take) -> InlineVoiceCapture {
        InlineVoiceCapture(requestAccess: { true }, record: { _, _ in take })
    }

    private func bar(_ capture: InlineVoiceCapture) -> InlineVoiceBar {
        InlineVoiceBar(capture: capture, disabled: false, sendAtLimit: true,
                       onKeyboard: { XCTFail("Unexpected close") }, onSend: { _, _ in
                           XCTFail("Unexpected submission")
                           return false
                       })
    }

    func testRecordingPreviewCuesWithoutPlayingAndHoldsPositionUntilFinish() async throws {
        let take = Take(8), engine = FakeVoiceEngine()
        try take.writeWave()
        let capture = InlineVoiceCapture(requestAccess: { true }, engine: engine, record: { _, _ in take })
        defer { capture.cancel() }
        await capture.start(onLimit: nil)
        capture.pause()
        await capture.seek(to: -1)
        XCTAssertEqual(engine.positions, [0])
        XCTAssertTrue(engine.rates.isEmpty)
        XCTAssertFalse(capture.playing)
        await capture.seek(to: 2)
        await capture.preview()
        XCTAssertTrue(capture.playing)
        engine.onProgress?(3.75)
        await capture.preview()
        XCTAssertFalse(capture.playing)
        XCTAssertEqual(capture.previewPosition, 3.75)
        await capture.preview()
        await capture.seek(to: 15)
        XCTAssertTrue(capture.playing)
        XCTAssertEqual(engine.positions, [0, 2, 8])
        engine.onFinish?()
        XCTAssertEqual(capture.previewPosition, 0)
        XCTAssertFalse(capture.playing)
    }

    func testReadyShowsLocalizedLimitAndElapsedHasUnpaddedMinutes() throws {
        let ready = bar(InlineVoiceCapture())
        XCTAssertNoThrow(try ready.inspect().find(text: "最长 65 秒"))
        XCTAssertEqual(FlareStrings.english.voiceMaxDuration, "Up to {seconds} s")
        XCTAssertEqual(flareVoiceDuration(0), "0:00")
        XCTAssertEqual(flareVoiceDuration(8), "0:08")
        XCTAssertEqual(flareVoiceDuration(65), "1:05")
    }

    func testDiscardPausesFirstAndCancellationKeepsTheTake() async throws {
        let take = Take(8)
        let capture = recorder(take)
        let view = bar(capture)
        await view.start()
        try view.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.inlineVoiceComposerDiscard
        }).tap()
        XCTAssertTrue(take.stopped)
        XCTAssertEqual(capture.state, .confirmingDiscard)
        XCTAssertNoThrow(try view.inspect().find(text: strings.voiceDiscardConfirm))
        try view.inspect().find(button: strings.cancel).tap()
        XCTAssertEqual(capture.state, .paused)
        XCTAssertEqual(capture.elapsed, 8)
        XCTAssertNoThrow(try view.inspect().find(text: "0:08"))
        XCTAssertTrue(capture.canSend)
        capture.requestDiscard()
        try view.inspect().find(button: strings.inlineVoiceComposerDiscard).tap()
        XCTAssertEqual(capture.state, .idle)
        XCTAssertEqual(capture.elapsed, 0)
        XCTAssertFalse(capture.canSend)
    }

    func testTooShortCanResumeAndSendFromTheQuarterSecondBoundary() async throws {
        let short = Take(0.249), remainder = Take(0.001)
        var takes = [short, remainder]
        let capture = InlineVoiceCapture(requestAccess: { true }) { available, _ in
            XCTAssertEqual(available, InlineVoiceCapture.limit - (takes.count == 2 ? 0 : short.currentTime))
            return takes.removeFirst()
        }
        defer { capture.cancel() }
        await bar(capture).start()
        capture.pause()
        XCTAssertNoThrow(try bar(capture).inspect().find(text: strings.voiceTooShort))
        XCTAssertFalse(capture.canSend)
        let sent = await capture.send { _, _ in XCTFail("Too short"); return true }
        XCTAssertFalse(sent)
        XCTAssertTrue(capture.canResume)
        await bar(capture).start()
        capture.pause()
        XCTAssertNil(capture.failure)
        XCTAssertTrue(capture.canSend)
    }

    func testLimitCombinesTakesOnceAndReturnsToKeyboardOnlyAfterAcceptance() async throws {
        let first = Take(8), second = Take(57)
        try first.writeWave()
        try second.writeWave()
        var takes = [first, second]
        var available: [TimeInterval] = []
        let capture = InlineVoiceCapture(requestAccess: { true }) { remaining, _ in
            available.append(remaining)
            return takes.removeFirst()
        }
        defer { capture.cancel() }
        let closed = expectation(description: "Composer returned to keyboard")
        var submissions = 0
        let view = InlineVoiceBar(capture: capture, disabled: false, sendAtLimit: true, onKeyboard: {
            XCTAssertEqual(submissions, 1)
            closed.fulfill()
        }, onSend: { url, duration in
            defer { try? FileManager.default.removeItem(at: url) }
            submissions += 1
            XCTAssertEqual(duration, 65_000)
            XCTAssertEqual(try? AVAudioFile(forReading: url).length, AVAudioFramePosition(65 * 16_000))
            return true
        })
        await view.start()
        capture.pause()
        await view.start()
        capture.finished(url: first.url, success: true)
        XCTAssertEqual(capture.state, .recording)
        capture.finished(url: second.url, success: true)
        capture.finished(url: second.url, success: true)
        capture.tick()
        await fulfillment(of: [closed], timeout: 3)
        XCTAssertEqual(available, [65, 57])
        XCTAssertEqual(submissions, 1)
        XCTAssertEqual(capture.state, .idle)
    }

    func testDelayedMeterAtLimitCannotResubmitAfterRejectionAndRetryKeepsTheFile() async throws {
        let take = Take(65.1)
        try take.writeWave()
        let capture = recorder(take)
        defer { capture.cancel() }
        var attempted: [URL] = []
        let failed = expectation(description: "Delivery refused")
        let observation = capture.$failure.sink { reason in
            if reason == .send { failed.fulfill() }
        }
        defer { observation.cancel() }
        let view = InlineVoiceBar(capture: capture, disabled: false, sendAtLimit: true,
                                  onKeyboard: { XCTFail("Cannot close on rejection") }) { url, duration in
            attempted.append(url)
            XCTAssertEqual(duration, 65_000)
            XCTAssertEqual(try? AVAudioFile(forReading: url).length, AVAudioFramePosition(65 * 16_000))
            return false
        }
        await view.start()
        capture.tick()
        await fulfillment(of: [failed], timeout: 3)
        capture.tick()
        capture.finished(url: take.url, success: true)
        XCTAssertEqual(capture.failure, .send)
        XCTAssertFalse(capture.canResume)
        XCTAssertThrowsError(try view.inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.inlineVoiceComposerResume
        }))
        XCTAssertTrue(capture.canSend)
        XCTAssertEqual(attempted.count, 1)
        let accepted = await capture.send { url, _ in
            defer { try? FileManager.default.removeItem(at: url) }
            XCTAssertEqual(attempted, [url])
            return true
        }
        XCTAssertTrue(accepted)
        XCTAssertEqual(capture.state, .idle)
    }

    func testStandaloneRecorderWaitsForExplicitSubmission() async {
        let take = Take(65)
        let capture = recorder(take)
        defer { capture.cancel() }
        let view = InlineVoiceBar(capture: capture, disabled: false, sendAtLimit: false,
                                  onKeyboard: {}, onSend: { _, _ in XCTFail("Standalone capture"); return false })
        await view.start()
        capture.tick()
        XCTAssertEqual(capture.state, .paused)
        XCTAssertTrue(capture.canSend)
        XCTAssertFalse(capture.canResume)
    }

    func testInterruptionInvalidatesCompletionAndKeepsThePausedTake() async {
        let take = Take(8)
        let capture = recorder(take)
        defer { capture.cancel() }
        var limits = 0
        await capture.start { limits += 1 }
        capture.suspend()
        capture.finished(url: take.url, success: true)
        XCTAssertEqual(limits, 0)
        XCTAssertEqual(capture.state, .paused)
        XCTAssertEqual(capture.elapsed, 8)
    }

    func testSuspendingBetweenLimitAndSubmissionKeepsTheTakeWithoutSending() async throws {
        let take = Take(65)
        try take.writeWave()
        let capture = recorder(take)
        defer { capture.cancel() }
        var queued: Task<Void, Never>?
        await capture.start {
            queued = capture.submit({ _, _ in
                XCTFail("Suspended before delivery")
                return true
            }, onAccepted: { XCTFail("Suspended before delivery") })
        }
        capture.tick()
        capture.suspend()
        let submission = try XCTUnwrap(queued)
        await submission.value
        XCTAssertEqual(capture.state, .paused)
        XCTAssertTrue(capture.canSend)
        XCTAssertNil(capture.failure)
    }

    func testImmediateReconnectAtTheOfflineLimitWaitsForAnExplicitSend() async throws {
        let take = Take(65)
        try take.writeWave()
        let capture = recorder(take)
        defer { capture.cancel() }
        var queued: Task<Void, Never>?
        await capture.start {
            queued = capture.submit({ _, _ in
                XCTFail("The automatic submission was blocked at the limit")
                return false
            }, onAccepted: { XCTFail("Cannot close an offline take") })
        }
        capture.sendBlocked = true
        capture.tick()
        capture.sendBlocked = false
        let automatic = try XCTUnwrap(queued)
        await automatic.value
        XCTAssertEqual(capture.state, .paused)
        XCTAssertNil(capture.failure)
        let sent = await capture.send { url, duration in
            defer { try? FileManager.default.removeItem(at: url) }
            XCTAssertEqual(duration, 65_000)
            XCTAssertEqual(try? AVAudioFile(forReading: url).length, AVAudioFramePosition(65 * 16_000))
            return true
        }
        XCTAssertTrue(sent)
        XCTAssertEqual(capture.state, .idle)
    }

    func testVoicePlaybackAndRecordingPauseEachOther() async {
        let capture = recorder(Take(8))
        defer { capture.cancel() }
        let playback = FlareVoicePlayback(engine: FakeVoiceEngine())
        defer { playback.stop() }
        playback.toggle(id: "a", url: "/tmp/a.wav")
        XCTAssertEqual(playback.phase, .playing)
        await capture.start(onLimit: nil)
        XCTAssertEqual(playback.phase, .idle)
        XCTAssertEqual(capture.state, .recording)
        playback.toggle(id: "b", url: "/tmp/b.wav")
        XCTAssertEqual(capture.state, .paused)
        XCTAssertEqual(capture.elapsed, 8)
        XCTAssertEqual(playback.phase, .playing)
    }

    func testDeniedAccessLeavesTheKeyboardReachable() async throws {
        let capture = InlineVoiceCapture(requestAccess: { false }) { _, _ in
            XCTFail("Permission denied")
            return Take(0)
        }
        await bar(capture).start()
        XCTAssertEqual(capture.state, .idle)
        XCTAssertNoThrow(try bar(capture).inspect().find(text: strings.inlineVoiceComposerMicDenied))
        XCTAssertNoThrow(try bar(capture).inspect().find(ViewType.Button.self, where: {
            try $0.accessibilityLabel().string() == self.strings.back
        }))
    }
}
