import AVFoundation
import SwiftUI

/// Where a voice message is in its playback.
enum FlareVoicePhase: Equatable { case idle, playing, paused, failed }

/// The audio player behind ``FlareVoicePlayback``; ``FlareAVVoiceEngine`` plays for real, tests drive a fake.
@MainActor
protocol FlareVoiceEngine: AnyObject {
    /// Elapsed seconds while playing.
    var onProgress: ((TimeInterval) -> Void)? { get set }
    /// The player's measured duration, when available.
    var onDuration: ((TimeInterval) -> Void)? { get set }
    /// Playback reached the end.
    var onFinish: (() -> Void)? { get set }
    /// The media could not be loaded or played.
    var onFailure: (() -> Void)? { get set }
    func play(_ url: URL, speed: Double, paused: Bool)
    func pause()
    func seek(to seconds: TimeInterval)
    func resume(speed: Double)
    func stop()
}

/// Voice playback for a timeline: one voice message at a time, in this playback and across every other
/// one in the app (starting a voice stops the one playing before it).
@MainActor
final class FlareVoicePlayback: ObservableObject {
    /// The voice message being played, paused or failed; nil when idle.
    @Published private(set) var activeId: String?
    @Published private(set) var phase: FlareVoicePhase = .idle
    /// Seconds played of the active message.
    @Published private(set) var elapsed: TimeInterval = 0

    @Published private(set) var duration: TimeInterval?
    /// All voices in this timeline use the same listening speed.
    @Published private(set) var speed: Double = 1

    private let engine: FlareVoiceEngine
    /// The playback that played last, so starting a voice elsewhere stops it.
    private static weak var current: FlareVoicePlayback?

    init(engine: FlareVoiceEngine? = nil) {
        self.engine = engine ?? FlareAVVoiceEngine()
        self.engine.onProgress = { [weak self] seconds in
            guard let self, self.phase == .playing, seconds.isFinite else { return }
            self.elapsed = max(0, seconds)
        }
        self.engine.onDuration = { [weak self] seconds in
            guard let self, self.activeId != nil, seconds.isFinite, seconds > 0 else { return }
            self.duration = seconds
        }
        self.engine.onFinish = { [weak self] in self?.reset() }
        self.engine.onFailure = { [weak self] in
            guard let self, self.activeId != nil else { return }
            self.phase = .failed
        }
    }

    /// A tap on the voice message `id`: plays it from `url`; pauses or resumes it while it is the active
    /// one; plays it again after a failure.
    func toggle(id: String, url: String) {
        guard id == activeId else { return start(id: id, url: url) }
        switch phase {
        case .playing:
            engine.pause()
            phase = .paused
        case .paused:
            InlineVoiceCapture.pauseCurrent()
            phase = .playing
            engine.resume(speed: speed)
        case .failed, .idle:
            start(id: id, url: url)
        }
    }

    func cycleSpeed() {
        switch speed {
        case 1: speed = 1.5
        case 1.5: speed = 2
        default: speed = 1
        }
        if phase == .playing { engine.resume(speed: speed) }
    }

    /// Scrubbing an idle clip cues it without making a sound. Dragging while paused keeps it paused.
    func seek(id: String, url: String, fraction: Double, duration: TimeInterval) {
        guard fraction.isFinite, duration.isFinite, duration > 0 else { return }
        if id != activeId { start(id: id, url: url, paused: true) }
        guard phase == .playing || phase == .paused else { return }
        elapsed = max(0, min(1, fraction)) * duration
        engine.seek(to: elapsed)
    }

    static func stopCurrent() { current?.stop() }

    /// Stops the active message, if any; the list calls it when it goes away.
    func stop() {
        guard activeId != nil else { return }
        engine.stop()
        reset()
    }

    private func start(id: String, url raw: String, paused: Bool = false) {
        if let other = Self.current, other !== self { other.stop() }
        Self.current = self
        engine.stop()
        activeId = id
        duration = nil
        elapsed = 0
        guard let url = Self.playableURL(raw) else {
            phase = .failed
            return
        }
        if !paused { InlineVoiceCapture.pauseCurrent() }
        phase = paused ? .paused : .playing
        engine.play(url, speed: speed, paused: paused)
    }

    private func reset() {
        activeId = nil
        duration = nil
        phase = .idle
        elapsed = 0
    }

    /// A URL the platform player can load: http(s), a file URL or an absolute file path. Anything else
    /// (empty, another scheme) cannot play and shows the failed state instead.
    nonisolated static func playableURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("/") { return URL(fileURLWithPath: trimmed) }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
              ["http", "https", "file"].contains(scheme) else { return nil }
        return url
    }
}

/// AVFoundation voice playback: streams the URL with `AVPlayer`, reports progress four times a second,
/// the end, and a load or playback failure.
@MainActor
final class FlareAVVoiceEngine: FlareVoiceEngine {
    var onProgress: ((TimeInterval) -> Void)?
    var onDuration: ((TimeInterval) -> Void)?
    var onFinish: (() -> Void)?
    var onFailure: (() -> Void)?
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var status: NSKeyValueObservation?
    private var duration: NSKeyValueObservation?
    private var pendingSeek: CMTime?
    private var audioActive = false
    private var observers: [NSObjectProtocol] = []
    /// Bumped by every play and stop, so a late callback for an earlier item does nothing.
    private var generation = 0

    func play(_ url: URL, speed: Double, paused: Bool) {
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        let current = generation
        duration = item.observe(\.duration, options: [.initial, .new]) { [weak self] item, _ in
            let seconds = item.duration.seconds
            Task { @MainActor in if self?.generation == current { self?.onDuration?(seconds) } }
        }
        status = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let status = item.status
            Task { @MainActor in
                guard let self, self.generation == current else { return }
                if status == .failed { self.fail() }
                if status == .readyToPlay { self.applySeek() }
            }
        }
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                Task { @MainActor in if self?.generation == current { self?.finish() } }
            },
            center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
                Task { @MainActor in if self?.generation == current { self?.fail() } }
            },
        ]
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 4), queue: .main) { [weak self] time in
            let seconds = time.seconds
            Task { @MainActor in if seconds.isFinite, self?.generation == current { self?.onProgress?(seconds) } }
        }
        self.player = player
        if !paused { resume(speed: speed) }
    }

    func pause() { player?.pause() }

    func resume(speed: Double) {
        guard let player else { return }
        if !audioActive {
            FlareMediaAudioSession.activate()
            audioActive = true
        }
        player.defaultRate = Float(speed)
        player.play()
    }

    func seek(to seconds: TimeInterval) {
        pendingSeek = CMTime(seconds: seconds, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        applySeek()
    }

    private func applySeek() {
        guard let player, player.currentItem?.status == .readyToPlay, let pendingSeek else { return }
        self.pendingSeek = nil
        player.seek(to: pendingSeek, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func stop() {
        generation += 1
        guard let player else { return }
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        status = nil
        duration = nil
        pendingSeek = nil
        player.pause()
        self.player = nil
        if audioActive {
            audioActive = false
            FlareMediaAudioSession.deactivate()
        }
    }

    private func finish() {
        stop()
        onFinish?()
    }

    private func fail() {
        stop()
        onFailure?()
    }
}
