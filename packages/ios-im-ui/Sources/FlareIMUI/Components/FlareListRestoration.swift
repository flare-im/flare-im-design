import SwiftUI

enum FlareListPosition {
    static func clamped(_ offset: Double, content: Double, viewport: Double) -> Double {
        offset.isFinite ? min(max(0, content - viewport), max(0, offset)) : 0
    }
}

extension View {
    /// Preserve this list's vertical position within its scene. Pass nil for transient search results.
    @ViewBuilder public func flareListRestoration(_ key: String?) -> some View {
        #if os(iOS)
        if let key { modifier(FlareListRestoration(key: key)) } else { self }
        #else
        self
        #endif
    }

    @ViewBuilder func flareListProbe(_ first: Bool = true) -> some View {
        #if os(iOS)
        background { if first { FlareListProbe() } }
        #else
        self
        #endif
    }
}

#if os(iOS)
import UIKit

private final class FlareListScroll: ObservableObject {
    weak var view: UIScrollView?

    @MainActor func attach(_ scroll: UIScrollView, position: Double) {
        guard view !== scroll else { return }
        view = scroll
        guard position > 0, !scroll.isDragging, !scroll.isDecelerating else { return }
        scroll.layoutIfNeeded()
        let inset = scroll.adjustedContentInset
        let y = FlareListPosition.clamped(position, content: scroll.contentSize.height + inset.top + inset.bottom,
                                          viewport: scroll.bounds.height)
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: y - inset.top), animated: false)
    }
}

private struct FlareListAttachKey: EnvironmentKey {
    static let defaultValue: (@MainActor (UIScrollView) -> Void)? = nil
}

private extension EnvironmentValues {
    var attachList: (@MainActor (UIScrollView) -> Void)? {
        get { self[FlareListAttachKey.self] }
        set { self[FlareListAttachKey.self] = newValue }
    }
}

private struct FlareListRestoration: ViewModifier {
    @Environment(\.scenePhase) private var phase
    @Environment(\.flareDestinationActive) private var active
    @SceneStorage private var offset: Double
    @StateObject private var scroll = FlareListScroll()

    init(key: String) {
        _offset = SceneStorage(wrappedValue: 0, "flare.list." + key)
    }

    func body(content: Content) -> some View {
        content.environment(\.attachList) { view in scroll.attach(view, position: offset) }
            .onChange(of: phase) { if $0 != .active { save() } }
            .onChange(of: active) { if !$0 { save() } }
            .onDisappear(perform: save)
    }

    private func save() {
        guard let view = scroll.view else { return }
        offset = max(0, view.contentOffset.y + view.adjustedContentInset.top)
    }
}

/// A marker in the first row resolves its own list without inspecting adjacent panes.
private struct FlareListProbe: UIViewRepresentable {
    @Environment(\.attachList) private var attach

    final class Marker: UIView {
        var attach: (@MainActor (UIScrollView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, attach != nil else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, window != nil else { return }
                var parent = superview
                while let view = parent {
                    if let scroll = view as? UIScrollView {
                        attach?(scroll)
                        break
                    }
                    parent = view.superview
                }
            }
        }
    }

    func makeUIView(context: Context) -> Marker {
        let marker = Marker()
        marker.isUserInteractionEnabled = false
        marker.attach = attach
        return marker
    }

    func updateUIView(_ uiView: Marker, context: Context) { uiView.attach = attach }
}
#endif
