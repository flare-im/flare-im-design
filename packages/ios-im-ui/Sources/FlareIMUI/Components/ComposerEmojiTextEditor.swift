import Foundation
import SwiftUI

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
final class ComposerInsertion {
    var insert: ((String) -> Bool)?
}

/// The field owns its intrinsic width. The placeholder is never part of the
/// measurement, including when it is wider than an empty draft.
struct FlareComposerEmojiTextEditor: View {
    @Binding var text: String
    let placeholder: String
    let disabled: Bool
    let expanded: Bool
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
    @ObservedObject private var catalog = FlareEmojiStickerCatalog.shared
    @FocusState private var focused: Bool

    var body: some View {
        #if canImport(UIKit)
        FlareComposerEmojiUIKitEditor(
            text: $text, disabled: disabled, expanded: expanded, fontSize: fontSize,
            bold: bold, italic: italic, strike: strike, underline: underline,
            textColor: textColor, insertion: insertion, onSubmit: onSubmit, onFocus: onFocus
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
            .lineLimit(expanded ? 6...14 : 1...6)
            .font(.system(size: fontSize, weight: bold ? .bold : .regular))
            .italic(italic)
            .strikethrough(strike)
            .underline(underline)
            .foregroundStyle(textColor)
            .disabled(disabled)
            .frame(idealWidth: composerTextWidth(text, size: fontSize, bold: bold, italic: italic))
            .focused($focused)
            .onSubmit(onSubmit)
            .onChange(of: focused) { onFocus($0 ? .keyboard : .idle) }
            .simultaneousGesture(TapGesture().onEnded { onFocus(.pointer) })
        #endif
    }
}
