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

/// Whether a ``SearchBarView`` draws a surface (Vue `appearance`): `filled` is the light rounded pill for a search
/// floating over content; `quiet` draws none, for a search that stays at the top of a list (the icon, placeholder and
/// 48pt row are unchanged).
public enum FlareSearchBarAppearance: Sendable { case filled, quiet }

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
    @ScaledMetric private var fieldSize: CGFloat = FlareSizes.fontSizeLg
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
                        Image(systemName: "xmark.circle").foregroundColor(colors.textTertiary)
                            .flareTouchTarget()
                    }
                    .buttonStyle(.plain)
                    .flareCompactLayout(height: fieldSize)
                    .accessibilityLabel(strings.clearSearch)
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
            Button { onActivate?() } label: { readOnlyBar(colors).contentShape(Rectangle()) }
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
                            textColor: colors.textPrimary, committedOnly: committedOnly,
                            keyboard: keyboard, submit: submit)
                .onAppear { if keyboard?.autofocus == true { editorFocused = true } }
        } else {
            standardField
        }
        #else
        standardField
        #endif
    }

    private var standardField: some View {
        TextField(placeholder ?? strings.search, text: $text)
            .font(.system(size: fieldSize))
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

    /// Icon plus the value, or the placeholder in the tertiary tone.
    private func readOnlyBar(_ colors: FlareColors) -> some View {
        bar(colors) {
            Text(text.isEmpty ? (placeholder ?? strings.search) : text)
                .font(.system(size: fieldSize))
                .foregroundColor(text.isEmpty ? colors.textTertiary : colors.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if loading { ProgressView().controlSize(.mini) }
        }
    }

    /// 搜索栏的一行：**行拥有高度**，内容不得自己加 minHeight。
    ///
    /// 总高 = `FlareSizes.touchTarget`，垂直内边距 0 —— 这是另外三端早已遵守的契约
    /// （Vue `min-height: touch-target` + `padding: 0 …`；Flutter 明确写成
    /// `touchTarget - padding.vertical`；Android `heightIn(min = touchTarget)`）。
    /// iOS 这边原来是内层 `minHeight: 48`（只读态 44）**再加** 8+8 垂直内边距，
    /// 于是列表页那条搜索栏实测 60pt、可编辑态 64pt，在会话列表上方明显臃肿。
    /// 同一类错误也出现在 `InputView` 的图标键上：内部元素撑高行，而不是填满行。
    private func bar<Field: View>(_ colors: FlareColors, @ViewBuilder field: () -> Field) -> some View {
        HStack(spacing: FlareSizes.spacingSm) {
            // Vue's 16pt magnifier.
            Image(systemName: "magnifyingglass").font(.system(size: FlareSizes.iconSizeSm)).foregroundColor(colors.textTertiary)
            field()
        }
        .padding(.horizontal, appearance == .quiet ? FlareSizes.spacingSm : FlareSizes.spacingMd)
        .frame(minHeight: FlareSizes.touchTarget)
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).fill(appearance == .quiet ? Color.clear : colors.bgSecondary))
    }
}

/// General text input. Spec: General/Input (`InputView`).
public struct InputView: View {
    @Binding private var text: String
    private let placeholder: String
    private let multiline: Bool
    private let size: FlareControlSize
    private let maxLength: Int?
    private let disabled: Bool
    private let clearable: Bool
    private let secure: Bool
    private let numeric: Bool
    private let revealable: Bool
    /// Draw the value in the platform's monospaced face (codes, identifiers); the field's geometry does not change.
    private let monospace: Bool
    private let onSubmit: (() -> Void)?
    /// A change takes the keyboard to this field (a form moving to its first wrong field).
    private let focusRequest: Int
    @ScaledMetric(relativeTo: .body) private var fieldSize: CGFloat = FlareSizes.fontSizeLg
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @FocusState private var focused: Bool
    /// R6: the error of the ``FormFieldView`` around it: the error outline, read as the field's hint.
    @Environment(\.flareFieldError) private var fieldError
    /// Unmasking is the person's own, momentary choice: it lives in the field and is never reported.
    @State private var revealed = false

    public init(text: Binding<String>, placeholder: String = "", multiline: Bool = false,
                maxLength: Int? = nil, disabled: Bool = false, clearable: Bool = false,
                /// Mask the value (password entry). Forces single-line.
                secure: Bool = false,
                numeric: Bool = false,
                /// A secure field the person can unmask: the field draws the reveal key itself, named by the kit.
                revealable: Bool = false,
                monospace: Bool = false,
                size: FlareControlSize = .md,
                focusRequest: Int = 0,
                onSubmit: (() -> Void)? = nil) {
        self.focusRequest = focusRequest
        self._text = text; self.placeholder = placeholder; self.multiline = multiline; self.size = size
        self.maxLength = maxLength; self.disabled = disabled; self.clearable = clearable
        self.secure = secure; self.numeric = numeric; self.revealable = revealable; self.monospace = monospace; self.onSubmit = onSubmit
    }

    private var minimumHeight: CGFloat {
        #if os(iOS)
        max(size.height, FlareSizes.touchTargetMin)
        #else
        size.height
        #endif
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        VStack(alignment: .trailing, spacing: 4) {
            HStack {
                // Field font is pinned to fontSizeLg (14) and the placeholder is drawn in
                // textTertiary (Android / Flutter parity); multiline starts at one line.
                ZStack(alignment: .leading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .font(.system(size: fieldSize))
                            .foregroundColor(colors.textTertiary)
                            .lineLimit(1)
                            .allowsHitTesting(false)
                    }
                    Group {
                        if secure && !revealed {
                            SecureField("", text: $text)
                                #if os(iOS)
                                .keyboardType(numeric ? .numberPad : .default)
                                .textInputAutocapitalization(.never)
                                #endif
                                .autocorrectionDisabled()
                                .focused($focused)
                                .onSubmit { onSubmit?() }
                        } else if multiline {
                            TextField("", text: $text, axis: .vertical).lineLimit(1...6).focused($focused)
                        } else {
                            TextField("", text: $text).focused($focused).onSubmit { onSubmit?() }
                        }
                    }
                    .font(.system(size: fieldSize, design: monospace ? .monospaced : .default))
                    .foregroundColor(colors.textPrimary)
                    .accessibilityHint(fieldError ?? "")
                    .onChange(of: focusRequest) { if $0 > 0 { focused = true } }
                }
                // Both field keys are icon-only controls, so each reserves a full touch target (FR-077);
                // only one is ever drawn, since a masked field is not clearable.
                //
                // `flareCompactLayout` is what keeps the key from making the row taller. Without it the
                // 44pt target is laid out **inside** the row's vertical padding, so a revealable password
                // field stood 2 x spacingSm taller than the plain field right above it — visible as soon
                // as the two sit in one form. With it the layout box is the text's own height, the label
                // keeps its 44pt frame, and the part of the target outside the box still takes taps.
                if clearable && !text.isEmpty && !disabled && !secure {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle").foregroundColor(colors.textTertiary)
                            .flareTouchTarget()
                    }
                    .buttonStyle(.plain)
                    .flareCompactLayout(height: fieldSize)
                    .accessibilityLabel(strings.clear)
                }
                if secure && revealable && !multiline && !disabled {
                    Button { revealed.toggle() } label: {
                        Image(systemName: flareIconSymbol(revealed ? "eye-off" : "eye")).foregroundColor(colors.textTertiary)
                            .flareTouchTarget()
                    }
                    .buttonStyle(.plain)
                    .flareCompactLayout(height: fieldSize)
                    .accessibilityLabel(revealed ? strings.inputHide : strings.inputReveal)
                    .accessibilityAddTraits(revealed ? .isSelected : [])
                }
            }
            .textFieldStyle(.plain)
            .disabled(disabled)
            .padding(.horizontal, FlareSizes.spacingMd)
            .padding(.vertical, FlareSizes.spacingSm)
            .frame(minHeight: minimumHeight)
            .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).fill(colors.bgSecondary))
            .overlay(
                RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
                    .stroke(fieldError != nil ? colors.error : focused ? colors.borderSelected : colors.borderPrimary, lineWidth: 1)
                    // The border is decoration drawn over the row: without this it takes the taps
                    // meant for the keys inside it (FR-150).
                    .allowsHitTesting(false)
            )
            // §12.22: focus adds a focusRing halo outside the selected edge (Vue Input `0 0 0 2px`).
            .flareFocusHalo(focused, cornerRadius: FlareSizes.radiusLg, color: colors.focusRing)
            .animation(FlareMotion.fastAnimation, value: focused)
            .onChange(of: text) { newValue in
                if let m = maxLength, newValue.count > m { text = String(newValue.prefix(m)) }
            }
            if let m = maxLength {
                Text("\(text.count)/\(m)")
                    .font(.system(size: FlareSizes.fontSizeXs))
                    .foregroundColor(text.count >= m ? colors.errorText : colors.textTertiary)
            }
        }
    }
}

/// Compact equal-width segmented selector (分段选择器). Spec: General/SegmentedControl.
/// Mutually-exclusive `options`; the selected segment is surfaced on a raised chip. The rail is a 48pt touch
/// target tall and each segment takes taps across the rail's full height, its inset included. `accent` colours the
/// selected segment's label (a text colour, readable on the raised chip); nil keeps the brand's `primaryText`.
public struct SegmentedControlView: View {
    private let options: [String]
    private let selectedIndex: Int
    private let onSelect: ((Int) -> Void)?
    private let accent: Color?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(options: [String], selectedIndex: Int, onSelect: ((Int) -> Void)? = nil, accent: Color? = nil) {
        self.options = options; self.selectedIndex = selectedIndex; self.onSelect = onSelect; self.accent = accent
    }

    /// The gap between the rail and the selected chip.
    static let inset: CGFloat = 3

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, label in
                let active = i == selectedIndex
                Button { onSelect?(i) } label: {
                    Text(label)
                        .font(.system(size: FlareSizes.fontSizeLg, weight: active ? .semibold : .medium))
                        .foregroundColor(active ? accent ?? colors.primaryText : colors.textSecondary)
                        // §4.7: the rail is 48 high (the touch target).
                        .frame(maxWidth: .infinity, minHeight: FlareSizes.touchTarget - 2 * Self.inset)
                        .background(
                            RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
                                .fill(active ? colors.bgPrimary : Color.clear)
                                .shadow(color: active ? Color.black.opacity(0.12) : .clear, radius: 4, y: 1)
                        )
                        // The rail's inset is part of the label, so the whole rail height takes the tap.
                        .padding(.vertical, Self.inset)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, Self.inset)
        .background(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).fill(colors.bgSecondary))
        .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).stroke(colors.borderPrimary, lineWidth: 1))
        // A tab list: each segment its own control, the chosen one selected.
        .accessibilityElement(children: .contain)
        .animation(.easeOut(duration: 0.15), value: selectedIndex)
    }
}

/// Screen-level large-title header — the quiet top bar for a tab surface
/// (inbox / directory / me). Spec: Layout/ScreenHeader. Distinct from ChatHeaderView.
public struct ScreenHeaderView<Leading: View, Actions: View>: View {
    private let title: String
    private let statusText: String?
    private let leading: Leading
    private let actions: Actions
    @Environment(\.flareCompactOverlays) private var compact
    @ScaledMetric(relativeTo: .caption) private var statusSize = FlareSizes.fontSizeSm
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    /// - Parameters:
    ///   - statusText: A short secondary label before the actions on phones, beside the title on wider screens.
    ///   - leading: What the screen is reached through — back, a profile avatar, a picker — before
    ///     the title. An omitted one takes no room.
    ///   - actions: Trailing controls. Declared last so a bare trailing closure still means actions.
    public init(title: String, statusText: String? = nil,
                @ViewBuilder leading: () -> Leading = { EmptyView() },
                @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title; self.statusText = statusText
        self.leading = leading(); self.actions = actions()
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        HStack(spacing: FlareSizes.spacingMd) {
            leading
            Text(title).font(.system(size: FlareSizes.fontSize5xl, weight: .bold)).foregroundColor(colors.textPrimary)
                .lineLimit(1)
            if !compact, let statusText { status(statusText, colors) }
            Spacer(minLength: 0)
            if compact, let statusText { status(statusText, colors) }
            actions
        }
        .environment(\.flareHeaderIcons, true)
        .padding(.horizontal, FlareSizes.spacingMd)
        .padding(.vertical, FlareSizes.spacingSm)
        // Same height as `FlareScreen`'s own header row — `FlareSizes.screenHeaderHeight`
        // is what anything floating over a page uses to clear it.
        .frame(maxWidth: .infinity, minHeight: FlareSizes.screenHeaderHeight)
        .background(colors.bgPrimary)
    }

    private func status(_ text: String, _ colors: FlareColors) -> some View {
        Text(text).font(.system(size: statusSize)).foregroundColor(colors.textSecondary).lineLimit(1)
    }
}

/// Visual tone for `EmptyStateView`.
/// - `normal`: the default look (tertiary icon/spinner, primary title).
/// - `error`: surfaces a failure — the default icon (and loading spinner) and the title use the
///   danger/error color. A caller-provided custom `systemImage` is still rendered but recolored to
///   the error tint; the description stays tertiary but wraps long raw error strings.
public enum EmptyStateTone { case normal, error }

/// Empty-state placeholder. Spec: General/EmptyState (`EmptyStateView`).
///
/// Optional rich variants (all backward-compatible):
/// - `loading`: render a brand spinner in place of the icon (title/description/action still show).
/// - `onTap`: make the WHOLE placeholder tappable (distinct from the action button — the action
///   button consumes its own taps so it doesn't double-fire).
/// - `tone`: `.normal` (default) or `.error` (danger-colored icon/spinner + title, long-error wrap).
public struct EmptyStateView: View {
    private let title: String
    private let description: String?
    private let actionText: String?
    /// Semantic kit icon name (``flareIconNames``); an unknown name draws the registry's fallback glyph.
    private let icon: String
    private let loading: Bool
    private let tone: EmptyStateTone
    private let onAction: (() -> Void)?
    private let onTap: (() -> Void)?
    /// Host controls under the text — what to do about the screen being empty. The kit owns the row
    /// (centred, one gap); the host owns the controls. `actionText` stays the one-button shorthand.
    private let actions: AnyView?
    /// The in-block empty state (R8): icon 32, title 14/600, description 13, less padding.
    private let compact: Bool
    /// Opt in only for a newly presented state that needs the reader's attention.
    private let focusTitleOnAppear: Bool
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(title: String, description: String? = nil, actionText: String? = nil,
                icon: String = "folder", loading: Bool = false,
                tone: EmptyStateTone = .normal,
                actions: AnyView? = nil,
                compact: Bool = false,
                focusTitleOnAppear: Bool = false,
                onAction: (() -> Void)? = nil, onTap: (() -> Void)? = nil) {
        self.title = title; self.description = description; self.actionText = actionText
        self.icon = icon; self.loading = loading; self.tone = tone; self.actions = actions
        self.compact = compact
        self.focusTitleOnAppear = focusTitleOnAppear
        self.onAction = onAction; self.onTap = onTap
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let isError = tone == .error
        let accent = isError ? colors.error : colors.textTertiary
        VStack(spacing: FlareSizes.spacingSm) {
            if loading {
                ProgressView().controlSize(.large)
                    .tint(isError ? colors.errorText : colors.primaryText).frame(height: FlareSizes.componentEmptyStateIconSize)
            } else {
                Image(systemName: flareIconSymbol(icon)).font(.system(size: compact ? FlareSizes.iconSizeXl : FlareSizes.componentEmptyStateIconSize)).foregroundColor(accent)
                    .accessibilityHidden(true)
            }
            Text(title).font(compact ? .system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold)
                                     : .system(size: FlareSizes.fontSize2xl))
                // The title keeps the body color; only the icon carries the error tone (as in Vue).
                .foregroundColor(colors.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(focusTitleOnAppear ? .isHeader : [])
                .accessibilityFocused($titleFocused)
                .onAppear { if focusTitleOnAppear { titleFocused = true } }
            if let description {
                Text(description).font(.system(size: FlareSizes.fontSizeMd))
                    .foregroundColor(colors.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionText {
                // Outlined primary action (Android / Flutter parity), not the platform bordered style.
                Button { onAction?() } label: {
                    Text(actionText)
                        .font(.system(size: FlareSizes.fontSizeLg, weight: .medium))
                        .foregroundColor(colors.primaryText)
                        .padding(.horizontal, 18)
                        .frame(height: 36)
                        .overlay(RoundedRectangle(cornerRadius: FlareSizes.radiusLg).stroke(colors.primary, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.top, FlareSizes.spacingSm)
            }
            if let actions {
                HStack(spacing: FlareSizes.spacingSm) { actions }
                    .padding(.top, FlareSizes.spacingSm)
            }
        }
        .padding(compact ? FlareSizes.spacingLg : FlareSizes.spacing2xl)
        .contentShape(Rectangle())
        .modifier(TapPlaceholderModifier(onTap: onTap))
    }
}

/// Applies a whole-placeholder tap gesture only when `onTap` is provided, leaving the
/// default (non-interactive) placeholder untouched otherwise.
private struct TapPlaceholderModifier: ViewModifier {
    let onTap: (() -> Void)?
    func body(content: Content) -> some View {
        if let onTap {
            content.onTapGesture { onTap() }
        } else {
            content
        }
    }
}
