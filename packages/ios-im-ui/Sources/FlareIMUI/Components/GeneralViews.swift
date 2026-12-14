import SwiftUI
#if os(iOS)
import UIKit
#endif

/// General text input. Spec: General/Input (`InputView`).
public struct InputView: View {
    @Binding private var text: String
    private let placeholder: String
    private let multiline: Bool
    private var lineRange = 1...6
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
    private let onBlur: (() -> Void)?
    private let focusRequest: Int
    private let suffix: ButtonView?
    private var scan: (() -> Void)?
    @ScaledMetric(relativeTo: .body) private var fieldSize: CGFloat = FlareSizes.fontSizeLg
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings
    @Environment(\.flareFieldError) private var fieldError
    @Environment(\.flareAuthLayout) private var layout
    @Environment(\.flareAuthField) private var authField
    @Environment(\.flareAuthScroll) private var scroll
    @FocusState private var focused: Bool
    @State private var revealed = false

    public init(text: Binding<String>, placeholder: String = "", multiline: Bool = false,
                maxLength: Int? = nil, disabled: Bool = false, clearable: Bool = false,
                secure: Bool = false, numeric: Bool = false, revealable: Bool = false,
                monospace: Bool = false, size: FlareControlSize = .md,
                focusRequest: Int = 0, suffix: ButtonView? = nil, onBlur: (() -> Void)? = nil,
                onSubmit: (() -> Void)? = nil) {
        self.focusRequest = focusRequest
        self._text = text
        self.placeholder = placeholder
        self.multiline = multiline
        self.size = size
        self.maxLength = maxLength
        self.disabled = disabled
        self.clearable = clearable
        self.secure = secure
        self.numeric = numeric
        self.revealable = revealable
        self.monospace = monospace
        self.suffix = suffix
        self.onBlur = onBlur
        self.onSubmit = onSubmit
    }

    func multilineLines(_ range: ClosedRange<Int>) -> Self {
        var field = self
        field.lineRange = range
        return field
    }

    func inviteScan(_ action: (() -> Void)?) -> Self {
        var field = self
        field.scan = action
        return field
    }

    private var minimumHeight: CGFloat {
        if layout.active { return FlareAuthLayout.controlHeight }
        #if os(iOS)
        return max(size.height, FlareSizes.touchTargetMin)
        #else
        return size.height
        #endif
    }

    private var colors: FlareColors { FlareColors.of(scheme, brand: flareBrandTheme) }
    private var auth: Bool { layout.active }
    private var stacked: Bool { auth && layout.stackAction && suffix != nil }
    private var showEye: Bool { secure && revealable && !multiline && (!disabled || auth) }
    private var showClear: Bool { clearable && !text.isEmpty && !disabled && !secure }
    private var hasTrailing: Bool { scan != nil || showEye || showClear || (suffix != nil && !stacked) }

    private var outline: Color {
        if fieldError != nil { return auth ? colors.errorText : colors.error }
        if focused { return colors.borderSelected }
        return auth ? colors.authOutline : colors.borderPrimary
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: auth ? FlareSizes.radiusCard : FlareSizes.radiusLg)
        VStack(alignment: .trailing, spacing: FlareSizes.spacingXs) {
            VStack(spacing: 0) {
                row
                if stacked {
                    colors.authOutline.frame(height: 1)
                    trailingAction
                }
            }
            .disabled(disabled)
            .background(shape.fill(auth ? colors.bgPrimary : colors.bgSecondary))
            .overlay {
                Group {
                    if auth {
                        shape.strokeBorder(outline, lineWidth: focused ? 2 : 1)
                    } else {
                        shape.stroke(outline, lineWidth: 1)
                    }
                }
                .allowsHitTesting(false)
            }
            .flareFocusHalo(!auth && focused, cornerRadius: FlareSizes.radiusLg, color: colors.focusRing)
            .animation(FlareMotion.fastAnimation, value: focused)
            .onChange(of: text) { newValue in
                if let m = maxLength, newValue.count > m { text = String(newValue.prefix(m)) }
            }
            .task(id: focusRequest) {
                guard focusRequest > 0 else { return }
                // A newly mounted password editor needs its window before it can take focus.
                await Task.yield()
                guard !Task.isCancelled, !disabled else { return }
                focused = true
            }
            .onChange(of: focused) { active in
                if active { revealField() } else if !disabled { onBlur?() }
            }
            .onChange(of: layout.size.height) { _ in if focused { revealField() } }
            .onChange(of: fieldError) { _ in if focused { revealField() } }
            if let m = maxLength {
                Text("\(text.count)/\(m)")
                    .font(.system(size: FlareSizes.fontSizeXs))
                    .foregroundColor(text.count >= m ? colors.errorText : colors.textTertiary)
            }
        }
    }

    private func revealField() {
        guard let authField else { return }
        // Scroll the labelled group, including its feedback, into the keyboard-safe viewport.
        scroll?.scrollTo(authField.id)
    }

    private var row: some View {
        let inset = auth ? FlareSizes.spacing2md + 1 : FlareSizes.spacingMd
        return HStack(spacing: auth ? 0 : nil) {
            ZStack(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.system(size: auth ? FlareSizes.fontSize2xl * layout.scale : fieldSize))
                        .foregroundColor(auth ? colors.textSecondary : colors.textTertiary)
                        .lineLimit(auth ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                        .allowsHitTesting(false)
                        .accessibilityHidden(auth)
                }
                if let authField {
                    editor.accessibilityLabel(authField.label)
                } else {
                    editor
                }
            }
            .padding(.vertical, auth ? FlareSizes.spacingSm : 0)
            if showClear { icon("xmark.circle", label: strings.clear) { text = "" } }
            if showEye {
                icon(flareIconSymbol(revealed ? "eye-off" : "eye"),
                     label: revealed ? strings.inputHide : strings.inputReveal) {
                    let refocus = focused
                    revealed.toggle()
                    if refocus { Task { @MainActor in await Task.yield(); focused = true } }
                }
                .accessibilityAddTraits(revealed ? .isSelected : [])
            }
            if let scan { icon(flareIconSymbol("scan"), label: strings.inviteCodeScan, action: scan) }
            if !stacked { trailingAction }
        }
        .textFieldStyle(.plain)
        .padding(.leading, inset)
        .padding(.trailing, auth && hasTrailing ? 1 : inset)
        .padding(.vertical, auth ? 0 : FlareSizes.spacingSm)
        .frame(minHeight: minimumHeight)
    }

    private var editor: some View {
        Group {
            if secure && !revealed {
                SecureField("", text: $text)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()
                    .onSubmit { onSubmit?() }
            } else if multiline {
                TextField("", text: $text, axis: .vertical).lineLimit(lineRange)
            } else {
                TextField("", text: $text)
                    .onSubmit { onSubmit?() }
            }
        }
        #if os(iOS)
        .keyboardType(numeric ? .numberPad : .default)
        #endif
        .focused($focused)
        .font(.system(size: auth ? FlareAuthLayout.inputSize * layout.scale : fieldSize,
                      design: monospace ? .monospaced : .default))
        .foregroundColor(colors.textPrimary)
        .accessibilityHint(fieldError ?? authField?.hint ?? "")
        .privacySensitive(secure)
        .frame(minWidth: auth ? 0 : nil, maxWidth: auth ? .infinity : nil)
    }

    @ViewBuilder private var trailingAction: some View {
        if let suffix {
            suffix.environment(\.flareAuthInputAction, true)
                .fixedSize(horizontal: !stacked, vertical: true)
        }
    }

    @ViewBuilder private func icon(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        let side = auth ? FlareSizes.touchTarget : FlareSizes.touchTargetMin
        let button = Button(action: action) {
            if auth {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .frame(width: FlareSizes.iconSizeMd, height: FlareSizes.iconSizeMd)
                    .foregroundColor(colors.textSecondary)
                    .frame(minWidth: side, minHeight: side)
                    .contentShape(Rectangle())
            } else {
                Image(systemName: symbol)
                    .foregroundColor(colors.textTertiary)
                    .flareTouchTarget()
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        if auth {
            button
        } else {
            button.flareCompactLayout(height: fieldSize)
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
    @ScaledMetric(relativeTo: .caption) private var statusSize = FlareSizes.fontSizeMd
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
            Text(title).font(compact ? FlareTextRoles.screenTitleMobile.font : FlareTextRoles.screenTitle.font)
                .tracking(compact ? 0.24 : 0).foregroundColor(colors.textPrimary)
                .lineLimit(1)
            if !compact, let statusText { status(statusText, colors) }
            Spacer(minLength: 0)
            if compact, let statusText { status(statusText, colors) }
            actions
        }
        .environment(\.flareHeaderIcons, true)
        .padding(.leading, compact ? 19 : 18)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, minHeight: compact ? FlareSizes.headerHeightMobile : FlareSizes.headerHeight)
        .background(colors.bgPrimary)
    }

    private func status(_ text: String, _ colors: FlareColors) -> some View {
        HStack(spacing: FlareSizes.spacing2xs) {
            FlareSyncRing(size: 14)
            Text(text).font(.system(size: statusSize)).foregroundColor(colors.textSecondary).lineLimit(1)
        }
    }
}

/// Primary and failure states use the same layout with distinct icon tones.
public enum EmptyStateTone { case normal, brand, error }

/// Empty-state placeholder. An action takes its own taps independently of the placeholder.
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
        let accent = isError ? colors.error : compact && tone == .normal ? colors.textTertiary : colors.primary
        VStack(spacing: FlareSizes.spacingSm) {
            if loading {
                ProgressView().controlSize(.large)
                    .tint(isError ? colors.errorText : colors.primaryText).frame(height: FlareSizes.componentEmptyStateIconSize)
            } else {
                Image(systemName: flareIconSymbol(icon)).font(.system(size: compact ? FlareSizes.iconSizeXl : FlareSizes.componentEmptyStateIconSize)).foregroundColor(accent)
                    .accessibilityHidden(true)
            }
            Text(title).font(compact ? .system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold)
                                     : .system(size: FlareTextRoles.stateTitle.fontSize * textScale, weight: .bold))
                // The title keeps the body color; only the icon carries the error tone (as in Vue).
                .foregroundColor(colors.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(focusTitleOnAppear ? .isHeader : [])
                .accessibilityFocused($titleFocused)
                .onAppear { if focusTitleOnAppear { titleFocused = true } }
            if let description {
                Text(description).font(.system(size: (compact ? FlareSizes.fontSizeMd : FlareSizes.fontSizeLg) * textScale))
                    .lineSpacing(compact ? 0 : 6 * textScale)
                    .foregroundColor(colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionText {
                Group {
                    if tone == .brand {
                        ButtonView(emptyStateAction: actionText, action: onAction)
                    } else {
                        ButtonView(label: actionText, variant: .ghost, action: onAction)
                    }
                }
                .padding(.top, FlareSizes.spacingSm)
            }
            if let actions {
                HStack(spacing: FlareSizes.spacingSm) { actions }
                    .padding(.top, FlareSizes.spacingSm)
            }
        }
        .padding(.horizontal, compact ? FlareSizes.spacingLg : 20)
        .padding(.vertical, compact ? FlareSizes.spacingLg : tone == .brand ? 56 : FlareSizes.spacing2xl)
        .frame(maxWidth: compact ? nil : 420)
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
