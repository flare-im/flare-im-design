import Foundation

/// A one-use, host-authorized display. A stale answer can never unlock another page or attempt.
struct FlareAccountDisclosure {
    private var attempt: UUID?
    private(set) var document: PluginViewModel?
    var verifying: Bool { attempt != nil }

    mutating func begin() -> UUID? {
        guard !verifying, document == nil else { return nil }
        let id = UUID()
        attempt = id
        return id
    }

    mutating func finish(_ id: UUID, result: PluginViewModel?) {
        guard id == attempt else { return }
        attempt = nil
        if let result, result.available { document = flareAccountDocument(result) }
    }

    mutating func mask() {
        attempt = nil
        document = nil
    }
}
