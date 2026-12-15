import Foundation
import Combine

/// A grant belongs to the viewer instance and a single explicit tap. Never persist or retry it.
@MainActor
public final class EphemeralMessageViewModel: ObservableObject {
    public enum Body { case text(String), photo(Data) }
    public enum State { case closed, loading, expired, failed, content(Body) }
    public struct Grant {
        let body: Body
        let expiresAt: Int64
        let remainingMs: Int64

        public init(body: Body, expiresAt: Int64, remainingMs: Int64) {
            self.body = body
            self.expiresAt = expiresAt
            self.remainingMs = remainingMs
        }

        func duration(now: Int64) -> Int64 {
            let limit: Int64
            switch body {
            case .text: limit = 10_000
            case .photo: limit = 86_400_000
            }
            guard now >= 0, expiresAt > now, remainingMs > 0 else { return 0 }
            return min(expiresAt - now, remainingMs, limit)
        }
    }

    @Published public private(set) var state = State.closed
    @Published public private(set) var seconds: Int?
    private var revision = 0
    private var task: Task<Void, Never>?

    public init() {}

    public var isPresented: Bool {
        if case .closed = state { return false }
        return true
    }

    public func open(_ load: @escaping @MainActor () async throws -> Grant?) {
        guard !isPresented else { return }
        revision &+= 1
        let ticket = revision
        state = .loading
        task = Task { [weak self] in
            do {
                let grant = try await load()
                guard let self, revision == ticket, !Task.isCancelled else { return }
                guard let grant else { state = .expired; return }
                display(grant)
            } catch {
                guard let self, revision == ticket, !Task.isCancelled else { return }
                state = .failed
            }
        }
    }

    private func display(_ grant: Grant) {
        let duration = grant.duration(now: FlareServerClock.nowMs())
        guard duration > 0 else { state = .expired; return }
        let deadline = ContinuousClock.now.advanced(by: .milliseconds(duration))
        let expiresAt = grant.expiresAt
        let countdown: Bool
        if case .text = grant.body { countdown = true } else { countdown = false }
        state = .content(grant.body)
        task = Task { [weak self] in
            while !Task.isCancelled, self != nil {
                let delta = ContinuousClock.now.duration(to: deadline).components
                let monotonic = delta.seconds * 1000 + delta.attoseconds / 1_000_000_000_000_000
                let remaining = min(monotonic, expiresAt - max(0, FlareServerClock.nowMs()))
                guard remaining > 0 else { self?.close(); return }
                if countdown { self?.seconds = Int((remaining + 999) / 1000) }
                try? await Task.sleep(for: .milliseconds(min(1000, remaining)))
            }
        }
    }

    public func close() {
        revision &+= 1
        task?.cancel()
        task = nil
        state = .closed
        seconds = nil
    }

    deinit { task?.cancel() }
}
