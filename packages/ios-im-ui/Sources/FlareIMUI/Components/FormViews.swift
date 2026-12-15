import SwiftUI

// MARK: - Size helpers

extension FlareControlSize {
    /// Visual height, independent of the minimum touch target.
    var height: CGFloat { self == .sm ? FlareSizes.controlHeightSm : self == .md ? FlareSizes.controlHeightMd : FlareSizes.controlHeightLg }
    /// Square (icon-button) side. 30 / 38 / 46.
    var square: CGFloat { self == .sm ? FlareSizes.componentIconButtonSideSm : self == .md ? FlareSizes.componentIconButtonSideMd : FlareSizes.componentIconButtonSideLg }
    /// Horizontal padding for text buttons. 12 / 18 / 24.
    var hPadding: CGFloat { self == .sm ? FlareSizes.controlPadXSm : self == .md ? FlareSizes.controlPadXMd : FlareSizes.controlPadXLg }
    /// Horizontal padding for picker and textarea fields.
    var fieldPadding: CGFloat {
        switch self {
        case .sm: return FlareSizes.spacing2sm
        case .md: return FlareSizes.spacingMd
        case .lg: return FlareSizes.spacing2md
        }
    }
    /// Label font size. 13 / 14 / 15.
    var font: CGFloat { self == .sm ? FlareSizes.fontSizeMd : self == .md ? FlareSizes.fontSizeLg : FlareSizes.fontSizeXl }
    /// Icon-button glyph size. 16 / 19 / 22.
    var glyph: CGFloat { self == .sm ? FlareSizes.componentIconButtonGlyphSm : self == .md ? FlareSizes.componentIconButtonGlyphMd : FlareSizes.componentIconButtonGlyphLg }
}

/// General-purpose button. Spec: Form/Button (`ButtonView`).
/// Five variants (`primary` brand fill, `secondary` outline, `ghost` tinted outline,
/// `danger` error fill, `text` link), three sizes, plus loading / disabled / block / icon.
public enum FlareButtonAppearance: Sendable { case standard, text, pageAction }

public struct ButtonView: View {
    private let label: String?
    private let appearance: FlareButtonAppearance
    private let variant: FlareButtonVariant
    private let size: FlareControlSize
    private let loading: Bool
    private let disabled: Bool
    private let block: Bool
    private let maintainTouchTarget: Bool
    private var emptyStateAction = false
    /// Semantic kit icon name (``flareIconNames``) before the label; nil draws none.
    private let icon: String?
    private let action: (() -> Void)?
    @FocusState private var focused: Bool
    @Environment(\.colorSchemeContrast) private var contrast
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme

    public init(label: String? = nil, variant: FlareButtonVariant = .primary,
                size: FlareControlSize = .md, loading: Bool = false, disabled: Bool = false,
                block: Bool = false, icon: String? = nil, appearance: FlareButtonAppearance = .standard,
                maintainTouchTarget: Bool = false, action: (() -> Void)? = nil) {
        self.appearance = appearance; self.label = label; self.variant = variant; self.size = size; self.loading = loading
        self.disabled = disabled; self.block = block; self.icon = icon; self.action = action
        self.maintainTouchTarget = maintainTouchTarget
    }

    init(emptyStateAction label: String, action: (() -> Void)?) {
        self.init(label: label, size: .lg, action: action)
        emptyStateAction = true
    }

    @Environment(\.flareCompactOverlays) private var phone
    @Environment(\.flareHeaderIcons) private var inHeader
    @Environment(\.flareControlMetrics) private var controls
    @Environment(\.flareAuthLayout) private var layout
    @Environment(\.flareAuthInputAction) private var inputAction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var authSubmit: Bool { layout.active && block && variant == .primary && appearance == .standard }
    private var inactiveSubmit: Bool { authSubmit && !loading && (disabled || action == nil) }
    private var headerLink: Bool { inHeader && appearance == .text }

    private var minimumWidth: CGFloat? {
        if emptyStateAction { return FlareSizes.componentActionMinWidth }
        if headerLink { return phone ? 76 : 50 }
        return appearance == .text ? FlareSizes.touchTarget : nil
    }

    private var labelSize: CGFloat {
        if authSubmit { return FlareAuthLayout.inputSize }
        if layout.active && appearance == .text { return inputAction ? FlareSizes.fontSizeLg : FlareSizes.fontSizeXl }
        switch appearance {
        case .pageAction: return phone ? FlareTextRoles.listRowMobile.fontSize : FlareTextRoles.listRow.fontSize
        case .text: return FlareTextRoles.listRow.fontSize
        case .standard: return size == .lg ? FlareTextRoles.listRowMobile.fontSize : size.font
        }
    }

    private var height: CGFloat {
        if inHeader && controls.phone { return FlareSizes.touchTarget }
        if authSubmit { return FlareAuthLayout.controlHeight }
        if headerLink || appearance == .pageAction { return phone ? FlareSizes.controlHeightLg : FlareSizes.controlHeightMd }
        return size.height
    }

    private var horizontalInset: CGFloat {
        if layout.active && appearance == .text { return inputAction ? FlareSizes.spacingMd : FlareSizes.spacingXs }
        if authSubmit { return FlareSizes.spacingMd }
        if appearance == .text { return 0 }
        if appearance == .pageAction { return phone ? 28 : FlareSizes.spacingLg }
        return size == .lg ? 28 : size.hPadding
    }

    private func fill(_ colors: FlareColors) -> Color {
        if inactiveSubmit { return colors.authDisabled }
        if appearance == .text {
            return focused && !disabled && !loading && action != nil ? fg(colors).opacity(0.1) : .clear
        }
        switch variant {
        case .primary: return colors.primary
        case .danger: return colors.error
        case .secondary: return colors.bgSecondary
        case .ghost, .text, .quiet: return .clear
        }
    }

    /// The fill under a pointer or a press (§7): primary takes `primaryHover` / `primaryActive` (a red packet key's
    /// tint maps them to `redPacketEndHover` / `redPacketEndActive`), danger `errorHover` / `errorActive`, the quiet
    /// variants `bgHover`, a text key a faint wash of its ink.
    static func feedbackFill(variant: FlareButtonVariant, appearance: FlareButtonAppearance, pressed: Bool,
                             base: Color, ink: Color, colors: FlareColors) -> Color {
        if appearance == .text { return ink.opacity(FlareOpacity.tintWeak) }
        switch variant {
        case .primary: return pressed ? colors.primaryActive : colors.primaryHover
        case .danger: return pressed ? colors.errorActive : colors.errorHover
        case .secondary, .ghost, .text, .quiet: return colors.bgHover
        }
    }

    private func stroke(_ colors: FlareColors) -> Color {
        if appearance == .text {
            return focused && contrast == .increased ? fg(colors) : .clear
        }
        switch variant {
        case .secondary: return colors.borderPrimary
        case .ghost: return colors.primary.opacity(0.4)
        default: return .clear
        }
    }

    private func fg(_ colors: FlareColors) -> Color {
        if inactiveSubmit { return colors.authOnDisabled }
        if appearance == .text {
            switch variant {
            case .primary, .text, .ghost: return colors.primaryText
            case .danger: return colors.errorText
            default: return colors.textSecondary
            }
        }
        // ghost / text 的**文字**要取 primaryText 而不是 primary。两者是一对的两半:
        // 浅色下同为 #7047D6 所以看不出来,暗色下 primary 不变(在 #20232B 上 2.66:1,
        // AA 正文要 4.5)而 primaryText 提亮成 #A78BFA(5.77:1)。描边仍用 primary —— 描边是填充。
        switch variant {
        case .primary, .danger: return .white
        case .secondary: return colors.textPrimary
        case .ghost, .text: return colors.primaryText
        case .quiet: return colors.textSecondary
        }
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let standard = !emptyStateAction && !headerLink && appearance != .pageAction
        let standardShape = standard
            ? RoundedRectangle(cornerRadius: FlareSizes.radiusLg)
            : RoundedRectangle(cornerRadius: FlareSizes.radiusMd)
        let shape = authSubmit ? RoundedRectangle(cornerRadius: FlareSizes.radiusCard) : standardShape
        let solid = appearance != .text && (variant == .primary || variant == .danger)
        Button { action?() } label: {
            HStack(spacing: headerLink ? (phone ? FlareSizes.spacing2xs : 0) : FlareSizes.spacingSm) {
                if loading {
                    if !reduceMotion {
                        ProgressView().controlSize(.small).tint(solid ? .white : colors.primaryText)
                            .accessibilityHidden(true)
                    }
                } else if let icon {
                    let glyph = appearance == .pageAction ? FlareSizes.iconSizeSm : FlareSizes.iconSizeMd
                    FlareIconImage(name: icon, size: inHeader && controls.phone ? controls.glyph : glyph)
                        .frame(width: headerLink ? controls.glyph : nil, height: headerLink ? controls.glyph : nil)
                }
                if let label {
                    Text(label).font(.system(size: labelSize * (layout.active ? layout.scale : textScale),
                                             weight: layout.active ? .semibold : .medium))
                        .underline(false)
                }
            }
            .foregroundColor(fg(colors))
            .frame(maxWidth: block ? .infinity : nil)
            .padding(.vertical, authSubmit ? 11 : emptyStateAction || headerLink ? 0 : FlareSizes.spacing2xs)
            .frame(minHeight: height)
            .padding(.horizontal, horizontalInset)
            .frame(minWidth: minimumWidth,
                   minHeight: appearance == .text && !headerLink ? FlareSizes.touchTarget : nil)
            .background(FlareButtonFill(
                shape: shape, base: fill(colors),
                hover: Self.feedbackFill(variant: variant, appearance: appearance, pressed: false, base: fill(colors),
                                         ink: fg(colors), colors: colors),
                pressed: Self.feedbackFill(variant: variant, appearance: appearance, pressed: true, base: fill(colors),
                                           ink: fg(colors), colors: colors)))
            .overlay(shape.stroke(stroke(colors), lineWidth: 1))
            .frame(minWidth: maintainTouchTarget ? FlareSizes.touchTarget : nil,
                   minHeight: maintainTouchTarget ? FlareSizes.touchTarget : nil)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlareButtonFeedbackStyle(preserveDisabledColors: authSubmit))
        .focused($focused)
        .disabled(disabled || loading || action == nil)
        .onChange(of: loading) { busy in
            if layout.active, busy, let label { flareAnnounce(label) }
        }
    }
}

/// Icon-only button. Spec: Form/IconButton (`IconButtonView`).
public enum IconButtonVariant: Sendable { case plain, tinted, solid }

private struct FlareHeaderIconScopeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var flareHeaderIcons: Bool {
        get { self[FlareHeaderIconScopeKey.self] }
        set { self[FlareHeaderIconScopeKey.self] = newValue }
    }
}

/// Label for a header menu that supplies its own button and accessibility name.
public struct FlareHeaderIconLabel: View {
    private let icon: String
    private var menu = false
    @Environment(\.flareControlMetrics) private var controls
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    public init(_ icon: String) { self.icon = icon }

    init(menuIcon: String) {
        icon = menuIcon
        menu = true
    }

    public var body: some View {
        let metrics = menu ? FlareControlMetrics(phone: false, compact: controls.compact) : controls
        let target = metrics.headerKey
        FlareIconImage(name: icon, size: metrics.glyph, weight: .medium)
            .foregroundColor(FlareColors.of(scheme, brand: brand).textPrimary)
            .frame(width: target.width, height: target.height)
            .contentShape(RoundedRectangle(cornerRadius: FlareSizes.radiusMd))
    }
}

public struct IconButtonView: View {
    /// Semantic kit icon name (``flareIconNames``); an unknown name draws the registry's fallback glyph.
    private let icon: String
    private let accessibilityLabel: String
    private let size: FlareControlSize
    private let variant: IconButtonVariant
    private let square: Bool
    private let disabled: Bool
    private let active: Bool
    private let tint: Color?
    private let background: Color?
    private let customSize: CGFloat?
    private var composerKey = false
    private let action: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareHeaderIcons) private var headerIcons
    @Environment(\.flareControlMetrics) private var controls

    public init(icon: String, accessibilityLabel: String, size: FlareControlSize = .md,
                variant: IconButtonVariant = .plain, square: Bool = false, disabled: Bool = false,
                active: Bool = false, tint: Color? = nil, background: Color? = nil,
                customSize: CGFloat? = nil, action: (() -> Void)? = nil) {
        self.icon = icon; self.accessibilityLabel = accessibilityLabel; self.size = size
        self.variant = variant; self.square = square; self.disabled = disabled; self.active = active
        self.tint = tint; self.background = background; self.customSize = customSize
        self.action = action
    }

    func asComposerKey() -> Self {
        var button = self
        button.composerKey = true
        return button
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let baseSide = customSize ?? size.square
        let target = controls.headerKey
        let bg: Color = background ?? (active ? colors.bgSelected
            : variant == .solid ? colors.primary
            : variant == .tinted ? colors.bgSecondary
            : .clear)
        let fg: Color = tint ?? (variant == .solid ? .white
            : active ? colors.primaryText
            : colors.textSecondary)
        let baseGlyph = customSize.map { (($0 * 0.46).rounded()) } ?? size.glyph
        let iconSize = max(baseGlyph, controls.compact ? FlareSizes.iconSizeMd : 0)
        // §12.10: hover and press change the ground (solid: primaryHover / primaryActive; others bgHover); a host's
        // own `background` keeps its colour and only scales.
        let hover: Color = background ?? (active ? colors.bgSelected : variant == .solid ? colors.primaryHover : colors.bgHover)
        let pressed: Color = background ?? (active ? colors.bgSelected : variant == .solid ? colors.primaryActive : colors.bgHover)
        Button { action?() } label: {
            if headerIcons {
                FlareHeaderIconLabel(icon)
            } else {
                FlareIconImage(name: icon, size: composerKey ? controls.glyph : iconSize, weight: .medium)
                    .foregroundColor(fg)
                    .frame(width: baseSide, height: baseSide)
                    .flareTouchTarget()
            }
        }
        .buttonStyle(FlarePressStyle(fill: bg, pressed: pressed, size: headerIcons ? nil : baseSide, hover: hover, shape: shape))
        .flareCompactLayout(width: headerIcons ? target.width : baseSide, height: headerIcons ? target.height : baseSide)
        .disabled(disabled || action == nil)
        .accessibilityLabel(accessibilityLabel)
        // `active` is the selected look, so it is also the selected state.
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var shape: AnyShape {
        square || headerIcons ? AnyShape(RoundedRectangle(cornerRadius: FlareSizes.radiusMd)) : AnyShape(Circle())
    }
}

/// Labelled form field wrapper. Spec: Form/FormField (`FormFieldView`).
/// Label (with optional required asterisk) + arbitrary control + hint / error footer.
public struct FormFieldView<Content: View>: View {
    private let label: String?
    private let required: Bool
    private let hint: String?
    private let error: String?
    private let counter: String?
    private let content: Content
    @ScaledMetric(relativeTo: .caption) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.flareStrings) private var strings

    @Environment(\.flareAuthLayout) private var layout
    @State private var fieldID = UUID()

    /// - Parameter counter: R6: the "n/max" counter, under the control at the trailing end.
    public init(label: String? = nil, required: Bool = false, hint: String? = nil,
                error: String? = nil, counter: String? = nil, @ViewBuilder content: () -> Content) {
        self.label = label; self.required = required; self.hint = hint; self.error = error; self.counter = counter
        self.content = content()
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let caption = Font.system(size: layout.active ? FlareSizes.fontSizeLg * layout.scale : FlareTextRoles.caption.fontSize * textScale)
        VStack(alignment: .leading, spacing: layout.active ? layout.labelGap : FlareSizes.spacing2xs) {
            if let label { fieldLabel(label, colors: colors) }
            content
                .environment(\.flareFieldError, error)
                .environment(\.flareAuthField, authField)
            if error != nil || hint != nil || counter != nil {
                HStack(alignment: .firstTextBaseline, spacing: FlareSizes.spacingSm) {
                    if let error {
                        HStack(alignment: .firstTextBaseline, spacing: FlareSizes.spacingXs) {
                            FlareIconImage(name: "error", size: FlareSizes.iconSizeSm).accessibilityHidden(true)
                            Text(error).font(caption).fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundColor(colors.errorText)
                    } else if let hint {
                        Text(hint).font(caption).foregroundColor(colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if let counter {
                        Text(counter).font(caption.monospacedDigit()).foregroundColor(colors.textSecondary)
                    }
                }
            }
        }
        .id(fieldID)
        .onChange(of: error) { message in
            if layout.active, let message { flareAnnounce(message) }
        }
    }

    private var authField: FlareAuthField? {
        guard layout.active, let label else { return nil }
        let qualifier = required ? strings.pluginFormRequired : strings.inviteCodeOptional
        return FlareAuthField(id: fieldID, label: "\(label), \(qualifier)", hint: hint)
    }

    @ViewBuilder private func fieldLabel(_ label: String, colors: FlareColors) -> some View {
        if layout.active {
            let size = FlareSizes.fontSizeXl * layout.scale
            HStack(spacing: 9) {
                Text(label).font(.system(size: size, weight: .semibold))
                    .foregroundColor(colors.textPrimary)
                if !required {
                    Text(strings.inviteCodeOptional)
                        .font(.system(size: FlareSizes.fontSizeLg * layout.scale))
                        .foregroundColor(colors.textSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: size * 1.45)
            .accessibilityHidden(true)
        } else {
            HStack(spacing: FlareSizes.spacing3xs) {
                Text(label).foregroundColor(colors.textPrimary)
                if required { Text("*").foregroundColor(colors.errorText) }
            }
            .font(.system(size: FlareSizes.fontSizeMd * textScale, weight: .medium))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(required ? "\(label), \(strings.pluginFormRequired)" : label)
        }
    }
}

private struct FlareFieldErrorKey: EnvironmentKey { static let defaultValue: String? = nil }

extension View {
    /// The kit focus ring: `component.focusRingWidth` of `color.border.selected` (§12.22), `component.focusRingOffset` outside the
    /// control's edge of `cornerRadius`; decoration only.
    func flareFocusRing(_ shown: Bool, cornerRadius: CGFloat, color: Color) -> some View {
        overlay(RoundedRectangle(cornerRadius: cornerRadius + FlareSizes.componentFocusRingOffset)
            .stroke(color, lineWidth: FlareSizes.componentFocusRingWidth)
            .padding(-FlareSizes.componentFocusRingOffset)
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(false))
    }

    /// §12.22: an input's focus halo — `width` of `color.focusRing` just outside its edge (Vue `box-shadow: 0 0 0
    /// <width>px`), kept in error; decoration only, the 1px `border.selected` edge carries the contrast.
    func flareFocusHalo(_ shown: Bool, cornerRadius: CGFloat, color: Color,
                        width: CGFloat = FlareSizes.componentFocusRingWidth) -> some View {
        overlay(RoundedRectangle(cornerRadius: cornerRadius + width / 2)
            .stroke(color, lineWidth: width)
            .padding(-width / 2)
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(false))
    }
}

extension EnvironmentValues {
    /// R6: the error of the field around a control — it draws the error outline and reads the text as its hint.
    var flareFieldError: String? {
        get { self[FlareFieldErrorKey.self] }
        set { self[FlareFieldErrorKey.self] = newValue }
    }
}

/// Custom on/off switch. Spec: Form/Switch (`SwitchView`).
public struct SwitchView: View {
    @Binding private var isOn: Bool
    private let disabled: Bool
    private let size: FlareControlSize

    public init(isOn: Binding<Bool>, disabled: Bool = false, size: FlareControlSize = .md) {
        self._isOn = isOn; self.disabled = disabled; self.size = size
    }

    public var body: some View {
        Toggle(isOn: $isOn) { EmptyView() }
            .toggleStyle(FlareSwitchStyle(size: size, fillsRow: false))
            .disabled(disabled)
            .opacity(disabled ? FlareOpacity.disabled : 1)
    }
}

/// The native Toggle owns state and accessibility. Its style draws the same track in both contexts.
struct FlareSwitchStyle: ToggleStyle {
    let size: FlareControlSize
    let fillsRow: Bool
    var inset: CGFloat = 0
    var rowHeight: CGFloat = FlareSizes.touchTarget

    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let geometry: (width: CGFloat, height: CGFloat, thumb: CGFloat)
        switch size {
        case .sm: geometry = (FlareSizes.componentSwitchWidthSm, FlareSizes.componentSwitchHeightSm, FlareSizes.componentSwitchThumbSm)
        case .md: geometry = (FlareSizes.componentSwitchWidthMd, FlareSizes.componentSwitchHeightMd, FlareSizes.componentSwitchThumbMd)
        case .lg: geometry = (FlareSizes.componentSwitchWidthLg, FlareSizes.componentSwitchHeightLg, FlareSizes.componentSwitchThumbLg)
        }

        return Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 0) {
                if fillsRow {
                    configuration.label
                    Spacer(minLength: FlareSizes.spacingSm)
                }
                Capsule()
                    .fill(configuration.isOn ? colors.primary : colors.borderHover)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: geometry.thumb, height: geometry.thumb)
                            .shadow(color: Color.black.opacity(0.28), radius: 3, y: 1)
                            .padding(.horizontal, (geometry.height - geometry.thumb) / 2)
                    }
                    .frame(width: geometry.width, height: geometry.height)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: configuration.isOn)
            }
            .padding(.horizontal, inset)
            .frame(minWidth: FlareSizes.touchTarget, maxWidth: fillsRow ? .infinity : nil, minHeight: rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}

/// Checkbox with optional label + indeterminate state. Spec: Form/Checkbox (`CheckboxView`).
public struct CheckboxView: View {
    @Binding private var isOn: Bool
    private var circular = false
    private let label: String?
    private let indeterminate: Bool
    private let disabled: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(isOn: Binding<Bool>, label: String? = nil, indeterminate: Bool = false, disabled: Bool = false) {
        self._isOn = isOn; self.label = label; self.indeterminate = indeterminate; self.disabled = disabled
    }

    func circularMark() -> Self {
        var result = self
        result.circular = true
        return result
    }

    public var body: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let filled = isOn || indeterminate
        let radius = circular ? FlareSizes.iconSizeMd / 2 : FlareSizes.radiusSm
        Button { isOn.toggle() } label: {
          HStack(spacing: FlareSizes.spacingSm) {
            RoundedRectangle(cornerRadius: radius)
                .fill(filled ? colors.primary : colors.bgPrimary)
                .frame(width: FlareSizes.iconSizeMd, height: FlareSizes.iconSizeMd)
                .overlay(
                    RoundedRectangle(cornerRadius: radius)
                        .stroke(filled ? colors.primary : colors.borderHover, lineWidth: 1.5)
                )
                .overlay(
                    Group {
                        if indeterminate {
                            Image(systemName: "minus").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                        } else if isOn {
                            Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                        }
                    }
                )
            if let label {
                Text(label).font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textPrimary)
            }
          }
          .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
          .contentShape(Rectangle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: filled)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : [.isButton])
    }
}

/// How a radio group lays its options: compact dots (the default), a list, or cards — one 48-high card per option,
/// the chosen one outlined `border.selected` with a check (R6, ≤ 4 options; vertical on a phone).
public enum FlareRadioOptionLayout: Sendable { case compact, list, cards }

/// Single-select radio group (horizontal or vertical). Spec: Form/RadioGroup (`RadioGroupView`).
public struct RadioGroupView: View {
    private let options: [FlareSelectOption]
    @Binding private var selection: String
    private let vertical: Bool
    private let optionLayout: FlareRadioOptionLayout
    private let grouped: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var flareBrandTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(options: [FlareSelectOption], selection: Binding<String>, vertical: Bool = false,
                optionLayout: FlareRadioOptionLayout = .compact, grouped: Bool = false) {
        self.options = options; self._selection = selection; self.optionLayout = optionLayout
        self.vertical = vertical || optionLayout == .list
        self.grouped = grouped && optionLayout == .list
    }

    public var body: some View {
        if grouped { groupedRows } else if optionLayout == .cards { cards } else { dots }
    }

    private var groupedRows: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg, style: .continuous)
        return VStack(spacing: 0) {
            ForEach(options) { option in
                let selected = option.value == selection
                if option.id != options.first?.id { Rectangle().fill(colors.borderSecondary).frame(height: 1) }
                Button { selection = option.value } label: {
                    HStack(spacing: FlareSizes.spacingSm) {
                        VStack(alignment: .leading, spacing: FlareSizes.spacing3xs) {
                            Text(option.label)
                                .font(.system(size: FlareSizes.fontSizeLg * textScale, weight: .semibold))
                                .foregroundColor(selected ? colors.primaryText : colors.textPrimary)
                            if let description = option.description {
                                Text(description).font(.system(size: FlareSizes.fontSizeSm * textScale))
                                    .foregroundColor(colors.textSecondary)
                            }
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if selected {
                            FlareIconImage(name: "check", size: FlareSizes.iconSizeSm, weight: .semibold)
                                .foregroundColor(colors.primaryText).accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, FlareSizes.spacingMd)
                    .padding(.vertical, FlareSizes.spacingSm)
                    .frame(minHeight: FlareSizes.touchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(option.disabled)
                .opacity(option.disabled ? FlareOpacity.disabled : 1)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .background(shape.fill(colors.bgElevated))
        .clipShape(shape)
        .overlay(shape.strokeBorder(colors.borderPrimary).allowsHitTesting(false))
    }

    private var cards: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let shape = RoundedRectangle(cornerRadius: FlareSizes.radiusLg, style: .continuous)
        let layout = vertical ? AnyLayout(VStackLayout(spacing: FlareSizes.spacingSm))
                              : AnyLayout(HStackLayout(spacing: FlareSizes.spacingSm))
        return layout {
            ForEach(options) { option in
                let selected = option.value == selection
                Button { selection = option.value } label: {
                    HStack(spacing: FlareSizes.spacingSm) {
                        Text(option.label).font(.system(size: FlareSizes.fontSizeLg * textScale, weight: selected ? .semibold : .regular))
                            .foregroundColor(colors.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if selected {
                            FlareIconImage(name: "check", size: FlareSizes.iconSizeSm, weight: .semibold)
                                .foregroundColor(colors.primaryText).accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, FlareSizes.spacingMd)
                    .frame(maxWidth: .infinity, minHeight: FlareSizes.controlHeightLg)
                    .background(shape.fill(selected ? colors.bgSelected : colors.bgSecondary))
                    .overlay(shape.stroke(selected ? colors.borderSelected : colors.borderPrimary, lineWidth: selected ? 1.5 : 1)
                        .allowsHitTesting(false))
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .disabled(option.disabled)
                .opacity(option.disabled ? FlareOpacity.disabled : 1)
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: selection)
    }

    private var dots: some View {
        let colors = FlareColors.of(scheme, brand: flareBrandTheme)
        let layout = AnyLayout(vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: FlareSizes.spacingMd))
                                        : AnyLayout(HStackLayout(spacing: 18)))
        return layout {
            ForEach(options) { option in
                let selected = option.value == selection
                Button { selection = option.value } label: {
                  HStack(spacing: FlareSizes.spacingSm) {
                    ZStack {
                        Circle().stroke(selected ? colors.primary : colors.borderHover, lineWidth: 1.5)
                            .frame(width: FlareSizes.componentRadioIndicator, height: FlareSizes.componentRadioIndicator)
                        if selected {
                            Circle().fill(colors.primary).frame(width: FlareSizes.componentRadioDot, height: FlareSizes.componentRadioDot)
                        }
                    }
                    Text(option.label).font(.system(size: FlareSizes.fontSizeLg)).foregroundColor(colors.textPrimary)
                }
                  .frame(minWidth: FlareSizes.touchTarget, minHeight: FlareSizes.touchTarget)
                  .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(option.disabled)
                .opacity(option.disabled ? FlareOpacity.disabled : 1)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: selection)
    }
}

/// Select with a token-styled trigger that presents its options as a bottom sheet.
/// Spec: Form/Select (`SelectView`). A native app is always mobile, so the adaptive
/// contract resolves to the H5/native bottom-sheet presentation (not the desktop dropdown).
public struct SelectView: View {
    private let options: [FlareSelectOption]
    @Binding private var selection: String
    private let placeholder: String?
    private let title: String?
    private let size: FlareControlSize
    private let disabled: Bool
    @State private var open = false
    @Environment(\.flareStrings) private var strings

    public init(options: [FlareSelectOption], selection: Binding<String>, placeholder: String? = nil,
                title: String? = nil, size: FlareControlSize = .md, disabled: Bool = false) {
        self.options = options; self._selection = selection; self.placeholder = placeholder
        self.title = title; self.size = size; self.disabled = disabled
    }

    public var body: some View {
        FlarePickerTrigger(open: $open, title: title ?? placeholder ?? strings.select,
                           value: options.first { $0.value == selection }?.label, placeholder: placeholder,
                           icon: nil, minWidth: FlareSizes.componentSelectFieldMinWidth, size: size, disabled: disabled) {
            SelectSheet(options: options, selection: $selection, onClose: { open = false })
        }
    }
}

/// The fitted kit panel owns scrolling. Disabled rows never update or dismiss the picker.
struct SelectSheet: View {
    let options: [FlareSelectOption]
    @Binding var selection: String
    let onClose: () -> Void
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.flareBrandTheme) private var brand

    var body: some View {
        let colors = FlareColors.of(scheme, brand: brand)
        LazyVStack(spacing: 0) {
            ForEach(options) { option in
                let selected = option.value == selection
                Button {
                    selection = option.value
                    onClose()
                } label: {
                    HStack(spacing: FlareSizes.spacingSm) {
                        Text(option.label)
                            .font(.system(size: FlareSizes.fontSize2xl * textScale, weight: selected ? .semibold : .regular))
                            .foregroundColor(selected ? colors.primaryText : colors.textPrimary)
                        Spacer(minLength: 0)
                        if selected {
                            FlareIconImage(name: "check", size: FlareSizes.iconSizeMd, weight: .semibold)
                                .foregroundColor(colors.primaryText)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, FlareSizes.spacingLg)
                    .frame(minHeight: FlareSizes.touchTargetMin)
                    .padding(.vertical, FlareSizes.spacingXs)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FlareButtonFeedbackStyle())
                .disabled(option.disabled)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
