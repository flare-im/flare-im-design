import SwiftUI
#if os(iOS)
import UIKit
#endif

/// How a ``SearchBarView`` takes part in interaction.
enum SearchBarRole: Equatable {
    /// A live text field with a clear button.
    case field
    /// Read-only with `onActivate`: the whole bar is one button that opens search.
    case entry
    /// Read-only without a handler: display only, no control.
    case display
}

/// `compact` fits the docked mention picker. `palette` is the wide, borderless search surface.
public enum FlareSearchBarAppearance: Sendable {
    case filled, quiet, compact, palette

    func height(readOnly: Bool) -> CGFloat {
        if readOnly { return 40 }
        if self == .compact { return 34 }
        return self == .filled ? FlareSizes.touchTargetMin : FlareSizes.touchTarget
    }

    var fontSize: CGFloat {
        switch self {
        case .filled, .quiet: return FlareTextRoles.listRow.fontSize
        case .compact: return FlareTextRoles.body.fontSize
        case .palette: return FlareTextRoles.subPageTitleMobile.fontSize
        }
    }
}

/// Hardware keyboard navigation for an editable search bar. Movement is relative
/// to the current result. Return uses the bar's ordinary submit action.
public struct FlareSearchKeyboard {
    let autofocus: Bool
    let onMove: ((Int) -> Void)?
    let onEscape: (() -> Void)?
    let onCompositionChange: ((Bool) -> Void)?

    /// Up sends −1, Down sends +1. The input method keeps its candidate keys
    /// while composing. Its final text reaches the binding before the end event.
    public init(autofocus: Bool = false, onMove: ((Int) -> Void)? = nil,
                onEscape: (() -> Void)? = nil, onCompositionChange: ((Bool) -> Void)? = nil) {
        self.autofocus = autofocus
        self.onMove = onMove
        self.onEscape = onEscape
        self.onCompositionChange = onCompositionChange
    }
}

/// Unified search field. Spec: General/SearchBar (`SearchBarView`).
public struct SearchBarView: View {
    @Binding private var text: String
    private let appearance: FlareSearchBarAppearance
    private let placeholder: String?
    private let loading: Bool
    private let readOnly: Bool
    private let dismissesKeyboardOnOutsideTap: Bool
    private let committedOnly: Bool
    private let keyboard: FlareSearchKeyboard?
    private let onSubmit: (() -> Void)?
    private let onActivate: (() -> Void)?
    @FocusState private var focused: Bool
    @State private var editorFocused = false
    @State private var composing = false
    @ScaledMetric private var scale: CGFloat = 1
    private var fieldSize: CGFloat { appearance.fontSize * scale }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    /// - Parameters:
    ///   - readOnly: An entry that opens search instead of taking input: the same bar (icon plus
    ///     the value or placeholder) with no caret, focus or clear button.
    ///   - onActivate: With `readOnly`, the whole bar is one button (labelled with the placeholder
    ///     or "Search") that calls this on tap, Return or Space. Without it the bar is display only.
    ///   - dismissesKeyboardOnOutsideTap: On iOS, a tap outside the search bar ends editing without consuming the tap.
    ///   - committedOnly: On iOS, leave marked text in the editor until the input method commits it.
    ///   - keyboard: Optional initial focus and result navigation while the field is editing.
    public init(text: Binding<String>, placeholder: String? = nil, loading: Bool = false,
                readOnly: Bool = false, appearance: FlareSearchBarAppearance = .filled,
                dismissesKeyboardOnOutsideTap: Bool = false,
                committedOnly: Bool = false, keyboard: FlareSearchKeyboard? = nil,
                onSubmit: (() -> Void)? = nil, onActivate: (() -> Void)? = nil) {
        self._text = text; self.placeholder = placeholder; self.loading = loading; self.appearance = appearance
        self.dismissesKeyboardOnOutsideTap = dismissesKeyboardOnOutsideTap
        self.committedOnly = committedOnly
        self.keyboard = keyboard
        self.readOnly = readOnly; self.onSubmit = onSubmit; self.onActivate = onActivate
    }

    static func role(readOnly: Bool, onActivate: (() -> Void)?) -> SearchBarRole {
        guard readOnly else { return .field }
        return onActivate == nil ? .display : .entry
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        switch Self.role(readOnly: readOnly, onActivate: onActivate) {
        case .field:
            bar(colors) {
                input(colors)
                if loading {
                    ProgressView().controlSize(.mini)
                } else if !text.isEmpty && !composing {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle")
                            .font(.system(size: FlareSizes.iconSizeSm))
                            .foregroundColor(colors.textSecondary)
                            .flareTouchTarget()
                    }
                    .buttonStyle(.plain)
                    .flareCompactLayout(width: 30, height: fieldSize)
                    .accessibilityLabel(strings.clearSearch)
                }
                if appearance == .palette, let close = keyboard?.onEscape {
                    Button(action: close) {
                        Text(verbatim: "Esc")
                            .font(.system(size: FlareTextRoles.caption.fontSize * scale, weight: .medium))
                            .foregroundColor(colors.textSecondary)
                            .flareTouchTarget()
                    }
                    .buttonStyle(.plain)
                    .flareCompactLayout(width: 32, height: 32)
                    .accessibilityLabel(strings.close)
                    .disabled(composing)
                }
            }
            #if os(iOS)
            .background {
                if dismissesKeyboardOnOutsideTap && (focused || editorFocused) {
                    FlareOutsideTapRegion { dismissKeyboard() }
                }
            }
            #endif
        case .entry:
            Button { onActivate?() } label: { readOnlyBar(colors).flareTouchTarget() }
                .flareCompactLayout(height: appearance.height(readOnly: true))
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(placeholder ?? strings.search)
                .accessibilityValue(text)
                .accessibilityAddTraits(.isButton)
        case .display:
            readOnlyBar(colors).accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func input(_ colors: FlareColors) -> some View {
        #if os(iOS)
        if committedOnly || keyboard != nil {
            SearchBarEditor(text: $text, focused: $editorFocused, composing: $composing,
                            placeholder: placeholder ?? strings.search, fontSize: fieldSize,
                            textColor: colors.textPrimary, placeholderColor: colors.textSecondary,
                            committedOnly: committedOnly,
                            keyboard: keyboard, submit: submit)
                .onAppear { if keyboard?.autofocus == true { editorFocused = true } }
        } else {
            standardField(colors)
        }
        #else
        standardField(colors)
        #endif
    }

    private func standardField(_ colors: FlareColors) -> some View {
        let label = placeholder ?? strings.search
        return TextField(label, text: $text, prompt: Text(label).foregroundColor(colors.textSecondary))
            .font(.system(size: fieldSize))
            .foregroundColor(colors.textPrimary)
            .textFieldStyle(.plain)
            .focused($focused)
            .onAppear { if keyboard?.autofocus == true { focused = true } }
            .onSubmit(submit)
    }

    private func dismissKeyboard() {
        focused = false
        editorFocused = false
    }

    private func submit() {
        if dismissesKeyboardOnOutsideTap { dismissKeyboard() }
        onSubmit?()
    }

    /// Icon plus the value, or the placeholder in the secondary tone.
    private func readOnlyBar(_ colors: FlareColors) -> some View {
        bar(colors) {
            Text(text.isEmpty ? (placeholder ?? strings.search) : text)
                .font(.system(size: fieldSize))
                .foregroundColor(text.isEmpty ? colors.textSecondary : colors.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if loading { ProgressView().controlSize(.mini) }
        }
    }

    private func bar<Field: View>(_ colors: FlareColors, @ViewBuilder field: () -> Field) -> some View {
        let palette = appearance == .palette
        let filled = appearance == .filled || appearance == .compact
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
        let glyph = filled ? (readOnly || appearance == .compact ? FlareSizes.iconSizeSm : 18) : FlareSizes.iconSizeMd
        let inset: CGFloat = appearance == .quiet ? FlareSizes.spacingSm : appearance == .compact ? 12 : 13
        return HStack(spacing: palette ? 10 : readOnly ? 7 : appearance == .filled ? 9 : FlareSizes.spacingSm) {
            IconView("search", size: glyph, color: palette ? colors.primaryText : colors.textSecondary)
            field()
        }
        .padding(.leading, palette ? FlareSizes.spacingXl : inset)
        .padding(.trailing, palette ? FlareSizes.spacing2md : inset)
        .frame(minHeight: appearance.height(readOnly: readOnly))
        .background(shape.fill(filled ? colors.bgTertiary : .clear))
        .overlay {
            if focused || editorFocused {
                if filled { shape.strokeBorder(colors.borderSelected, lineWidth: 2).allowsHitTesting(false) }
                if appearance == .quiet { Rectangle().strokeBorder(colors.borderSelected).allowsHitTesting(false) }
            }
        }
    }
}
