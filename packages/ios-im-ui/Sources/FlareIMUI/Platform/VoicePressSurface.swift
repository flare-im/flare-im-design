import SwiftUI

/// Pointer events belong to this surface. The underlying kit button keeps its
/// keyboard and accessibility actions, without a second tap after touch-up.
struct VoicePressSurface {
    let voice: ComposerVoice
    let blocked: Bool
    let send: ComposerVoice.Send
}

#if os(iOS)
    extension VoicePressSurface: UIViewRepresentable {
        func makeUIView(context: Context) -> Surface { Surface() }
        func updateUIView(_ view: Surface, context: Context) { view.input = self }

        final class Surface: UIView {
            var input: VoicePressSurface?
            private var origin: CGPoint?

            override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
                guard origin == nil, let touch = touches.first, let input else { return }
                let pointer = touch.type == .indirectPointer
                if pointer, event?.buttonMask != .primary { return }
                origin = touch.location(in: nil)
                input.voice.press(pointer: pointer, blocked: input.blocked, send: input.send)
            }

            private func translation(_ touches: Set<UITouch>) -> CGSize? {
                guard let origin, let point = touches.first?.location(in: nil) else { return nil }
                return CGSize(width: point.x - origin.x, height: point.y - origin.y)
            }

            override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
                if let delta = translation(touches) { input?.voice.move(delta) }
            }

            override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
                guard let delta = translation(touches) else { return }
                origin = nil
                input?.voice.release(delta)
            }

            override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
                guard origin != nil else { return }
                blur()
            }

            override func didMoveToWindow() {
                super.didMoveToWindow()
                NotificationCenter.default.removeObserver(self, name: UIWindow.didResignKeyNotification, object: nil)
                if let window {
                    NotificationCenter.default.addObserver(
                        self, selector: #selector(blur),
                        name: UIWindow.didResignKeyNotification, object: window)
                } else if origin != nil {
                    blur()
                }
            }

            @objc private func blur() {
                origin = nil
                if let voice = input?.voice, voice.mode == .holding || voice.mode == .pending { voice.interrupt() }
            }
        }
    }
#elseif os(macOS)
    extension VoicePressSurface: NSViewRepresentable {
        func makeNSView(context: Context) -> Surface { Surface() }
        func updateNSView(_ view: Surface, context: Context) { view.input = self }

        final class Surface: NSView {
            var input: VoicePressSurface?
            private var origin: CGPoint?
            private var monitor: Any?

            override func mouseDown(with event: NSEvent) {
                guard let input, origin == nil, !event.modifierFlags.contains(.control) else { return }
                origin = event.locationInWindow
                input.voice.press(pointer: true, blocked: input.blocked, send: input.send)
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] key in
                    guard let self, key.keyCode == 53 else { return key }
                    self.endTracking()
                    self.input?.voice.escape()
                    return nil
                }
            }

            private func translation(_ event: NSEvent) -> CGSize? {
                guard let origin else { return nil }
                return CGSize(width: event.locationInWindow.x - origin.x, height: origin.y - event.locationInWindow.y)
            }

            override func mouseDragged(with event: NSEvent) {
                if let delta = translation(event) { input?.voice.move(delta) }
            }

            override func mouseUp(with event: NSEvent) {
                guard let delta = translation(event) else { return }
                endTracking()
                input?.voice.release(delta)
            }

            private func endTracking() {
                origin = nil
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }

            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
                if let window {
                    NotificationCenter.default.addObserver(
                        self, selector: #selector(blur),
                        name: NSWindow.didResignKeyNotification, object: window)
                } else if origin != nil {
                    blur()
                }
            }

            @objc private func blur() {
                endTracking()
                if let voice = input?.voice, voice.mode == .holding || voice.mode == .pending { voice.interrupt() }
            }
        }
    }
#endif
