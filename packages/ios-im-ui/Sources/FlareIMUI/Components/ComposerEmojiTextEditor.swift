import Foundation
import SwiftUI

/// The native editor compresses emoji tokens. Restore only when both the protocol and rendered text match.
public struct FlareComposerSelection: Equatable, Sendable {
    public let text: String
    let rendered: String
    let range: NSRange

    public init(text: String, rendered: String, range: NSRange) {
        self.text = text; self.rendered = rendered; self.range = range
    }

    func restored(text: String, rendered: String) -> NSRange? {
        guard text.utf16.elementsEqual(self.text.utf16), rendered.utf16.elementsEqual(self.rendered.utf16),
              range.location >= 0, range.location <= rendered.utf16.count,
              range.length >= 0, range.length <= rendered.utf16.count - range.location,
              Range(range, in: rendered) != nil else { return nil }
        return range
    }
}

struct ComposerEmojiTokenRun: Equatable {
    let range: NSRange
    let key: String
}

/// Known protocol emoji tokens in UTF-16 coordinates, ready for native text
/// storage. Unknown bracket text stays ordinary editable text.
func composerEmojiTokenRuns(
    _ text: String,
    isKnown: (String) -> Bool = FlareEmojiStickerCatalog.shared.hasEmojiKey
) -> [ComposerEmojiTokenRun] {
    guard let expression = try? NSRegularExpression(pattern: "\\[([a-z][a-z0-9_]*)\\]") else { return [] }
    let source = text as NSString
    return expression.matches(in: text, range: NSRange(location: 0, length: source.length)).compactMap { match in
        let key = source.substring(with: match.range(at: 1))
        return isKnown(key) ? ComposerEmojiTokenRun(range: match.range, key: key) : nil
    }
}

/// The panel asks the live text system to replace its current selection.
/// No second copy of the draft or mirrored selection to keep in sync.
enum ComposerEditorSelection {
    case preserve
    case caret(Int)
    case selectAll
}

final class ComposerInsertion {
    var insert: ((String) -> Bool)?
    /// Character offset in the draft after a mention. A reply leaves the current selection intact.
    var focus: ((ComposerEditorSelection) -> Void)?
}

/// The field owns its intrinsic width. The placeholder is never part of the
/// measurement, including when it is wider than an empty draft.
struct FlareComposerEmojiTextEditor: View {
    @Binding var text: String
    let placeholder: String
    let disabled: Bool
    let expanded: Bool
    let dockedPicker: Bool
    let fontSize: CGFloat
    let bold: Bool
    let italic: Bool
    let strike: Bool
    let underline: Bool
    let textColor: Color
    let hintColor: Color
    let insertion: ComposerInsertion
    let onSubmit: () -> Void
    let onFocus: (ComposerFocus) -> Void
    var selection: Binding<FlareComposerSelection?>? = nil
    var onPasteImage: ((NSItemProvider) -> Void)? = nil
    @ObservedObject private var catalog = FlareEmojiStickerCatalog.shared
    @FocusState private var focused: Bool
    @Environment(\.flareOverlayHostSize) private var hostSize
    #if os(macOS)
    @State private var editorWindow = FlareLayerWindow()
    #endif

    private var lines: ClosedRange<Int> {
        let normal = expanded ? 6...14 : 1...6
        guard dockedPicker, let height = hostSize?.height else { return normal }
        let room = ComposerPanelHost.dockedSpace(in: height).editor
        let limit = max(1, Int(room / (fontSize * FlareSizes.lineHeightNormal)))
        return min(limit, normal.lowerBound)...min(limit, normal.upperBound)
    }

    var body: some View {
        #if canImport(UIKit)
        FlareComposerEmojiUIKitEditor(
            text: $text, disabled: disabled, lines: lines, fontSize: fontSize,
            bold: bold, italic: italic, strike: strike, underline: underline,
            textColor: textColor, insertion: insertion, onSubmit: onSubmit, onFocus: onFocus,
            selection: selection, onPasteImage: onPasteImage
        )
        .overlay(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(.system(size: fontSize))
                    .foregroundStyle(hintColor)
                    .lineLimit(1)
                    .allowsHitTesting(false)
            }
        }
        #else
        TextField("", text: $text, prompt: Text(placeholder).foregroundColor(hintColor), axis: .vertical)
            .textFieldStyle(.plain)
            .lineLimit(lines)
            .font(.system(size: fontSize, weight: bold ? .bold : .regular))
            .italic(italic)
            .strikethrough(strike)
            .underline(underline)
            .foregroundStyle(textColor)
            .disabled(disabled)
            .frame(idealWidth: composerTextWidth(text, size: fontSize, bold: bold, italic: italic))
            .focused($focused)
            .background(FlareWindowReader(target: editorWindow))
            .onAppear {
                insertion.focus = { [field = $focused, draft = $text, window = editorWindow] selection in
                    field.wrappedValue = true
                    // Apply the requested selection after AppKit's default focus selection.
                    DispatchQueue.main.async {
                        guard field.wrappedValue else { return }
                        window.applyComposerSelection(selection, in: draft.wrappedValue)
                    }
                }
            }
            .onDisappear { insertion.focus = nil }
            .onSubmit(onSubmit)
            .onChange(of: focused) { onFocus($0 ? .keyboard : .idle) }
            .simultaneousGesture(TapGesture().onEnded { onFocus(.pointer) })
        #endif
    }
}
