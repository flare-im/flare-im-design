import AVFoundation
import SwiftUI
import Combine

/// Minutes have no leading zero. Durations and remaining playback time use the same display.
func flareVoiceDuration(_ seconds: Int) -> String {
    let value = max(0, seconds)
    return String(format: "%d:%02d", value / 60, value % 60)
}

/// One uninterrupted take. The recorder itself enforces the remaining duration,
/// even if the main run loop is busy and the next meter update is delayed.
@MainActor
protocol InlineVoiceSegment: AnyObject {
    var url: URL { get }
    var currentTime: TimeInterval { get }
    var amplitude: Double { get }
    func stop()
}

extension AVAudioRecorder: InlineVoiceSegment {
    var amplitude: Double {
        updateMeters()
        return pow(10, Double(peakPower(forChannel: 0)) / 20)
    }
}

@MainActor
final class InlineVoiceCapture: NSObject, ObservableObject, AVAudioRecorderDelegate {
    enum State { case idle, recording, paused, confirmingDiscard }
    enum Failure: Equatable {
        case permission, short, send, audio(String)

        func message(_ strings: FlareStrings) -> String {
            switch self {
            case .permission: return strings.inlineVoiceComposerMicDenied
            case .short: return strings.voiceTooShort
            case .send: return strings.inlineVoiceComposerSendFailed
            case .audio(let reason): return reason
            }
        }
    }

    nonisolated static let limit: TimeInterval = 65
    private static let minimum: TimeInterval = 0.25
    private static let meterInterval: TimeInterval = 0.1
    private static weak var current: InlineVoiceCapture?

    @Published private(set) var state = State.idle
    @Published private(set) var busy = false
    @Published private(set) var playing = false
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var failure: Failure?
    @Published private(set) var levels: [Double] = []
    @Published private(set) var previewPosition: TimeInterval = 0
    var canSend: Bool { state == .paused && !busy && !sendBlocked && elapsed >= Self.minimum }
    var canResume: Bool { state == .paused && !busy && elapsed < Self.limit }

    var countdown: Int? {
        guard state == .recording, elapsed >= Self.limit - 10, elapsed < Self.limit else { return nil }
        return Int(ceil(Self.limit - elapsed))
    }

    private var recorder: InlineVoiceSegment?
    private let playback: FlareVoicePlayback
    private var playerState: AnyCancellable?
    private var timer: Timer?
    private var segments: [URL] = []
    private var clip: URL?
    private var accumulated: TimeInterval = 0
    private var generation = 0
    private var sending = false
    /// The limit callback can outlive the SwiftUI view value that started this take.
    @Published var sendBlocked = false {
        didSet {
            // Reconnection enables an explicit retry. It must not release an offline submission.
            if sendBlocked && !oldValue { sendGeneration &+= 1 }
        }
    }
    private var sendGeneration = 0
    private var onLimit: (() -> Void)?
    private let requestAccess: () async -> Bool?
    private let record: (TimeInterval, AVAudioRecorderDelegate) throws -> InlineVoiceSegment

    // A new grant ends this gesture. Only a fresh activation may open the microphone.
    init(
        requestAccess: @escaping () async -> Bool? = {
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized: return true
            case .notDetermined: return await AVCaptureDevice.requestAccess(for: .audio) ? nil : false
            default: return false
            }
        },
         engine: FlareVoiceEngine? = nil, record: ((TimeInterval, AVAudioRecorderDelegate) throws -> InlineVoiceSegment)? = nil) {
        self.requestAccess = requestAccess
        self.record = record ?? Self.recordSegment
        playback = FlareVoicePlayback(engine: engine)
        super.init()
        playback.$elapsed.assign(to: &$previewPosition)
        playerState = playback.$phase.sink { [weak self] phase in
            self?.playing = phase == .playing
            if phase == .failed { self?.failure = .audio(CocoaError(.fileReadUnknown).localizedDescription) }
        }
    }

    deinit {
        timer?.invalidate()
        InlineVoiceFile.release(segments + [clip].compactMap { $0 })
    }

    private static func recordSegment(remaining: TimeInterval, delegate: AVAudioRecorderDelegate) throws -> InlineVoiceSegment {
        try FlareMediaAudioSession.activateRecording()
        let url = InlineVoiceFile.location()
        do {
            let recorder = try AVAudioRecorder(url: url, settings: InlineVoiceFile.settings)
            recorder.delegate = delegate
            recorder.isMeteringEnabled = true
            guard recorder.record(forDuration: remaining) else { throw CocoaError(.fileWriteUnknown) }
            return recorder
        } catch {
            InlineVoiceFile.release([url])
            FlareMediaAudioSession.deactivate()
            throw error
        }
    }

    /// Bind UI work to the current take before the task first reaches the main actor.
    @discardableResult
    func schedule(_ work: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let request = generation
        return Task {
            guard request == generation else { return }
            await work()
        }
    }

    func start(onLimit: (() -> Void)?) async {
        guard !busy, state == .idle || canResume else { return }
        let request = generation
        busy = true
        failure = nil
        defer { if request == generation { busy = false } }
        let granted = await requestAccess()
        guard request == generation, !Task.isCancelled, let granted else { return }
        guard granted else { failure = .permission; return }
        Self.pauseCurrent()
        FlareVoicePlayback.stopCurrent()
        do {
            let segment = try record(Self.limit - accumulated, self)
            if let clip { InlineVoiceFile.release([clip]); self.clip = nil }
            playback.stop()
            recorder = segment
            segments.append(segment.url)
            state = .recording
            self.onLimit = onLimit
            Self.current = self
            startTimer()
        } catch {
            failure = .audio(error.localizedDescription)
        }
    }

    private func startTimer() {
        timer?.invalidate()
        let meter = Timer(timeInterval: Self.meterInterval, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            Task { @MainActor in self.tick() }
        }
        timer = meter
        RunLoop.main.add(meter, forMode: .common)
    }

    func tick() {
        if let recorder {
            let capacity = Int(Self.limit / Self.meterInterval)
            if levels.count == capacity { levels.removeFirst() }
            levels.append(recorder.amplitude)
            elapsed = min(Self.limit, accumulated + recorder.currentTime)
            if elapsed >= Self.limit { finishSegment(full: true) }
        }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        let url = recorder.url
        Task { @MainActor [weak self] in
            self?.finished(url: url, success: flag)
        }
    }

    /// Manual pauses, discarded takes and switches to another conversation
    /// invalidate the segment before AVFoundation delivers its final callback.
    func finished(url: URL, success: Bool) {
        guard recorder?.url == url else { return }
        finishSegment(full: success)
        if !success { failure = .audio(CocoaError(.fileWriteUnknown).localizedDescription) }
    }

    func pause() {
        finishSegment(full: false)
        stopPreview()
    }

    /// A disabled composer cannot finish a permission request or a pending
    /// file preparation. A clip already handed to the host remains its send.
    func suspend() {
        pause()
        guard !sending else { return }
        generation += 1
        busy = false
    }

    static func pauseCurrent() {
        current?.pause()
    }

    private func finishSegment(full: Bool) {
        guard let recorder else { return }
        self.recorder = nil
        timer?.invalidate()
        accumulated = full ? Self.limit : min(Self.limit, accumulated + recorder.currentTime)
        elapsed = accumulated
        recorder.stop()
        state = .paused
        let captured = segments
        // Live meters use the platform's current peak. Once closed, read exact PCM16 peaks across every segment.
        Task { [weak self] in
            guard let peaks = try? await FlareVoicePeaks.read(captured), !peaks.isEmpty,
                  self?.segments == captured, self?.state != .recording else { return }
            self?.levels = peaks
        }
        failure = elapsed < Self.minimum ? .short : nil
        FlareMediaAudioSession.deactivate()
        Self.current = nil
        let action = onLimit
        onLimit = nil
        if full { action?() }
    }

    func requestDiscard() {
        guard !busy, state == .recording || state == .paused else { return }
        pause()
        state = .confirmingDiscard
    }

    func answerDiscard(_ discard: Bool) {
        guard state == .confirmingDiscard else { return }
        if discard { cancel() } else { state = .paused }
    }

    private func stopPreview() {
        if playing, let clip { playback.toggle(id: clip.path, url: clip.path) }
    }

    func preview() async {
        guard !busy, state == .paused else { return }
        if playing { stopPreview(); return }
        busy = true
        let request = generation
        defer { if request == generation { busy = false } }
        guard let clip = await preparedClip() else { return }
        if case .audio = failure { failure = nil }
        playback.toggle(id: clip.path, url: clip.path)
    }

    /// Seeking never starts playback. The shared player cues an idle clip in its paused state.
    func seek(to position: TimeInterval) async {
        guard !busy, state == .paused, elapsed > 0, position.isFinite else { return }
        busy = true
        let request = generation
        defer { if request == generation { busy = false } }
        guard let clip = await preparedClip() else { return }
        playback.seek(id: clip.path, url: clip.path, fraction: position / elapsed, duration: elapsed)
    }

    /// A suspension can arrive after the limit callback but before the
    /// delivery task gets its first turn. Keep that take for explicit retry.
    @discardableResult
    func submit(_ action: @escaping (URL, Int) async -> Bool,
                onAccepted: @escaping () -> Void) -> Task<Void, Never> {
        let request = generation
        let attempt = sendGeneration
        let allowed = canSend
        return Task {
            guard allowed, generation == request, attempt == sendGeneration else { return }
            if await send(action) { onAccepted() }
        }
    }

    /// A single path for the send key and the recorder's time limit. The host
    /// takes ownership on acceptance. Refusal leaves a playable clip for retry.
    func send(_ action: (URL, Int) async -> Bool) async -> Bool {
        guard canSend else { return false }
        stopPreview()
        busy = true
        let request = generation
        let attempt = sendGeneration
        defer { if request == generation { busy = false } }
        guard let clip = await preparedClip(), attempt == sendGeneration, !sendBlocked else { return false }
        self.clip = nil
        sending = true
        let accepted = await action(clip, Int(elapsed * 1000))
        sending = false
        guard request == generation else {
            if !accepted { InlineVoiceFile.release([clip]) }
            return false
        }
        if accepted {
            cancel()
        } else {
            self.clip = clip
            failure = .send
        }
        return accepted
    }

    private func preparedClip() async -> URL? {
        if let clip { return clip }
        let request = generation
        do {
            let url = try await InlineVoiceFile.assemble(segments)
            guard request == generation else {
                InlineVoiceFile.release([url])
                return nil
            }
            clip = url
            return url
        } catch {
            if request == generation { failure = .audio(error.localizedDescription) }
            return nil
        }
    }

    func cancel() {
        generation += 1
        pause()
        playback.stop()
        if let clip { segments.append(clip) }
        InlineVoiceFile.release(segments)
        segments = []
        clip = nil
        levels = []
        accumulated = 0
        elapsed = 0
        state = .idle
        failure = nil
        busy = false
    }
}

/// Keep concatenation and temporary file cleanup off the user interface thread.
private enum InlineVoiceFile {
    static let sampleRate: Double = 16_000
    static var settings: [String: Any] {
        [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: 1,
         AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
    }

    static func location() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("flare-voice-\(UUID().uuidString).wav")
    }

    static func release(_ files: [URL]) {
        guard !files.isEmpty else { return }
        Task.detached {
            for url in files { try? FileManager.default.removeItem(at: url) }
        }
    }

    static func assemble(_ segments: [URL]) async throws -> URL {
        let url = location()
        do {
            let output = try AVAudioFile(forWriting: url, settings: settings)
            var remaining = AVAudioFramePosition(sampleRate * InlineVoiceCapture.limit)
            for segment in segments where remaining > 0 {
                let input = try AVAudioFile(forReading: segment)
                guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: 4096) else {
                    throw CocoaError(.fileReadUnknown)
                }
                while input.framePosition < input.length, remaining > 0 {
                    let frames = min(AVAudioFramePosition(buffer.frameCapacity), remaining)
                    try input.read(into: buffer, frameCount: AVAudioFrameCount(frames))
                    guard buffer.frameLength > 0 else { throw CocoaError(.fileReadUnknown) }
                    try output.write(from: buffer)
                    remaining -= AVAudioFramePosition(buffer.frameLength)
                }
            }
            return url
        } catch {
            release([url])
            throw error
        }
    }
}
