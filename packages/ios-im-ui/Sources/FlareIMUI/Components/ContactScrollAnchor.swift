import Foundation

/// Keep a visible contact at its measured offset when new pages change the alphabetic order.
/// Geometry changes don't invalidate the directory while the user scrolls.
final class ContactScrollAnchor {
    struct Row: Hashable { let id: String }
    var frames: [String: CGRect] = [:]
    var height: CGFloat = 0

    func target(in ids: [String]) -> (row: Row, y: CGFloat)? {
        let visible = frames.filter { $0.value.minY >= 0 && $0.value.minY < height && $0.value.height < height }
        guard let first = visible.min(by: { $0.value.minY < $1.value.minY }),
              ids.contains(first.key) else { return nil }
        return (Row(id: first.key), min(1, first.value.minY / (height - first.value.height)))
    }
}
