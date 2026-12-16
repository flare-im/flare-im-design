import SwiftUI

/// The mic owns one press. Only the recorder knows how much audio made it into the file.
@MainActor
final class ComposerVoice: ObservableObject {
    typealias Send = (URL, Int) async -> Bool
    enum Mode { case idle, pending, holding, handsFree }
    enum Tip: Equatable {
        case hold(Bool)
        case finishEdit, short, cancelled

        func text(_ copy: FlareAppStrings) -> String {
            switch self {
            case .hold(let pointer): return pointer ? copy.voiceHoldMouseTip : copy.voiceHoldTip
            case .finishEdit: return copy.voiceFinishEdit
            case .short: return copy.voiceShortNotSent
            case .cancelled: return copy.voiceCancelled
            }
        }
    }

    @Published private(set) var capture: InlineVoiceCapture
    @Published private(set) var mode = Mode.idle
    @Published private(set) var cancelling = false
    @Published private(set) var tip: Tip?
    private(set) var pointer = false
    private(set) var tipTask: Task<Void, Never>?
    private var startTask: Task<Void, Never>?
    private var sendAction: Send?
    private let sleep: (Duration) async throws -> Void

    init(
        capture: InlineVoiceCapture? = nil,
        sleep: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.capture = capture ?? InlineVoiceCapture()
        self.sleep = sleep
    }

    func show(_ tip: Tip) {
        hideTip()
        self.tip = tip
        tipTask = Task { [weak self, sleep] in
            try? await sleep(.milliseconds(1800))
            guard !Task.isCancelled else { return }
            self?.tip = nil
        }
    }

    func hideTip() {
        tipTask?.cancel()
        tipTask = nil
        if tip != nil { tip = nil }
    }

    @discardableResult
    func press(pointer: Bool, blocked: Bool, send: @escaping Send) -> Task<Void, Never>? {
        guard mode == .idle || (blocked && mode == .handsFree) else { return nil }
        hideTip()
        self.pointer = pointer
        mode = .pending
        startTask = Task { [weak self, sleep] in
            guard !Task.isCancelled else { return }
            try? await sleep(.milliseconds(280))
            guard !Task.isCancelled, let self, self.mode == .pending else { return }
            await self.start(holding: true, blocked: blocked, send: send)
        }
        return startTask
    }

    @discardableResult
    func activate(blocked: Bool, send: @escaping Send) -> Task<Void, Never>? {
        guard mode == .idle || (blocked && mode == .handsFree) else { return nil }
        hideTip()
        mode = .handsFree
        startTask = Task { [weak self] in
            guard !Task.isCancelled else { return }
            await self?.start(holding: false, blocked: blocked, send: send)
        }
        return startTask
    }

    private func start(holding: Bool, blocked: Bool, send: @escaping Send) async {
        guard !blocked else {
            mode = capture.state == .idle ? .idle : .handsFree
            show(.finishEdit)
            return
        }
        mode = holding ? .holding : .handsFree
        sendAction = send
        await capture.start { [weak self] in self?.finish() }
        guard !Task.isCancelled else { return }
        if capture.state == .idle {
            sendAction = nil
            mode = capture.failure == nil ? .idle : .handsFree
        }
    }

    func move(_ delta: CGSize) {
        if mode == .pending, hypot(delta.width, delta.height) > 15 {
            interrupt()
        } else if mode == .holding {
            let next = -delta.height > (pointer ? 48 : 80)
            if flareHapticCrossed(was: cancelling, now: next) {
                cancelling = next
                flareHapticTick()
            }
        }
    }

    @discardableResult
    func release(_ delta: CGSize = .zero) -> Task<Void, Never>? {
        move(delta)
        if mode == .pending {
            interrupt()
            show(.hold(pointer))
        } else if mode == .holding {
            guard capture.state == .recording else {
                interrupt()
                return nil
            }
            capture.pause()
            return finish()
        }
        return nil
    }

    /// Also called synchronously by the recorder after it closes the last segment at 65 s.
    @discardableResult
    private func finish() -> Task<Void, Never>? {
        guard let sendAction else { return nil }
        self.sendAction = nil
        if cancelling {
            escape()
        } else if mode == .holding, capture.failure == .short {
            capture.cancel()
            mode = .idle
            show(.short)
        } else {
            mode = .handsFree
            if capture.canSend {
                return capture.submit(sendAction, onAccepted: closeAction)
            }
        }
        return nil
    }

    func escape() {
        if mode == .pending {
            interrupt()
            return
        }
        guard mode == .holding else { return }
        close()
        capture.cancel()
        show(.cancelled)
    }

    var closeAction: () -> Void {
        { [weak self, weak capture] in
            guard let self, self.capture === capture else { return }
            self.close()
        }
    }

    private func close() {
        hideTip()
        startTask?.cancel()
        startTask = nil
        sendAction = nil
        cancelling = false
        mode = .idle
    }

    func interrupt() {
        close()
        capture.suspend()
        if capture.state != .idle { mode = .handsFree }
    }

    func restore(_ draft: InlineVoiceCapture) {
        close()
        let blocked = capture.sendBlocked
        capture = draft
        capture.sendBlocked = blocked
        if draft.state != .idle { mode = .handsFree }
    }
}
