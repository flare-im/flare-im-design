/// Shift+Return inserts a newline. An active input method owns both combinations.
enum ComposerReturn {
    case submit, newline, composition

    static func intent(shift: Bool, composing: Bool) -> Self {
        if composing { return .composition }
        return resolveFormKeyboardIntent("enter", submitOnEnter: !shift) == .submit ? .submit : .newline
    }
}

#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers

/// A pointer reaches the text view through a touch hit test before UIKit
/// starts editing. Hardware Tab traversal enters without that touch.
final class ComposerTextView: UITextView {
    private var pointerEntry = false
    var focusChanged: ((ComposerFocus) -> Void)?

    var onSubmit: (() -> Void)?
    var onPasteImage: ((NSItemProvider) -> Void)?

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)), onPasteImage != nil, UIPasteboard.general.hasImages { return true }
        return super.canPerformAction(action, withSender: sender)
    }

    override func paste(_ sender: Any?) {
        guard let onPasteImage, let image = UIPasteboard.general.itemProviders.first(where: {
            $0.hasItemConformingToTypeIdentifier(UTType.image.identifier)
        }) else { return super.paste(sender) }
        onPasteImage(image)
    }

    /// Only a hardware key reaches this path. Software Return stays a line break.
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard isEditable, let onSubmit, let key = presses.first?.key,
              key.keyCode == .keyboardReturnOrEnter || key.keyCode == .keypadEnter else {
            super.pressesBegan(presses, with: event)
            return
        }
        switch ComposerReturn.intent(shift: key.modifierFlags.contains(.shift), composing: markedTextRange != nil) {
        case .submit: onSubmit()
        case .newline: insertText("\n")
        case .composition: super.pressesBegan(presses, with: event)
        }
    }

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

#endif
