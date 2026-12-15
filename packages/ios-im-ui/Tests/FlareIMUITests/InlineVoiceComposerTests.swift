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
        var amplitude = 0.5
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
        XCTAssertNoThrow(try bar(capture).inspect().find(text: "录音太短，请继续"))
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

extension InlineVoiceComposerTests {
    private func noSend(_ url: URL, _ ms: Int) async -> Bool {
        XCTFail("Unexpected voice submission")
        return false
    }

    private func hold(_ take: Take) -> ComposerVoice {
        ComposerVoice(capture: recorder(take)) { delay in
            if delay != .milliseconds(280) { try await Task.sleep(for: delay) }
        }
    }

    func testTapShowsTransientTipWithoutAccessAndAnotherPressOrTypingDismissesIt() async {
        let capture = InlineVoiceCapture(
            requestAccess: {
                XCTFail("Permission on tap")
                return true
            },
            record: { _, _ in
                XCTFail("Recorder on tap")
                return Take(0)
            })
        var sleeps: [Duration] = []
        let voice = ComposerVoice(capture: capture) { delay in sleeps.append(delay) }
        let press = voice.press(pointer: false, blocked: false, send: noSend)
        voice.release()
        XCTAssertEqual(voice.tip, .hold(false))
        await press?.value
        await voice.tipTask?.value
        XCTAssertEqual(sleeps.last, .milliseconds(1800))
        XCTAssertNil(voice.tip)
        voice.show(.hold(true))
        voice.press(pointer: true, blocked: false, send: noSend)
        XCTAssertNil(voice.tip)
        voice.release()
        XCTAssertEqual(voice.tip, .hold(true))
        voice.hideTip()
        XCTAssertNil(voice.tip)
        XCTAssertEqual(capture.state, .idle)
    }

    func testHoldWaitsFor280MillisecondsAndDriftBeforeThenSuppressesIt() async {
        let take = Take(0)
        var requested = 0
        let capture = InlineVoiceCapture(
            requestAccess: {
                requested += 1
                return true
            }, record: { _, _ in take })
        let voice = ComposerVoice(capture: capture) { delay in
            if delay == .milliseconds(1800) { return }
            XCTAssertEqual(delay, .milliseconds(280))
            XCTAssertEqual(requested, 0)
        }
        let moved = voice.press(pointer: false, blocked: false, send: noSend)
        voice.move(CGSize(width: 12, height: 10))
        voice.move(.zero)
        await moved?.value
        voice.release()
        XCTAssertNil(voice.tip)
        XCTAssertEqual(requested, 0)
        let steady = voice.press(pointer: false, blocked: false, send: noSend)
        voice.move(CGSize(width: 9, height: 12))
        await steady?.value
        XCTAssertEqual(requested, 1)
        XCTAssertEqual(capture.state, .recording)
        XCTAssertEqual(capture.elapsed, 0)
        voice.escape()
        XCTAssertTrue(take.stopped)
        XCTAssertEqual(capture.state, .idle)
    }

    func testSlideBackAndReleaseSendExactlyOnceAtQuarterSecond() async throws {
        for pointer in [true, false] {
            let take = Take(0.25)
            try take.writeWave()
            var sends = [Int]()
            let voice = hold(take)
            await voice.press(pointer: pointer, blocked: false) { url, duration in
                sends.append(duration)
                try? FileManager.default.removeItem(at: url)
                return true
            }?.value
            let edge = CGSize(width: 0, height: pointer ? -48 : -80)
            voice.move(edge)
            XCTAssertFalse(voice.cancelling)
            voice.move(CGSize(width: 0, height: edge.height - 0.5))
            XCTAssertTrue(voice.cancelling)
            voice.move(edge)
            XCTAssertFalse(voice.cancelling)
            let sent = voice.release(edge)
            voice.release()
            voice.capture.finished(url: take.url, success: true)
            await sent?.value
            XCTAssertEqual(sends, [250])
            XCTAssertEqual(voice.capture.state, .idle)
            XCTAssertEqual(voice.mode, .idle)
        }
    }

    func testReleaseUsesFinalPositionAndCancellationWinsAtLimit() async {
        for limit in [true, false] {
            let take = Take(limit ? 65 : 1)
            let voice = hold(take)
            await voice.press(pointer: false, blocked: false, send: noSend)?.value
            let up = CGSize(width: 0, height: -81)
            if limit {
                voice.move(up)
                voice.capture.tick()
            }
            voice.release(up)
            XCTAssertEqual(voice.capture.state, .idle)
            XCTAssertTrue(take.stopped)
            XCTAssertEqual(voice.tip, .cancelled)
        }
    }

    func testShortReleaseAndOfflineKeepHaveDifferentOutcomes() async {
        let short = hold(Take(0.249))
        await short.press(pointer: false, blocked: false, send: noSend)?.value
        short.release()
        XCTAssertEqual(short.tip, .short)
        XCTAssertEqual(short.capture.state, .idle)
        let offline = hold(Take(0.25))
        await offline.press(pointer: false, blocked: false, send: noSend)?.value
        offline.capture.sendBlocked = true
        offline.release()
        offline.capture.sendBlocked = false
        XCTAssertEqual(offline.mode, .handsFree)
        XCTAssertTrue(offline.capture.canSend)
        offline.capture.cancel()
    }

    func testCountdownThenAutoSendOnceDespiteReleaseAndLateDelegate() async throws {
        let take = Take(65)
        try take.writeWave()
        let voice = hold(take)
        let sent = expectation(description: "one accepted recording")
        await voice.press(pointer: false, blocked: false) { url, ms in
            XCTAssertEqual(ms, 65000)
            try? FileManager.default.removeItem(at: url)
            sent.fulfill()
            return true
        }?.value
        for (time, remaining) in [(54.999, nil as Int?), (55.0, 10), (64.999, 1), (65.0, nil)] {
            take.currentTime = time
            voice.capture.tick()
            XCTAssertEqual(voice.capture.countdown, remaining)
        }
        voice.release()
        voice.capture.finished(url: take.url, success: true)
        await fulfillment(of: [sent], timeout: 3)
        XCTAssertEqual(voice.mode, .idle)
    }

    func testInterruptionKeepsOriginalDraftAndIgnoresLateReleaseAndLimit() async {
        let take = Take(1)
        let voice = hold(take)
        await voice.press(pointer: false, blocked: false, send: noSend)?.value
        voice.move(CGSize(width: 0, height: -90))
        voice.interrupt()
        voice.release()
        voice.capture.finished(url: take.url, success: true)
        XCTAssertTrue(take.stopped)
        XCTAssertTrue(voice.capture.canResume)
        XCTAssertEqual(voice.capture.elapsed, 1)
        XCTAssertEqual(voice.mode, .handsFree)
        voice.capture.requestDiscard()
        XCTAssertEqual(voice.capture.state, .confirmingDiscard)
        voice.capture.answerDiscard(false)
        XCTAssertTrue(voice.capture.canSend)
        voice.capture.cancel()
    }

    func testPermissionDialogEndsPressAndLateGrantCannotStart() async {
        var calls = 0
        let capture = InlineVoiceCapture(
            requestAccess: {
                calls += 1
                return calls == 1 ? nil : true
            }, record: { _, _ in Take(1) })
        let voice = ComposerVoice(capture: capture, sleep: { _ in })
        await voice.press(pointer: false, blocked: false, send: noSend)?.value
        XCTAssertEqual(capture.state, .idle)
        voice.release()
        await voice.press(pointer: false, blocked: false, send: noSend)?.value
        XCTAssertEqual(capture.state, .recording)
        voice.interrupt()
        capture.cancel()
    }

    func testKeyboardActivationStartsHandsFreeAndEditingOrReplyBlocksBothPaths() async {
        let voice = hold(Take(1))
        await voice.press(pointer: false, blocked: true, send: noSend)?.value
        XCTAssertEqual(voice.tip, .finishEdit)
        XCTAssertEqual(voice.capture.state, .idle)
        await voice.activate(blocked: true, send: noSend)?.value
        XCTAssertEqual(voice.tip, .finishEdit)
        await voice.activate(blocked: false, send: noSend)?.value
        XCTAssertEqual(voice.mode, .handsFree)
        voice.release()
        XCTAssertEqual(voice.capture.state, .recording)
        voice.capture.pause()
        XCTAssertTrue(voice.capture.canSend)
        voice.capture.cancel()
    }
}

extension InlineVoiceComposerTests {
    func testSwitchingChatRestoresOnlyTheOriginalAccountsPausedTake() async {
        let drafts = VoiceDrafts()
        let first = hold(Take(0.6))
        let a = VoiceScope(account: "me", conversation: "a")
        let b = VoiceScope(account: "me", conversation: "b")
        drafts.connect(first, to: a)
        await first.press(pointer: false, blocked: false, send: noSend)?.value
        let next = hold(Take(0.3))
        drafts.connect(next, to: b)
        first.release()
        XCTAssertEqual(next.mode, .idle)
        XCTAssertEqual(first.capture.state, .paused)
        let back = ComposerVoice()
        drafts.connect(back, to: a)
        XCTAssertEqual(back.mode, .handsFree)
        XCTAssertEqual(back.capture.elapsed, 0.6)
        XCTAssertTrue(back.capture.canSend)
        let other = ComposerVoice()
        drafts.connect(other, to: VoiceScope(account: "another", conversation: "a"))
        XCTAssertEqual(other.mode, .idle)
        XCTAssertEqual(other.capture.elapsed, 0)
        XCTAssertFalse(other.capture.canSend)
    }

    func testReleaseWhileAccessIsPendingInvalidatesTheStart() async {
        let pending = expectation(description: "access requested")
        var grant: CheckedContinuation<Bool?, Never>?
        let capture = InlineVoiceCapture(
            requestAccess: {
                await withCheckedContinuation { continuation in
                    grant = continuation
                    pending.fulfill()
                }
            },
            record: { _, _ in
                XCTFail("Late permission grant started a stale take")
                return Take(1)
            })
        let voice = ComposerVoice(capture: capture, sleep: { _ in })
        let start = voice.press(pointer: false, blocked: false, send: noSend)
        await fulfillment(of: [pending], timeout: 2)
        voice.release()
        grant?.resume(returning: true)
        await start?.value
        XCTAssertFalse(capture.busy)
        XCTAssertEqual(capture.state, .idle)
        XCTAssertEqual(voice.mode, .idle)
    }

    func testVoiceTipsAndRecordingStatesUseBothLanguages() async throws {
        let zh = FlareAppStrings.zhCN
        let en = FlareAppStrings.enUS
        XCTAssertEqual(ComposerVoice.Tip.hold(false).text(zh), "按住说话，松开发送")
        XCTAssertEqual(ComposerVoice.Tip.hold(true).text(zh), "按住鼠标左键说话")
        XCTAssertEqual(ComposerVoice.Tip.short.text(zh), "说话时间太短，未发送")
        XCTAssertEqual(ComposerVoice.Tip.finishEdit.text(zh), "请先完成当前编辑或回复")
        XCTAssertEqual(ComposerVoice.Tip.hold(false).text(en), "Hold to talk, release to send")
        let voice = hold(Take(57))
        await voice.press(pointer: false, blocked: false, send: noSend)?.value
        voice.capture.tick()
        let bubble = VoiceHoldBubble(capture: voice.capture, pointer: false, cancelling: false)
        XCTAssertNoThrow(try bubble.inspect().find(text: "松开发送"))
        XCTAssertNoThrow(try bubble.inspect().find(text: "上滑取消 · 8 秒后自动发送"))
        voice.capture.sendBlocked = true
        XCTAssertNoThrow(try bubble.inspect().find(text: "松开保留"))
        let cancel = VoiceHoldBubble(capture: voice.capture, pointer: true, cancelling: true)
        XCTAssertNoThrow(try cancel.inspect().find(text: "松开取消"))
        XCTAssertNoThrow(try cancel.inspect().find(text: "移回继续录音"))
        voice.escape()
    }
}

#if os(macOS)
    import AppKit

    extension InlineVoiceComposerTests {
        func testRecordingCueRendersLightDarkAndLargeTextWithoutClipping() async throws {
            let take = Take(56)
            let voice = hold(take)
            await voice.press(pointer: false, blocked: false, send: noSend)?.value
            defer { voice.escape() }
            for index in 0..<32 {
                take.amplitude = [0.04, 0.08, 0.42, 0.74, 0.24, 0.63, 0.35, 0.08][index % 8]
                voice.capture.tick()
            }
            let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appendingPathComponent(".build/flare-snapshots")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for dark in [true, false] {
                let content = VStack(spacing: 24) {
                    VoiceHoldBubble(capture: voice.capture, pointer: false, cancelling: false)
                    VoiceHoldBubble(capture: voice.capture, pointer: false, cancelling: true)
                    VoiceHoldBubble(capture: voice.capture, pointer: true, cancelling: false)
                        .frame(width: 226)
                    VoiceHoldBubble(capture: voice.capture, pointer: true, cancelling: true)
                        .frame(width: 226)
                        .environment(\.dynamicTypeSize, .accessibility2)
                }
                .frame(width: 310)
                .padding()
                .background(dark ? Color.black : Color.white)
                .environment(\.colorScheme, dark ? .dark : .light)
                .environment(\.flareAppStrings, dark ? .enUS : .zhCN)
                .environment(\.flareStrings, dark ? .english : FlareStrings())
                let renderer = ImageRenderer(content: content)
                let rendered = try XCTUnwrap(renderer.cgImage)
                XCTAssertGreaterThan(rendered.height, 4 * 68)
                let image = NSBitmapImageRep(cgImage: rendered)
                let png = try XCTUnwrap(image.representation(using: .png, properties: [:]))
                try png.write(to: folder.appendingPathComponent(dark ? "voice-dark.png" : "voice-light.png"))
            }
        }
    }
#endif

extension InlineVoiceComposerTests {
    func testLateAcceptanceCannotCloseAnotherChatAndStaleResumeCannotRecord() async throws {
        let take = Take(1)
        try take.writeWave()
        let voice = hold(take)
        let submitted = expectation(description: "host owns submission")
        var response: CheckedContinuation<Bool, Never>?
        await voice.press(pointer: false, blocked: false) { url, _ in
            defer { try? FileManager.default.removeItem(at: url) }
            return await withCheckedContinuation {
                response = $0
                submitted.fulfill()
            }
        }?.value
        let send = voice.release()
        await fulfillment(of: [submitted], timeout: 2)
        voice.interrupt()
        let other = recorder(Take(2))
        voice.restore(other)
        await voice.activate(blocked: false, send: noSend)?.value
        response?.resume(returning: true)
        await send?.value
        XCTAssertEqual(voice.mode, .handsFree)
        XCTAssertEqual(other.state, .recording)
        other.pause()
        let queued = other.schedule { await other.start(onLimit: nil) }
        voice.interrupt()
        await queued.value
        XCTAssertEqual(other.state, .paused)
        XCTAssertEqual(other.elapsed, 2)
        other.cancel()
    }
}
