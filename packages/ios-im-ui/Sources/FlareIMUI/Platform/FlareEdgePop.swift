import SwiftUI

extension View {
    @ViewBuilder
    func flareStackChromeHidden() -> some View {
        #if os(iOS)
        toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}

private struct FlareStackPageKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// A compact drawer may supply its own back policy through a page header or
/// plugin host. Only unadorned content needs the enclosing push to own the edge.
struct FlarePushedDrawerPage: ViewModifier {
    let dismissible: Bool
    @State private var locked = false

    func body(content: Content) -> some View {
        #if os(iOS)
        content.flareStackChromeHidden()
            .onPreferenceChange(FlareLayerDismissDisabledKey.self) { locked = $0 }
            .backgroundPreferenceValue(FlareStackPageKey.self) { hasPage in
                if !hasPage {
                    FlareEdgePop(intercept: nil, disabled: !dismissible || locked)
                        .frame(width: .zero, height: .zero)
                }
            }
        #else
        content
        #endif
    }
}

public extension View {
    /// Keep stack navigation and its edge gesture for pages with their own kit header.
    /// Only supply a handler when the page must handle back before the stack pops.
    @ViewBuilder
    func flareStackPage(interceptBack: (() -> Void)? = nil, backDisabled: Bool = false) -> some View {
        #if os(iOS)
        flareStackChromeHidden()
            .preference(key: FlareStackPageKey.self, value: true)
            .background(FlareEdgePop(intercept: interceptBack, disabled: backDisabled)
                .frame(width: .zero, height: .zero))
        #else
        self
        #endif
    }
}

#if os(iOS)
import UIKit

/// Keep UIKit's interactive pop and transition cancellation. The page borrows the
/// recognizer only while it is visible and gives it back to the next destination.
private struct FlareEdgePop: UIViewControllerRepresentable {
    let intercept: (() -> Void)?
    let disabled: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.intercept = intercept
        controller.disabled = disabled || !context.environment.isEnabled || !context.environment.flareDestinationActive
        controller.feedback = context.environment.flareFeedback
        controller.inLayer = context.environment.flareLayerDismiss != nil
        controller.focusWindow = context.environment.flareLayerWindow
        controller.scheduleRefresh()
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.detach()
    }

    final class Controller: UIViewController {
        var intercept: (() -> Void)?
        var disabled = false
        var inLayer = false
        weak var feedback: FlareFeedback?
        weak var focusWindow: FlareLayerWindow?
        private var focus = FlarePageFocus()
        private lazy var binding = FlareEdgePopBinding { [weak self] in self?.begin() == true }
        private var refreshPending = false
        private var detached = false

        // A background representable can be mounted after its host appeared.
        // Reconcile after SwiftUI applies the hidden toolbar, not just inside
        // the child controller's appearance callback.
        func scheduleRefresh() {
            guard !refreshPending, !detached else { return }
            refreshPending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.refreshPending = false
                self.refresh()
            }
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            scheduleRefresh()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if let stack = enclosingStack { focus.appeared(depth: stack.viewControllers.count) }
            scheduleRefresh()
        }

        // SwiftUI can attach a representable's view before containment has
        // propagated to its controller. Stay local to this page and window.
        private var enclosingStack: UINavigationController? {
            if let navigationController { return navigationController }
            var ancestor = viewIfLoaded?.superview
            while let view = ancestor {
                if let stack = view.next as? UINavigationController { return stack }
                ancestor = view.superview
            }
            return nil
        }

        private var visibleStack: UINavigationController? {
            guard !detached, let view = viewIfLoaded, view.window != nil,
                  let stack = enclosingStack, stack.viewControllers.count > 1,
                  let top = stack.topViewController?.viewIfLoaded, view.isDescendant(of: top)
            else { return nil }
            return stack
        }

        private func refresh() {
            guard let stack = visibleStack else { return }
            if let transition = stack.transitionCoordinator {
                transition.animate(alongsideTransition: nil) { [weak self] _ in self?.scheduleRefresh() }
                return
            }
            guard let edge = stack.interactivePopGestureRecognizer else { return }
            var content: UIGestureRecognizer?
            if #available(iOS 26, *) { content = stack.interactiveContentPopGestureRecognizer }
            binding.install(edge: edge, content: content)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let stack = enclosingStack else { return }
            focus.disappearing(nextDepth: stack.viewControllers.count) { [focusWindow] in
                focusWindow?.captureFocus()
            }
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            binding.releaseGesture()
        }

        func detach() {
            detached = true
            binding.releaseGesture()
        }

        private func begin() -> Bool {
            guard let stack = visibleStack, stack.transitionCoordinator == nil else { return false }
            return FlareEdgeBack.begin(depth: stack.viewControllers.count, disabled: disabled,
                                       feedback: feedback, inLayer: inLayer, intercept: intercept)
        }
    }
}

#endif
