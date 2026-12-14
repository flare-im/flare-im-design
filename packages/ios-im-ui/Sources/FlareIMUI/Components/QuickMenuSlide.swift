import SwiftUI

/// A press belongs to the trigger until release, even while its menu is mounted in
/// a different part of the shell. Pointer, viewport and actual rows use global points.
final class QuickMenuSlide: ObservableObject {
    private var pointer: CGPoint?
    private var frames: [String: CGRect] = [:]
    private(set) var release: CGPoint?
    @Published private(set) var highlighted: String?

    var tracking: Bool { pointer != nil }

    /// The rail accepts a drag into the content pane as well as a downward drag.
    @discardableResult
    func move(to point: CGPoint, translation: CGSize, rail: Bool, direction: LayoutDirection) -> Bool {
        guard release == nil else { return false }
        let inward = direction == .rightToLeft ? -translation.width : translation.width
        guard tracking || translation.height >= Self.threshold || (rail && inward >= Self.threshold) else {
            return false
        }
        pointer = point
        updateHighlight()
        return true
    }

    static let threshold: CGFloat = 10

    func measure(_ rows: [String: CGRect], viewport: CGRect) {
        frames = rows.mapValues { $0.intersection(viewport) }
        updateHighlight()
    }

    private func updateHighlight() {
        let hit = pointer.flatMap { point in frames.first { $0.value.contains(point) }?.key }
        if highlighted != hit { highlighted = hit }
    }

    func finish(at point: CGPoint, items: [FlareActionItem]) -> String? {
        guard tracking else { return nil }
        // A fast swipe may end before the first layout pass. Resolve it against
        // real geometry as soon as the overlay publishes the rows.
        if frames.isEmpty && items.contains(where: { $0.visible && $0.enabled }) {
            release = point
            return nil
        }
        defer { cancel() }
        return items.first { $0.visible && $0.enabled && frames[$0.id]?.contains(point) == true }?.id
    }

    func cancel() {
        pointer = nil
        release = nil
        frames = [:]
        updateHighlight()
    }
}

struct QuickMenuGesture: ViewModifier {
    let panel: NavigationRailMenu
    let open: () -> Void
    @GestureState private var dragging = false
    @State private var opened = false
    @Environment(\.layoutDirection) private var direction
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .highPriorityGesture(DragGesture(minimumDistance: QuickMenuSlide.threshold, coordinateSpace: .global)
                .updating($dragging) { _, down, _ in down = true }
                .onChanged { value in
                    let slide = panel.slide
                    let started = !slide.tracking
                    guard !started || !opened else { return }
                    if slide.move(to: value.location, translation: value.translation,
                                  rail: panel.layout == .quickRail, direction: direction), started {
                        opened = true
                        open()
                    }
                }
                .onEnded { value in
                    opened = false
                    panel.releaseSlide(at: value.location)
                })
            // A system-cancelled DragGesture resets GestureState without sending onEnded.
            .onChange(of: dragging) { down in
                guard !down else { return }
                opened = false
                if panel.slide.release == nil { cancel() }
            }
            .onChange(of: scenePhase) { if $0 != .active { cancel() } }
            .onDisappear { cancel() }
    }

    private func cancel() {
        guard panel.slide.tracking else { return }
        panel.slide.cancel()
        panel.onDismiss()
    }
}

struct QuickMenuBounds: Equatable, PreferenceKey {
    var viewport: CGRect = .zero
    var rows: [String: CGRect] = [:]
    static let defaultValue = QuickMenuBounds()

    static func reduce(value: inout Self, nextValue: () -> Self) {
        let next = nextValue()
        if !next.viewport.isEmpty { value.viewport = next.viewport }
        value.rows.merge(next.rows) { _, new in new }
    }
}

extension View {
    func measureQuickMenu(id: String? = nil) -> some View {
        background(GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            Color.clear.preference(key: QuickMenuBounds.self,
                value: id.map { QuickMenuBounds(rows: [$0: frame]) } ?? QuickMenuBounds(viewport: frame))
        })
    }
}
