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

public extension View {
    /// Keep stack navigation and its edge gesture for pages with their own kit header.
    /// Only supply a handler when the page must handle back before the stack pops.
    @ViewBuilder
    func flareStackPage(interceptBack: (() -> Void)? = nil, backDisabled: Bool = false) -> some View {
        #if os(iOS)
        flareStackChromeHidden()
            .background(FlareEdgePop(intercept: interceptBack, disabled: backDisabled)
                .frame(width: .zero, height: .zero))
        #else
        self
        #endif
    }
}

#if os(iOS)
import AVFoundation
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
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.releaseGesture()
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var intercept: (() -> Void)?
        var disabled = false
        var inLayer = false
        weak var feedback: FlareFeedback?
        weak var focusWindow: FlareLayerWindow?
        private var focus = FlarePageFocus()
        private weak var previous: UIGestureRecognizerDelegate?
        private weak var gesture: UIGestureRecognizer?
        private var wasEnabled = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let stack = navigationController else { return }
            focus.appeared(depth: stack.viewControllers.count)
            guard let pop = stack.interactivePopGestureRecognizer, pop.delegate !== self else { return }
            previous = pop.delegate
            gesture = pop
            wasEnabled = pop.isEnabled
            pop.delegate = self
            pop.isEnabled = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let stack = navigationController else { return }
            focus.disappearing(nextDepth: stack.viewControllers.count) { [focusWindow] in
                focusWindow?.captureFocus()
            }
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            releaseGesture()
        }

        func releaseGesture() {
            guard let gesture, gesture.delegate === self else { return }
            gesture.delegate = previous
            gesture.isEnabled = wasEnabled
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let stack = navigationController, stack.transitionCoordinator == nil else { return false }
            return FlareEdgeBack.begin(depth: stack.viewControllers.count, disabled: disabled,
                                       feedback: feedback, inLayer: inLayer, intercept: intercept)
        }
    }
}

/// The swipe-to-reply drag as a UIKit pan: it begins only when the drag starts mostly sideways
/// (``FlareSwipeReply/claims(dx:dy:)``) and is recognised together with the scroll view's own pan, so a vertical
/// drag is the timeline's from its first point. Translations are in points, left to right, as a SwiftUI drag's are.
@available(iOS 18.0, *)
struct SwipeReplyPan: UIGestureRecognizerRepresentable {
    let seekBounds: CGRect?
    let changed: (CGFloat, CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        if let seekBounds, let delta = context.converter.localTranslation {
            let point = context.converter.localLocation
            let origin = CGPoint(x: point.x - delta.x, y: point.y - delta.y)
            if seekBounds.contains(origin) { return }
        }
        let travel = recognizer.translation(in: recognizer.view)
        switch recognizer.state {
        case .changed: changed(travel.x, travel.y)
        case .ended: ended(travel.x, travel.y)
        // A cancelled or failed drag replies to nothing; the row goes back to rest.
        case .cancelled, .failed: ended(0, 0)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return FlareSwipeReply.claims(dx: velocity.x, dy: velocity.y)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
#endif

/// The audio session for kit playback: playback category while something plays (so the ring/silent
/// switch does not mute a voice message the user asked to hear), released for other apps afterwards.
enum FlareMediaAudioSession {
    static func activate() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }

    static func deactivate() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
    static func activateRecording() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
        try session.setActive(true)
        #endif
    }
}

#if os(iOS)
/// The field owns marked text and the insertion point. Re-rendering search
/// results must leave both intact, including when the bound value is still empty.
struct SearchBarEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var focused: Bool
    @Binding var composing: Bool
    let placeholder: String
    let fontSize: CGFloat
    let textColor: Color
    let committedOnly: Bool
    let keyboard: FlareSearchKeyboard?
    let submit: () -> Void

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.delegate = field
        field.addTarget(field, action: #selector(Field.edited), for: .editingChanged)
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.returnKeyType = .search
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: Field, context: Context) {
        field.editor = self
        field.isEnabled = context.environment.isEnabled
        field.placeholder = placeholder
        field.textColor = UIColor(textColor)
        if field.font?.pointSize != fontSize { field.font = .systemFont(ofSize: fontSize) }
        if field.acceptsCommands, field.text != text { field.text = text }
        field.syncFocus()
    }

    final class Field: UITextField, UITextFieldDelegate {
        var editor: SearchBarEditor?
        private var input = SearchInputState()
        var acceptsCommands: Bool { input.acceptsCommands(marked: markedTextRange != nil) }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            syncFocus()
        }

        func syncFocus() {
            guard let editor, window != nil, editor.focused != isFirstResponder else { return }
            if editor.focused {
                // Modal content can mount before its presentation is attached.
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.window != nil, self.editor?.focused == true else { return }
                    self.becomeFirstResponder()
                }
            } else {
                resignFirstResponder()
            }
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            if editor?.focused == false { editor?.focused = true }
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            if input.composing { edited() }
            if editor?.focused == true { editor?.focused = false }
        }

        override func unmarkText() {
            super.unmarkText()
            // Confirmation can remove the mark without changing any characters.
            if input.composing { edited() }
        }

        @objc func edited() {
            guard let editor else { return }
            input.update(text ?? "", marked: markedTextRange != nil, committedOnly: editor.committedOnly,
                         write: { if editor.text != $0 { editor.text = $0 } },
                         notify: {
                             editor.composing = $0
                             editor.keyboard?.onCompositionChange?($0)
                         })
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            performSearchKey(.submit)
            return false
        }

        override var keyCommands: [UIKeyCommand]? {
            guard acceptsCommands, let keyboard = editor?.keyboard else { return super.keyCommands }
            var commands = super.keyCommands ?? []
            if keyboard.onMove != nil {
                commands.append(command(UIKeyCommand.inputUpArrow))
                commands.append(command(UIKeyCommand.inputDownArrow))
            }
            if keyboard.onEscape != nil { commands.append(command(UIKeyCommand.inputEscape)) }
            return commands
        }

        private func command(_ input: String) -> UIKeyCommand {
            let command = UIKeyCommand(input: input, modifierFlags: [], action: #selector(handleKey(_:)))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }

        override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
            if action == #selector(handleKey(_:)) { return acceptsCommands }
            return super.canPerformAction(action, withSender: sender)
        }

        @objc private func handleKey(_ command: UIKeyCommand) {
            guard let input = command.input else { return }
            switch input {
            case UIKeyCommand.inputUpArrow: performSearchKey(.up)
            case UIKeyCommand.inputDownArrow: performSearchKey(.down)
            case UIKeyCommand.inputEscape: performSearchKey(.escape)
            default: break
            }
        }

        private func performSearchKey(_ key: SearchInputState.Key) {
            guard let editor else { return }
            input.perform(key, marked: markedTextRange != nil, keyboard: editor.keyboard, submit: editor.submit)
        }
    }
}
#endif

/// A transparent source of secondary clicks. A touch, primary click or drag
/// must still reach the bubble's own controls and the timeline scroll view.
#if os(iOS)
struct MessageSecondaryClick: UIViewRepresentable {
    let action: (CGPoint) -> Void

    func makeUIView(context: Context) -> Region {
        let region = Region()
        region.isUserInteractionEnabled = false
        return region
    }
    func updateUIView(_ view: Region, context: Context) { view.action = action }

    final class Region: UIView, UIGestureRecognizerDelegate {
        var action: ((CGPoint) -> Void)?
        private lazy var click: UITapGestureRecognizer = {
            let tap = UITapGestureRecognizer(target: self, action: #selector(openMenu))
            tap.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
            tap.buttonMaskRequired = .secondary
            tap.delegate = self
            return tap
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            click.view?.removeGestureRecognizer(click)
            guard let window else { return }
            var container = superview
            while let view = container, !(view is UIScrollView) { container = view.superview }
            (container ?? window).addGestureRecognizer(click)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard bounds.contains(touch.location(in: self)), let window, let target = touch.view else { return false }
            // A cached row outside the scroll viewport must not take another pane's click.
            return target.window === window && !isHidden && clipsContain(touch)
        }

        private func clipsContain(_ touch: UITouch) -> Bool {
            var ancestor = superview
            while let view = ancestor {
                if view.isHidden || (view.clipsToBounds && !view.bounds.contains(touch.location(in: view))) { return false }
                ancestor = view.superview
            }
            return true
        }

        @objc private func openMenu() { action?(click.location(in: self)) }
    }
}
#endif

extension View {
    /// The message itself is a keyboard stop. On iOS 16 only controls can
    /// receive hardware-keyboard focus, so use a background control there.
    @ViewBuilder
    func flareMessageFocus(_ focused: FocusState<Bool>.Binding, open: @escaping () -> Void) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            focusable()
                .focused(focused)
                .onKeyPress(.return) { open(); return .handled }
                .onKeyPress(.space) { open(); return .handled }
        } else {
            background {
                Button(action: open) { Color.clear }
                    .buttonStyle(.plain)
                    .focused(focused)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

#if os(iOS)
/// A tap in another pane can dismiss a transient layer without blocking that pane's controls.
struct FlareOutsideTapRegion: UIViewRepresentable {
    let dismiss: () -> Void

    func makeUIView(context: Context) -> TapRegion { TapRegion() }
    func updateUIView(_ view: TapRegion, context: Context) { view.dismiss = dismiss }

    final class TapRegion: UIView, UIGestureRecognizerDelegate {
        var dismiss: (() -> Void)?
        private weak var observedWindow: UIWindow?
        private lazy var tap: UITapGestureRecognizer = {
            let tap = UITapGestureRecognizer(target: self, action: #selector(didTap))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            return tap
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            observedWindow?.removeGestureRecognizer(tap)
            window?.addGestureRecognizer(tap)
            observedWindow = window
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            !bounds.contains(touch.location(in: self))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }

        @objc private func didTap() { dismiss?() }
    }
}
#endif

#if canImport(UIKit)
/// A pointer reaches the text view through a touch hit test before UIKit
/// starts editing. Hardware Tab traversal enters without that touch.
private final class ComposerTextView: UITextView {
    private var pointerEntry = false
    var focusChanged: ((ComposerFocus) -> Void)?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let target = super.hitTest(point, with: event)
        if target != nil, event?.type == .touches {
            pointerEntry = true
            if isFirstResponder { focusChanged?(.pointer) }
        }
        return target
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        if context.nextFocusedView === self,
           !context.focusHeading.isDisjoint(with: [.next, .previous]) {
            pointerEntry = false
            focusChanged?(.keyboard)
        } else if context.previouslyFocusedView === self, !isFirstResponder {
            focusChanged?(.idle)
        }
    }

    func beganEditing() {
        focusChanged?(pointerEntry ? .pointer : .keyboard)
        pointerEntry = false
    }

    func endedEditing() {
        pointerEntry = false
        focusChanged?(.idle)
    }
}

private final class FlareComposerEmojiAttachment: NSTextAttachment {
    let token: String

    init(token: String, image: UIImage) {
        self.token = token
        super.init(data: nil, ofType: nil)
        self.image = image
        let side = FlareSizes.iconSizeLg + FlareSizes.spacing3xs
        bounds = CGRect(x: 0, y: -FlareSizes.spacingXs, width: side, height: side)
    }

    required init?(coder: NSCoder) {
        token = coder.decodeObject(forKey: "flareToken") as? String ?? ""
        super.init(coder: coder)
    }

    override func encode(with coder: NSCoder) {
        coder.encode(token, forKey: "flareToken")
        super.encode(with: coder)
    }
}

struct FlareComposerEmojiUIKitEditor: UIViewRepresentable {
    @Binding var text: String
    let disabled: Bool
    let expanded: Bool
    let fontSize: CGFloat
    let bold: Bool
    let italic: Bool
    let strike: Bool
    let underline: Bool
    let textColor: Color
    let insertion: ComposerInsertion
    let onFocus: (ComposerFocus) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = ComposerTextView()
        view.focusChanged = onFocus
        insertion.insert = { [weak view, weak coordinator = context.coordinator] token in
            guard let view, let coordinator else { return false }
            return coordinator.insert(token, in: view)
        }
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.alwaysBounceVertical = false
        view.isEditable = !disabled
        view.isSelectable = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.render(text, in: view, moveCaretToEnd: true)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        (view as? ComposerTextView)?.focusChanged = onFocus
        let editable = !disabled
        if view.isEditable != editable { view.isEditable = editable }
        // The IME owns the string and selection until it commits. Resizing
        // only asks for another fit and must never reset typing attributes.
        guard view.markedTextRange == nil else { return }
        let serialized = context.coordinator.rawText(from: view.attributedText)
        if serialized != text || context.coordinator.presentationChanged {
            context.coordinator.render(text, in: view, moveCaretToEnd: serialized != text)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        // An unspecified width is the layout's intrinsic measurement. The
        // actual attributed storage includes the current font and marked text.
        guard let width = proposal.width, width.isFinite else {
            return CGSize(width: composerTextWidth(uiView.attributedText), height: FlareSizes.spacing2xl)
        }
        guard width > 0 else { return .zero }
        let measured = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let maximum = expanded ? FlareSizes.detailPaneDefaultWidth : FlareSizes.componentDocumentSlotHeight
        return CGSize(width: width, height: min(max(FlareSizes.spacing2xl, measured.height), maximum))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: FlareComposerEmojiUIKitEditor
        private var rendering = false
        private var lastStyle: Style?

        struct Style: Equatable {
            let fontSize: CGFloat
            let bold, italic, strike, underline: Bool
            let color: Color
        }

        init(_ parent: FlareComposerEmojiUIKitEditor) { self.parent = parent }

        var presentationChanged: Bool { lastStyle != style }

        private var style: Style {
            Style(fontSize: parent.fontSize, bold: parent.bold, italic: parent.italic,
                  strike: parent.strike, underline: parent.underline, color: parent.textColor)
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            (textView as? ComposerTextView)?.beganEditing()
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            (textView as? ComposerTextView)?.endedEditing()
        }

        func insert(_ token: String, in view: UITextView) -> Bool {
            guard view.isEditable, view.markedTextRange == nil else { return false }
            let selection = view.selectedRange
            guard selection.location <= view.textStorage.length else { return false }
            let replacement = attributedText(token)
            view.textStorage.replaceCharacters(in: selection, with: replacement)
            view.selectedRange = NSRange(location: selection.location + replacement.length, length: 0)
            textViewDidChange(view)
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !rendering else { return }
            textView.invalidateIntrinsicContentSize()
            let raw = rawText(from: textView.attributedText)
            if parent.text != raw { parent.text = raw }
        }

        func render(_ raw: String, in view: UITextView, moveCaretToEnd: Bool) {
            rendering = true
            defer { rendering = false }
            let result = attributedText(raw)
            let oldSelection = view.selectedRange
            view.attributedText = result
            view.selectedRange = moveCaretToEnd || NSMaxRange(oldSelection) > result.length
                ? NSRange(location: result.length, length: 0) : oldSelection
            applyTypingAttributes(to: view)
            lastStyle = style
        }

        private func attributedText(_ raw: String) -> NSAttributedString {
            let result = NSMutableAttributedString()
            let source = raw as NSString
            var cursor = 0
            for run in composerEmojiTokenRuns(raw) {
                if run.range.location > cursor {
                    result.append(NSAttributedString(string: source.substring(with: NSRange(
                        location: cursor,
                        length: run.range.location - cursor
                    ))))
                }
                if let image = FlareEmojiStickerCatalog.shared.emojiStaticImage(run.key) {
                    result.append(NSAttributedString(attachment: FlareComposerEmojiAttachment(
                        token: source.substring(with: run.range),
                        image: image
                    )))
                } else {
                    result.append(NSAttributedString(string: source.substring(with: run.range)))
                }
                cursor = run.range.location + run.range.length
            }
            if cursor < source.length {
                result.append(NSAttributedString(string: source.substring(from: cursor)))
            }
            result.addAttributes(textAttributes, range: NSRange(location: 0, length: result.length))
            return result
        }

        func rawText(from value: NSAttributedString?) -> String {
            guard let value, value.length > 0 else { return "" }
            var raw = ""
            value.enumerateAttributes(in: NSRange(location: 0, length: value.length)) { attributes, range, _ in
                if let attachment = attributes[.attachment] as? FlareComposerEmojiAttachment {
                    raw += attachment.token
                } else {
                    raw += value.attributedSubstring(from: range).string
                }
            }
            return raw
        }

        func applyTypingAttributes(to view: UITextView) {
            view.typingAttributes = textAttributes
            view.tintColor = UIColor(parent.textColor)
        }

        private var textAttributes: [NSAttributedString.Key: Any] {
            var traits: UIFontDescriptor.SymbolicTraits = []
            if parent.bold { traits.insert(.traitBold) }
            if parent.italic { traits.insert(.traitItalic) }
            let base = UIFont.systemFont(ofSize: parent.fontSize)
            let descriptor = base.fontDescriptor.withSymbolicTraits(traits) ?? base.fontDescriptor
            var attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont(descriptor: descriptor, size: parent.fontSize),
                .foregroundColor: UIColor(parent.textColor),
            ]
            if parent.strike { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if parent.underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            return attributes
        }
    }
}
#elseif os(macOS)
import AppKit

func composerTextWidth(_ text: String, size: CGFloat, bold: Bool, italic: Bool) -> CGFloat {
    let font = NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
    let actual = italic ? NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) : font
    return composerTextWidth(NSAttributedString(string: text, attributes: [.font: actual]))
}
#endif

/// Measure continuous text runs with their native attributes and count each
/// rendered attachment once at its actual width, independent of its key length.
func composerTextWidth(_ text: NSAttributedString) -> CGFloat {
    var width: CGFloat = 0
    text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
        if let attachment = value as? NSTextAttachment {
            width += attachment.bounds.width * CGFloat(range.length)
        } else {
            width += text.attributedSubstring(from: range).size().width
        }
    }
    return width
}

extension View {
    /// The AppKit test host can exclude standard buttons from the key loop
    /// when keyboard navigation is off. Both triggers and grid buttons must
    /// participate for Return to reach the grid and Escape to restore focus.
    @ViewBuilder
    func flareComposerFocus<ID: Hashable>(_ focus: FocusState<ID?>.Binding, equals id: ID,
                                          activate: @escaping () -> Void) -> some View {
        #if os(macOS)
        if #available(macOS 14, *) {
            focusable(true, interactions: .edit)
                .focused(focus, equals: id)
                .onKeyPress(.space) { activate(); return .handled }
                .onKeyPress(.return) { activate(); return .handled }
        } else {
            focused(focus, equals: id)
        }
        #else
        focused(focus, equals: id)
        #endif
    }
}


/// A window-local focus bookmark keeps keyboard and assistive focus in the presenting scene.
@MainActor
final class FlareLayerWindow {
    #if os(iOS)
    weak var view: UIView?

    func captureFocus() -> () -> Void {
        guard let window = view?.window else { return {} }
        let responder = firstResponder(in: window)
        let focused = UIFocusSystem.focusSystem(for: window)?.focusedItem as? UIView
        let accessible = UIAccessibility.focusedElement(using: nil) as AnyObject?
        return { [weak window, weak responder, weak focused, weak accessible] in
            guard let window, window.isKeyWindow else { return }
            if let responder, responder.window === window, self.firstResponder(in: window) == nil {
                responder.becomeFirstResponder()
            }
            if let focused, focused.window === window, focused.canBecomeFocused {
                let system = UIFocusSystem.focusSystem(for: window)
                system?.requestFocusUpdate(to: focused)
                system?.updateFocusIfNeeded()
            }
            if let accessible, UIAccessibility.isVoiceOverRunning {
                UIAccessibility.post(notification: .layoutChanged, argument: accessible)
            }
        }
    }

    private func firstResponder(in root: UIView) -> UIView? {
        if root.isFirstResponder { return root }
        for child in root.subviews {
            if let responder = firstResponder(in: child) { return responder }
        }
        return nil
    }
    #elseif os(macOS)
    weak var view: NSView?

    func captureFocus() -> () -> Void {
        let before = view?.window?.firstResponder as? NSView
        return { [weak before] in
            guard let before, let window = before.window, window === self.view?.window else { return }
            window.makeFirstResponder(before)
        }
    }
    #endif
}

#if os(iOS)
struct FlareWindowReader: UIViewRepresentable {
    let target: FlareLayerWindow
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        target.view = view
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
#elseif os(macOS)
struct FlareWindowReader: NSViewRepresentable {
    let target: FlareLayerWindow
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        target.view = view
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
#endif

enum FlareLayerPlatform {
    @MainActor
    static func endEditing() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

#if os(iOS)
/// Render decoded frames only. SwiftUI owns every playback control.
struct FlareVideoFrames: UIViewRepresentable {
    let player: AVPlayer
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var video: AVPlayerLayer? { layer as? AVPlayerLayer }
    }
    func makeUIView(context: Context) -> Surface {
        let surface = Surface()
        surface.video?.videoGravity = .resizeAspect
        surface.isUserInteractionEnabled = false
        return surface
    }
    func updateUIView(_ view: Surface, context: Context) { view.video?.player = player }
    static func dismantleUIView(_ view: Surface, coordinator: ()) { view.video?.player = nil }
}
#endif
